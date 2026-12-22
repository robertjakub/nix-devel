{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  python3,
}: 

# splash builds its Metal kernels and C++ engine with the host Xcode toolchain:
# the Metal compiler is a component of Xcode 26+ that Command Line Tools do not
# carry, and the engine links the macOS SDK frameworks. Like apfel, this package
# is darwin-only and relies on the host installation (__noChroot); when the Metal
# toolchain component is missing, Xcode fetches it from Apple
# (xcodebuild -downloadComponent MetalToolchain), the step upstream's CI runs.
let
  version = "1.9.1";

  # Use the host Xcode toolchain and SDK. The darwin stdenv exports its own
  # SDKROOT / NIX_* compiler flags, which clash with the Makefile's xcrun
  # invocations. DEVELOPER_DIR keeps the choice local to the build; the host's
  # xcode-select may still point at Command Line Tools.
  xcodeEnv = ''
    unset SDKROOT MACOSX_DEPLOYMENT_TARGET NIX_CFLAGS_COMPILE NIX_LDFLAGS
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    export PATH=/usr/bin:/bin:$PATH
  '';

  src = fetchFromGitHub {
    owner = "incoai";
    repo = "splash";
    tag = version;
    hash = "sha256-spA1W1jIZuoJV1B6WtF92xnao2GhHBA+x+H1UaxsoEU=";
  };

  # The standalone CPython the release runtime ships; dev/tools/package.py pins
  # the same distribution (its PYTHON_SHA256, in hex). The interpreter of the
  # package, with install/requirements.txt installed into it below.
  pythonRuntime = fetchurl {
    url = "https://github.com/astral-sh/python-build-standalone/releases/download/20260825/cpython-3.13.15%2B20260825-aarch64-apple-darwin-install_only_stripped.tar.gz";
    hash = "sha256:FJA43QwZTCXUYW1+QqNfZ/Lt7pZBJ4j3QRWBm2pMhUg=";
  };

  # The Python dependencies, installed into that interpreter the way the
  # release stages them: pip wheels only, pinned by install/requirements.txt,
  # then bytecode compiled with unchecked-hash invalidation so the result moves
  # with the store path. The fixed-output hash pins the fetched wheels;
  # replace lib.fakeHash with the value reported by the first build.
  deps = stdenv.mkDerivation {
    pname = "splash-python-deps";
    inherit version src;

    __noChroot = true;

    dontConfigure = true;

    buildPhase = ''
      runHook preBuild
      export HOME=$TMPDIR
      mkdir -p "$TMPDIR/python"
      tar -xzf ${pythonRuntime} -C "$TMPDIR/python" --strip-components=1
      # -s keeps any user site-packages away from the pins, as the release does.
      "$TMPDIR/python/bin/python3" -s -m pip install \
        --disable-pip-version-check \
        --only-binary=:all: \
        --no-compile \
        -r "$src/install/requirements.txt"
      runHook postBuild
    '';

    # Fixup would strip the interpreter's binaries and rewrite shebangs of
    # scripts the release does not ship; neither is wanted here.
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      # Only the interpreter stays, as the release keeps it: the distribution's
      # other entries (pip, pydoc, ...) and the console scripts pip installs
      # (hf, tqdm, ...) name this build's paths in their shebangs and Splash
      # never runs them.
      for entry in "$TMPDIR"/python/bin/*; do
        case $(basename "$entry") in
          python3 | python3.[0-9] | python3.[0-9][0-9]) ;;
          *) rm -f "$entry" ;;
        esac
      done
      # The RECORD files hash the entry-point scripts pip generates, whose
      # shebangs name this build's interpreter, and the scripts in bin/ the
      # prune just removed; drop those lines (pip has no --no-scripts) so the
      # output does not move with the build environment.
      for rec in "$TMPDIR"/python/lib/python3.13/site-packages/*.dist-info/RECORD; do
        grep -v '^../../../bin/' "$rec" > "$rec.tmp"
        mv "$rec.tmp" "$rec"
      done
      # The bytecode pip's runs write and the distribution ships goes, and all
      # of it is compiled anew, unchecked-hash, so no timestamp or source path
      # makes it stale (dev/tools/package.py does the same for the release).
      # Transformers' model modules stay source: the server imports three.
      find "$TMPDIR/python" -name __pycache__ -type d -prune -exec rm -rf {} +
      PYTHONHASHSEED=0 "$TMPDIR/python/bin/python3" -B -s -P -m compileall \
        -q --invalidation-mode=unchecked-hash \
        -x'/transformers/models/' \
        -s"$TMPDIR/python" "$TMPDIR/python"
      mkdir -p $out
      cp -R "$TMPDIR/python/." $out/
      runHook postInstall
    '';

    outputHashAlgo = "sha256";
    outputHashMode = "recursive";
    outputHash = "sha256-mBqxmgY6UNctmtVKt5itoFY1hBr9S5gKeWD+o1nhiNo=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "splash";
  inherit version src;

  __noChroot = true;

  dontConfigure = true;

  # The Makefile records each output's build configuration with
  # dev/tools/build_config.py and derives the build identity with
  # dev/tools/build_identity.py; both run under whatever python3 is on PATH.
  nativeBuildInputs = [ python3 ];

  buildPhase = ''
    runHook preBuild

    export HOME=$TMPDIR
    ${xcodeEnv}

    # The production build: the Metal kernels, the C++ engine and the two
    # metallibs (make all -> build/splash). One compiler a core, as CI runs it.
    make -j"$(/usr/sbin/sysctl -n hw.ncpu)" all

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    # The release layout dev/tools/package.py stages: install/ and server/ hold
    # the runtime's modules (their trees at this tag are exactly the files the
    # packager allowlists), engine/ the built binary and its metallibs, and
    # release.json marks the tree as packaged, which moves the models and the
    # serve records to ~/Library/Application Support/Splash (install/paths.py).
    # python/ is the interpreter with the requirements installed. The launcher
    # starts the server with PYTHONPATH pointing at this root, so nothing else
    # is needed at runtime.
    mkdir -p $out/bin $out/engine \
      $out/share/zsh/site-functions \
      $out/share/bash-completion/completions \
      $out/share/fish/vendor_completions.d
    cp -R ${src}/install $out/install
    cp -R ${src}/server $out/server
    # The store's read-only modes came along with the copy, and the bytecode
    # below is written into these trees.
    chmod -R u+w $out/install $out/server
    cp build/splash build/splash.metallib $out/engine/
    # The host-step spin's library is optional: a Metal compiler that refuses
    # its kernel leaves none, and the engine then runs awake host steps
    # without the spin (Makefile, HOST_STEP_LIB).
    [ ! -e build/host-step.metallib ] || cp build/host-step.metallib $out/engine/
    cp ${src}/LICENSE ${src}/THIRD_PARTY_NOTICES $out/
    ln -s ${deps} $out/python
    cat > $out/release.json <<EOF
    {
      "version": "${version}"
    }
    EOF

    # The console command, as the Homebrew formula writes it.
    cat > $out/bin/splash <<EOF
    #!/bin/sh
    export PYTHONDONTWRITEBYTECODE=1
    exec $out/python/bin/python3 -s -u $out/install/launcher.py "\$@"
    EOF
    chmod 755 $out/bin/splash

    # The completions, where the formula symlinks them for Homebrew.
    cp ${src}/install/completions/_splash $out/share/zsh/site-functions/
    cp ${src}/install/completions/splash.bash $out/share/bash-completion/completions/splash
    cp ${src}/install/completions/splash.fish $out/share/fish/vendor_completions.d/splash.fish

    # Bytecode for the runtime's own modules, as the release compiles it; the
    # interpreter's is already compiled in the dependency derivation.
    PYTHONHASHSEED=0 $out/python/bin/python3 -B -s -P -m compileall \
      -q --invalidation-mode=unchecked-hash \
      -s"$out" $out/server $out/install

    # Smoke-test the staged runtime the way the release does (the
    # SMOKE_IMPORTS of dev/tools/package.py), then the entry points that need
    # no GPU and no model.
    (
      cd $out
      $out/python/bin/python3 -I -B -c 'import sys; sys.path.insert(0, "."); import tokenizers, llguidance, numpy, PIL, transformers, huggingface_hub, pypdfium2; import server.server, install.launcher'
      PYTHONPATH=$out $out/python/bin/python3 -B -s -P -m server.server --help > /dev/null
      $out/python/bin/python3 -B -s $out/install/launcher.py --help > /dev/null
    )
    $out/bin/splash --version

    runHook postInstall
  '';

  doCheck = false;

  # Fixup (strip, shebang patching) relies on GNU find/cut, which the macOS
  # build host does not provide; the engine and the interpreter need none of it.
  dontFixup = true;

  meta = {
    description = "Local inference engine for Apple silicon, built around the model";
    homepage = "https://github.com/incoai/splash";
    changelog = "https://github.com/incoai/splash/releases/tag/${version}";
    license = lib.licenses.asl20;
    platforms = [ "aarch64-darwin" ];
    mainProgram = "splash";
  };
})
