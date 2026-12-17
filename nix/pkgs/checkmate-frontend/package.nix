{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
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
  pname = "checkmate-frontend";
  inherit version;

  src = "${source}/client";

  npmDepsHash = "sha256-htU+ofOXs7SsSogf9BALMdbrx+bbPsel2JED3cC6psM=";

  postPatch = ''
    echo "VITE_APP_API_BASE_URL=/api/v1" > .env.production
    # upstream client lockfile has entries without resolved/integrity; use the repaired copy
    cp -f ${./package-lock.json} package-lock.json
  '';

  # Static SPA output, served by a reverse proxy (see the NixOS module).
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r dist/. $out/
    runHook postInstall
  '';

  meta = {
    description = "Checkmate monitoring web frontend (static build)";
    homepage = "https://checkmate.so";
    changelog = "https://github.com/bluewave-labs/Checkmate/releases/tag/v${version}";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ robertjakub ];
  };
}
