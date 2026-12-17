{
  lib,
  buildGoModule,
  fetchFromGitHub,
  makeWrapper,
  docker-client,
}:
let
  version = "2.2.0";
in
buildGoModule {
  pname = "shuffle-worker";
  inherit version;

  src = fetchFromGitHub {
    owner = "Shuffle";
    repo = "Shuffle";
    rev = "9d11d6940e2507319a1340e5281e85ee25382bdb";
    hash = "sha256-cdmrdBvX8AN4tu8vZ4H/Sh5gCdK5//9LOhA6nsIhKsI=";
  };
  modRoot = "functions/onprem/worker";

  # Upstream go.sum is stale (shuffle-shared v1.3.20 vs go.mod v1.3.22); upstream
  # hides this by running `go mod tidy` in its Dockerfile. Ship the tidied file.
  postPatch = ''
    cp ${./go.sum} functions/onprem/worker/go.sum
  '';

  vendorHash = "sha256-kzA6iDPJwqubfWiEfKoxK4B2q7Q0aDDy+VkIsZon+Sw=";

  env.CGO_ENABLED = 0;

  nativeBuildInputs = [ makeWrapper ];

  # The worker deploys app containers through the Docker API, so the Docker CLI
  # tooling must be reachable from its PATH.
  postInstall = ''
    mv $out/bin/worker $out/bin/shuffle-worker
    wrapProgram $out/bin/shuffle-worker \
      --prefix PATH : ${lib.makeBinPath [ docker-client ]}
  '';

  meta = {
    description = "Shuffle worker: runs workflow app containers for Shuffle executions";
    homepage = "https://shuffler.io";
    license = lib.licenses.agpl3Only;
    mainProgram = "shuffle-worker";
    platforms = lib.platforms.unix;
  };
}
