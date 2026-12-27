{
  lib,
  stdenv,
  mkChromiumDerivation,
  chromiumVersionAtLeast,
  enableWideVine,
  ungoogled,
}:

mkChromiumDerivation (base: rec {
  name = "chromium-browser";
  packageName = "chromium";
  # chrome_sandbox is the Linux setuid sandbox helper; macOS uses the
  # built-in Seatbelt sandbox instead and does not build it.
  buildTargets =
    [ "chrome" ]
    # Darwin port: build chromedriver alongside chrome so the experimental
    # backend can pair a version-matched WebDriver driver with the browser.
    ++ lib.optionals stdenv.hostPlatform.isDarwin [
      "chromedriver"
    ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [
      "chrome_sandbox"
    ];

  outputs = [
    "out"
    "sandbox"
  ];

  sandboxExecutableName = "__chromium-suid-sandbox";

  installPhase = ''
    mkdir -p "$libExecPath"
    # Shared libraries: .so on Linux, .dylib on macOS. Copy per file with an
    # existence check because the set that exists differs per platform.
    for f in "$buildPath/"*.so "$buildPath/"*.dylib "$buildPath/"*.pak "$buildPath/"*.bin; do
      if [ -e "$f" ]; then
        cp -v "$f" "$libExecPath/"
      fi
    done
    # Vulkan loader/ICD: Linux-only (macOS renders through Metal/MoltenVK).
    if [ -e "$buildPath/libvulkan.so.1" ]; then
      cp -v "$buildPath/libvulkan.so.1" "$libExecPath/"
      cp -v "$buildPath/vk_swiftshader_icd.json" "$libExecPath/"
    fi
    cp -v "$buildPath/icudtl.dat" "$libExecPath/"
    ${
      if stdenv.hostPlatform.isLinux
      then ''
        cp -vLR "$buildPath/locales" "$buildPath/resources" "$libExecPath/"
        cp -v "$buildPath/chrome_crashpad_handler" "$libExecPath/"
        cp -v "$buildPath/chrome" "$libExecPath/$packageName"
      ''
      else ''
        # Darwin port: macOS has no flat out/Release/locales directory; the
        # locale .pak files ship as .lproj directories inside Chromium
        # Framework.framework, which is part of the app bundle copied below.
        # chrome_crashpad_handler does exist at top level on mac.
        cp -vLR "$buildPath/resources" "$libExecPath/"
        cp -v "$buildPath/chrome_crashpad_handler" "$libExecPath/"
        # chromedriver is built on darwin only (see buildTargets); the mac gn
        # target emits it top-level (out/Release/chromedriver).
        cp -v "$buildPath/chromedriver" "$libExecPath/"
        # The browser binary only exists inside the assembled app bundle.
        # Copy it whole; cp -R keeps the framework's internal symlinks. The
        # wrapper (default.nix) execs Contents/MacOS/Chromium at its real
        # path so @executable_path/../Frameworks resolves inside the bundle.
        cp -vR "$buildPath/Chromium.app" "$libExecPath/"
      ''
    }

    # Swiftshader
    # See https://stackoverflow.com/a/4264351/263061 for the find invocation.
    if [ -n "$(find "$buildPath/swiftshader/" -maxdepth 1 -name '*.so' -print -quit)" ]; then
      echo "Swiftshader files found; installing"
      mkdir -p "$libExecPath/swiftshader"
      cp -v "$buildPath/swiftshader/"*.so "$libExecPath/swiftshader/"
    else
      echo "Swiftshader files not found"
    fi

    # Linux setuid sandbox helper; not built on macOS (Seatbelt is built in).
    # Always create the sandbox output directory: nix requires every declared
    # output to exist after the build, and on macOS nothing else populates it
    # (the last build completed every phase, then failed registration on the
    # missing 'sandbox' output).
    mkdir -p "$sandbox/bin"
    if [ -e "$buildPath/chrome_sandbox" ]; then
      cp -v "$buildPath/chrome_sandbox" "$sandbox/bin/${sandboxExecutableName}"
    fi

    mkdir -vp "$out/share/man/man1"
    if [ -e "$buildPath/chrome.1" ]; then
      cp -v "$buildPath/chrome.1" "$out/share/man/man1/$packageName.1"
    fi

    for icon_file in chrome/app/theme/chromium/product_logo_*[0-9].png; do
      num_and_suffix="''${icon_file##*logo_}"
      icon_size="''${num_and_suffix%.*}"
      expr "$icon_size" : "^[0-9][0-9]*$" || continue
      logo_output_prefix="$out/share/icons/hicolor"
      logo_output_path="$logo_output_prefix/''${icon_size}x''${icon_size}/apps"
      mkdir -vp "$logo_output_path"
      cp -v "$icon_file" "$logo_output_path/$packageName.png"
    done

    # Install Desktop Entry
    install -D chrome/installer/linux/common/desktop.template \
      $out/share/applications/chromium-browser.desktop

    substituteInPlace $out/share/applications/chromium-browser.desktop \
      --replace-fail "@@MENUNAME" "Chromium" \
      --replace-fail "${
        if chromiumVersionAtLeast "154" then "@@desktop_icon" else "@@PACKAGE"
      }" "chromium" \
      --replace-fail "${
        if chromiumVersionAtLeast "154" then "@@desktop_exec" else "/usr/bin/@@usr_bin_symlink_name"
      }" "chromium" \
      --replace-fail "@@uri_scheme" "x-scheme-handler/chromium;" \
      --replace-fail "@@startup_wm_class" "chromium-browser" \
      --replace-fail "@@extra_desktop_entries" ""

  ''
  + ''
    if grep -F '@@' $out/share/applications/chromium-browser.desktop ; then
      echo "error: chromium-browser.desktop contains unsubstituted placeholders" >&2
      exit 1
    fi
  '';

  passthru = { inherit sandboxExecutableName; };

  requiredSystemFeatures = [ "big-parallel" ];

  meta = {
    description =
      "Open source web browser from Google"
      + lib.optionalString ungoogled ", with dependencies on Google web services removed";
    longDescription = ''
      Chromium is an open source web browser from Google that aims to build a
      safer, faster, and more stable way for all Internet users to experience
      the web. It has a minimalist user interface and provides the vast majority
      of source code for Google Chrome (which has some additional features).
    '';
    homepage =
      if ungoogled then
        "https://github.com/ungoogled-software/ungoogled-chromium"
      else
        "https://www.chromium.org/";
    # Maintainer pings for this derivation are highly unreliable.
    # If you add yourself as maintainer here, please also add yourself as CODEOWNER.
    maintainers =
      with lib.maintainers;
      if ungoogled then
        [
          networkexception
          emilylange
        ]
      else
        [
          networkexception
          emilylange
        ];
    license = if enableWideVine then lib.licenses.unfree else lib.licenses.bsd3;
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    mainProgram = "chromium";
    hydraPlatforms = [
      "aarch64-linux"
      "x86_64-linux"
    ];
    timeout = 172800; # 48 hours (increased from the Hydra default of 10h)
  };
})
