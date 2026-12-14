{
  lib,
  fetchFromGitHub,
  buildNpmPackage,
  nodejs,
  makeWrapper,
  unixtools,
}:
let
  pname = "checkmate-server";
  version = "4.2.1";

  src = fetchFromGitHub {
    owner = "bluewave-labs";
    repo = "Checkmate";
    tag = "v${version}";
    hash = "sha256-pfSEktlyUaUSRiUMoM6yjbjhqH8mi0VFwo5JzBFHwfQ=";
  };

  backend = buildNpmPackage (finalAttrs: {
    inherit version;
    pname = "${pname}-backend";
    src = "${src}/server";
    npmDepsHash = "sha256-4JTUe+KOj7lfLlvUUi4ph66rfvJUiWutahOf40Ff10c=";
    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r dist $out
      cp -r src/templates $out/dist
      cp -r node_modules $out/dist
      cp src/utils/demoMonitors.json $out/dist/utils
      cp openapi.json $out
      runHook postInstall
    '';
  });
in
buildNpmPackage (finalAttrs: {
  inherit version pname;
  src = "${src}/client";

  nativeBuildInputs = [ makeWrapper ];

  npmDepsHash = "sha256-htU+ofOXs7SsSogf9BALMdbrx+bbPsel2JED3cC6psM=";

  postPatch = ''
    echo "VITE_APP_API_BASE_URL=/api/v1" > .env.production
    # upstream client lockfile has entries without resolved/integrity; use the repaired copy
    cp -f ${./package-lock.json} package-lock.json
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/{public,backend}
    (cd dist; cp -r . $out/public)
    cp ${backend}/openapi.json $out
    (cd ${backend}/dist; cp -r . $out/backend)
    makeWrapper "${nodejs}/bin/node" $out/startserver \
      --set PATH ${lib.makeBinPath [ unixtools.ping ]};
    runHook postInstall
  '';

  meta = {
    description = "An open source uptime and infrastructure monitoring application";
    homepage = "https://checkmate.so";
    changelog = "https://github.com/bluewave-labs/Checkmate/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    maintainers = with lib.maintainers; [ robertjakub ];
  };
})
