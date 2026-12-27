{
  newScope,
  config,
  stdenv,
  makeWrapper,
  buildPackages,
  ed,
  gnugrep,
  coreutils,
  xdg-utils,
  glib,
  gtk3,
  gtk4,
  adwaita-icon-theme,
  gsettings-desktop-schemas,
  gn,
  fetchgit,
  libva,
  pipewire,
  wayland,
  runCommand,
  lib,
  libkrb5,
  widevine-cdm,
  nixosTests,

  # package customization
  # Note: enable* flags should not require full rebuilds (i.e. only affect the wrapper)
  upstream-info ?
    (lib.importJSON ./info.json).${if !ungoogled then "chromium" else "ungoogled-chromium"},
  proprietaryCodecs ? true,
  enableWideVine ? false,
  ungoogled ? false, # Whether to build chromium or ungoogled-chromium
  cupsSupport ? true,
  commandLineArgs ? "",
  pkgsBuildBuild,
  pkgs,
}:

let
  stdenv = pkgs.rustc.llvmPackages.stdenv;

  # Helper functions for changes that depend on specific versions:
  chromiumVersionAtLeast = min-version: lib.versionAtLeast upstream-info.version min-version;
  versionRange =
    min-version: upto-version:
    lib.versionAtLeast upstream-info.version min-version
    && lib.versionOlder upstream-info.version upto-version;

  callPackage = newScope chromium;

  chromium = rec {
    inherit stdenv upstream-info;

    mkChromiumDerivation = callPackage ./common.nix {
      inherit chromiumVersionAtLeast versionRange;
      inherit
        proprietaryCodecs
        cupsSupport
        ungoogled
        ;
      gnChromium = buildPackages.gn.override upstream-info.deps.gn;
    };

    browser = callPackage ./browser.nix {
      inherit chromiumVersionAtLeast enableWideVine ungoogled;
    };

    # ungoogled-chromium is, contrary to its name, not a build of
    # chromium.  It is a patched copy of chromium's *source code*.
    # Therefore, it needs to come from buildPackages, because it
    # contains python scripts which get /nix/store/.../bin/python3
    # patched into their shebangs.
    ungoogled-chromium = pkgsBuildBuild.callPackage ./ungoogled.nix { };
  };

  sandboxExecutableName = chromium.browser.passthru.sandboxExecutableName;

  # We want users to be able to enableWideVine without rebuilding all of
  # chromium, so we have a separate derivation here that copies chromium
  # and adds the unfree WidevineCdm.
  chromiumWV =
    let
      browser = chromium.browser;
    in
    if enableWideVine then
      runCommand (browser.name + "-wv") { version = browser.version; } ''
        mkdir -p $out
        cp -a ${browser}/* $out/
        chmod u+w $out/libexec/chromium
        cp -a ${widevine-cdm}/share/google/chrome/WidevineCdm $out/libexec/chromium/
      ''
    else
      browser;

in
stdenv.mkDerivation {
  pname = lib.optionalString ungoogled "ungoogled-" + "chromium";
  inherit (chromium.browser) version;

  nativeBuildInputs = [
    makeWrapper
    ed
  ];

  # Darwin port: these are Linux runtime deps (XDG/gsettings/kerberos); on
  # macOS they would needlessly pull gtk3/gtk4 into the closure.
  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    # needed for GSETTINGS_SCHEMAS_PATH
    gsettings-desktop-schemas
    glib
    gtk3
    gtk4

    # needed for XDG_ICON_DIRS
    adwaita-icon-theme

    # Needed for kerberos at runtime
    libkrb5
  ];

  outputs = [
    "out"
    "sandbox"
  ];

  buildCommand =
    let
      # Darwin port: on macOS the browser binary only exists inside the app
      # bundle that browser.nix installs; exec it at its real path inside the
      # bundle so @executable_path/../Frameworks resolves correctly.
      browserBinary =
        if stdenv.hostPlatform.isLinux
        then "${chromiumWV}/libexec/chromium/chromium"
        else "${chromiumWV}/libexec/chromium/Chromium.app/Contents/MacOS/Chromium";
      # LD_LIBRARY_PATH plumbing for the Linux ELF build; libva/pipewire/
      # wayland are Linux-only. Darwin uses runpath (set up by the stdenv),
      # so there is nothing to append there. The if/else keeps those
      # Linux-only packages from being forced on Darwin.
      libPath =
        if stdenv.hostPlatform.isLinux
        then lib.makeLibraryPath [
          libva
          pipewire
          wayland
          gtk3
          gtk4
          libkrb5
        ]
        else "";

    in
    ''
      mkdir -p "$out/bin"

      makeWrapper "${browserBinary}" "$out/bin/chromium" \
        --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
        --add-flags ${lib.escapeShellArg commandLineArgs}

      ed -v -s "$out/bin/chromium" << EOF
      2i

      if [ -x "/run/wrappers/bin/${sandboxExecutableName}" ]
      then
        export CHROME_DEVEL_SANDBOX="/run/wrappers/bin/${sandboxExecutableName}"
      else
        export CHROME_DEVEL_SANDBOX="$sandbox/bin/${sandboxExecutableName}"
      fi

      # Make generated desktop shortcuts have a valid executable name.
      export CHROME_WRAPPER='chromium'

    ''
    + lib.optionalString (libPath != "") ''
      # To avoid loading .so files from cwd, LD_LIBRARY_PATH here must not
      # contain an empty section before or after a colon.
      export LD_LIBRARY_PATH="\$LD_LIBRARY_PATH\''${LD_LIBRARY_PATH:+:}${libPath}"
    ''
    + ''

      # libredirect causes chromium to deadlock on startup
      export LD_PRELOAD="\$(echo -n "\$LD_PRELOAD" | ${coreutils}/bin/tr ':' '\n' | ${gnugrep}/bin/grep -v /lib/libredirect\\\\.so$ | ${coreutils}/bin/tr '\n' ':')"

    ''
    + lib.optionalString stdenv.hostPlatform.isLinux ''
      # Linux-only runtime plumbing (gsettings schemas + XDG icon dirs).
      export XDG_DATA_DIRS=$XDG_ICON_DIRS:$GSETTINGS_SCHEMAS_PATH''${XDG_DATA_DIRS:+:}\$XDG_DATA_DIRS
    ''
    + lib.optionalString (!xdg-utils.meta.broken) ''
      # Mainly for xdg-open but also other xdg-* tools (this is only a fallback; \$PATH is suffixed so that other implementations can be used):
      export PATH="\$PATH\''${PATH:+:}${xdg-utils}/bin"
    ''
    + ''

      .
      w
      EOF

      ln -sv "${chromium.browser.sandbox}" "$sandbox"

      ln -s "$out/bin/chromium" "$out/bin/chromium-browser"

      # Darwin port: chromedriver is built from the same source as the browser
      # (exact version match); bake --browser-path so WebDriver clients find
      # the paired bundle without extra flags. Guarded because only the
      # darwin buildTargets include chromedriver.
      if [ -e "${chromiumWV}/libexec/chromium/chromedriver" ]; then
        makeWrapper "${chromiumWV}/libexec/chromium/chromedriver" "$out/bin/chromedriver" \
          --add-flags "--browser-path=${browserBinary}"
      fi

      mkdir -p "$out/share"
      for f in '${chromiumWV}'/share/*; do
        ln -s "$f" "$out/share/"
      done
    '';

  inherit (chromium.browser) packageName;
  meta = chromium.browser.meta;
  passthru = {
    inherit (chromium) upstream-info browser;
    mkDerivation = chromium.mkChromiumDerivation;
    inherit sandboxExecutableName;
    tests = {
      nixos = if ungoogled then nixosTests.ungoogled-chromium else nixosTests.chromium;
    };
  };
}
