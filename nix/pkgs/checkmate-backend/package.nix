{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
  unixtools,
}:
let
  checkmate = import ../checkmate-src/package.nix { inherit fetchFromGitHub; };
in
buildNpmPackage {
  pname = "checkmate-backend";
  inherit (checkmate) version;

  src = "${checkmate.src}/server";

  npmDepsHash = "sha256-4JTUe+KOj7lfLlvUUi4ph66rfvJUiWutahOf40Ff10c=";

  nativeBuildInputs = [ makeWrapper ];

  # Layout: $out/backend/index.js (run with node), $out/openapi.json,
  # $out/bin/checkmate-backend (node wrapper with ping on PATH).
  installPhase = ''
    runHook preInstall
    mkdir -p $out/backend
    cp -r dist/. $out/backend
    cp -r src/templates $out/backend
    cp -r node_modules $out/backend
    cp src/utils/demoMonitors.json $out/backend/utils
    cp openapi.json $out
    makeWrapper "${nodejs}/bin/node" $out/bin/checkmate-backend \
      --set PATH ${lib.makeBinPath [ unixtools.ping ]}
    runHook postInstall
  '';

  meta = {
    description = "Checkmate monitoring backend (API server)";
    homepage = "https://checkmate.so";
    changelog = "https://github.com/bluewave-labs/Checkmate/releases/tag/v${checkmate.version}";
    license = lib.licenses.agpl3Only;
    mainProgram = "checkmate-backend";
    maintainers = with lib.maintainers; [ robertjakub ];
  };
}
