{
  lib,
  rustPlatform,
  fetchFromGitea,
  aws-lc,
  pkg-config,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "inbuxa-cli";
  version = "27.1-rc.5";

  src = fetchFromGitea {
    domain = "git.coffeylabs.org";
    owner = "inbuxa";
    repo = "inbuxa-cli";
    rev = "v${finalAttrs.version}";
    hash = "sha256-qbpsl7jj5hjJx6qrZbQNm90smZ/uHp8/iiaIdA9mseU=";
  };

  cargoLock.lockFile = "${finalAttrs.src}/Cargo.lock";

  # aws-lc-sys (via rustls' aws-lc-rs provider) links the system aws-lc
  # (nixpkgs' cargo hooks set AWS_LC_SYS_USE_SYSTEM=1) — same as the server.
  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook
  ];

  buildInputs = [aws-lc];

  doCheck = true;

  # The rc.5 test a_stream_that_goes_quiet_errors_instead_of_hanging binds a
  # TcpListener to 127.0.0.1, which the darwin sandbox profile denies (EPERM).
  # Allow local networking for this build instead of dropping the sandbox.
  __darwinAllowLocalNetworking = true;

  doInstallCheck = true;

  installCheckPhase = ''
    runHook preInstallCheck
    version=$($out/bin/inbuxa-cli --version)
    echo "inbuxa-cli reports: $version"
    echo "$version" | grep -q "27.1"
    runHook postInstallCheck
  '';

  meta = {
    description = "Command-line administration for the inbuxa mail server";
    homepage = "https://git.coffeylabs.org/inbuxa/inbuxa-cli";
    license = lib.licenses.agpl3Only;
    mainProgram = "inbuxa-cli";
    platforms = lib.platforms.unix;
  };
})
