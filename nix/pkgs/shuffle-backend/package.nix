{
  lib,
  buildGoModule,
  fetchFromGitHub,
  fetchurl,
  makeWrapper,
  docker-client,
}:
let
  pname = "shuffle-backend";
  version = "2.2.0";

  src = fetchFromGitHub {
    owner = "Shuffle";
    repo = "Shuffle";
    rev = "9d11d6940e2507319a1340e5281e85ee25382bdb";
    hash = "sha256-cdmrdBvX8AN4tu8vZ4H/Sh5gCdK5//9LOhA6nsIhKsI=";
  };

  # Fetched by the upstream backend Dockerfile at build time; pinned here so the
  # build stays hermetic.
  appSdk = fetchurl {
    url = "https://raw.githubusercontent.com/Shuffle/app_sdk/refs/heads/main/shuffle_sdk/shuffle_sdk.py";
    hash = "sha256-jLBuj9InXcLrvxOY253ZLjgiYzARTQAveEuJfHjShAk=";
  };
in
buildGoModule {
  inherit pname version;

  inherit src;
  modRoot = "backend/go-app";

  # Upstream go.sum is stale (shuffle-shared v1.3.20 vs go.mod v1.3.22); upstream
  # hides this by running `go mod tidy` in its Dockerfile. Ship the tidied file.
  postPatch = ''
    cp ${./go.sum} backend/go-app/go.sum
  '';

  vendorHash = "sha256-091ZsFUIakIar6s7dnueLJXybrUyAYJZ9kQy+55VnBY=";

  env.CGO_ENABLED = 0;

  nativeBuildInputs = [ makeWrapper ];

  # The backend resolves ../app_gen relative to its working directory, so run
  # it from a directory whose parent holds app_gen. The SDK is shipped alongside.
  postInstall = ''
    mkdir -p $out/share/shuffle/run $out/share/shuffle/app_sdk
    cp -r ${src}/backend/app_gen $out/share/shuffle/app_gen
    cp ${appSdk} $out/share/shuffle/app_sdk/app_base.py
    for bin in $out/bin/*; do
      mv "$bin" $out/bin/shuffle-backend
    done
    wrapProgram $out/bin/shuffle-backend \
      --run "cd $out/share/shuffle/run" \
      --prefix PATH : ${lib.makeBinPath [ docker-client ]}
  '';

  meta = {
    description = "Shuffle SOAR backend (Go API server and workflow engine)";
    homepage = "https://shuffler.io";
    changelog = "https://github.com/Shuffle/Shuffle/releases";
    license = lib.licenses.agpl3Only;
    mainProgram = "shuffle-backend";
    platforms = lib.platforms.unix;
  };
}
