{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeWrapper,
  nodejs,
  unixtools,
}:
let
  version = "4.2.1";

  source = fetchFromGitHub {
    owner = "bluewave-labs";
    repo = "Checkmate";
    tag = "v${version}";
    hash = "sha256-pfSEktlyUaUSRiUMoM6yjbjhqH8mi0VFwo5JzBFHwfQ=";
  };
in
buildNpmPackage {
  pname = "checkmate-backend";
  inherit version;

  src = "${source}/server";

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
    changelog = "https://github.com/bluewave-labs/Checkmate/releases/tag/v${version}";
    license = lib.licenses.agpl3Only;
    mainProgram = "checkmate-backend";
    maintainers = with lib.maintainers; [ robertjakub ];
  };
}
