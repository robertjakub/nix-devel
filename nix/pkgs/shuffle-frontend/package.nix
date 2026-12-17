{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:
let
  pname = "shuffle-frontend";
  version = "2.2.0";

  src = fetchFromGitHub {
    owner = "Shuffle";
    repo = "Shuffle";
    rev = "9d11d6940e2507319a1340e5281e85ee25382bdb";
    hash = "sha256-cdmrdBvX8AN4tu8vZ4H/Sh5gCdK5//9LOhA6nsIhKsI=";
  };
in
buildNpmPackage {
  inherit pname version;

  src = "${src}/frontend";

  # Upstream package-lock.json pins @shuffleio/shuffle-core 0.0.42 while
  # package.json requires ^0.0.60, so npm ci fails. Ship a regenerated lockfile.
  postPatch = ''
    cp ${./package-lock.json} package-lock.json
  '';

  npmDepsFetcherVersion = 2;
  npmDepsHash = "sha256-gz+W+guRdp//JwpbpfqV3dSSEV6GeazWweJA/E6oRes=";

  # Upstream installs with --legacy-peer-deps; match it.
  npmFlags = [ "--legacy-peer-deps" ];

  # Static SPA output, served by a reverse proxy (see the NixOS module).
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r build/. $out/
    runHook postInstall
  '';

  meta = {
    description = "Shuffle SOAR web frontend (static build)";
    homepage = "https://shuffler.io";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.unix;
  };
}
