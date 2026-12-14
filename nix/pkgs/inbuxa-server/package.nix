{
  lib,
  rustPlatform,
  fetchFromGitea,
  pkg-config,
  cacert,
  aws-lc,
  zlib,
  sqlite,
  zstd,
  openssl,
  bzip2,
  rust-jemalloc-sys,
  buildFeatures ?
    [
      "sqlite"
      "postgres"
      "mysql"
      "rocks"
      "s3"
      "redis"
      "azure"
      "nats"
    ],
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "inbuxa-server";
  version = "27.1-rc.64";

  inherit buildFeatures;

  patches = [./inbuxa-server-nix-fixes.patch];

  src = fetchFromGitea {
    domain = "git.coffeylabs.org";
    owner = "inbuxa";
    repo = "inbuxa-server";
    rev = "v${finalAttrs.version}";
    hash = "sha256-wTu0h/prQSJ7DWxGcgUuXqM8qTXHzNewS+/Z35BqW1E=";
  };

  cargoLock.lockFile = "${finalAttrs.src}/Cargo.lock";

  cargoBuildFlags = [
    "-p"
    "inbuxa"
  ];
  cargoTestFlags = finalAttrs.cargoBuildFlags;

  nativeBuildInputs = [
    pkg-config
    rustPlatform.bindgenHook
    cacert
  ];
  buildInputs = [
    aws-lc
    zlib
    sqlite
    zstd
    openssl
    bzip2
    rust-jemalloc-sys
  ];

  doCheck = true;

  doInstallCheck = true;

  installCheckPhase = ''
    runHook preInstallCheck
    version=$($out/bin/inbuxa --version)
    echo "inbuxa reports: $version"
    echo "$version" | grep -q "27.1"
    runHook postInstallCheck
  '';

  meta = {
    description = "Mail and collaboration server: JMAP, IMAP, POP3, SMTP, CalDAV, CardDAV and WebDAV in one Rust binary";
    homepage = "https://inbuxa.org";
    license = lib.licenses.agpl3Only;
    mainProgram = "inbuxa";
    platforms = lib.platforms.unix;
  };
})
