{
  lib,
  buildNpmPackage,
  buildDotnetModule,
  dotnetCorePackages,
  fetchFromGitHub,
}:

let
  # Upstream has no release newer than 4.2.4, which targets netcoreapp3.1
  # (EOL). Track the master branch instead, pinned to a commit, and retarget
  # its net6.0 projects to net10.0 at build time (net6.0 is insecure/EOL here).
  version = "0-unstable-2023-02-02";
  rev = "6948c23c50cb151bfe266322d2df025165d82493";

  src = fetchFromGitHub {
    owner = "unosquare";
    repo = "passcore";
    inherit rev;
    hash = "sha256-ZdIndjdZdJWl/tMyWpx/xIekRs/xPSWUeSH+1Ws/KY0=";
  };

  clientDir = "src/Unosquare.PassCore.Web/ClientApp";

  client = buildNpmPackage {
    pname = "passcore-client";
    inherit version;
    src = "${src}/${clientDir}";

    # Lock file refreshed for the current Node.js toolchain; upstream's
    # copy is outdated.
    postPatch = ''
      cp ${./package.json} package.json
      cp ${./package-lock.json} package-lock.json
    '';

    npmDepsHash = "sha256-ZdPjOL8+u7pYdyVttNn62Uh3RMsR4qQ5ntKm0augPGk=";

    # Parcel bundles into dist/ (see scripts.build in package.json).
    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r dist $out/wwwroot
      runHook postInstall
    '';
  };

  dotnetSdk = dotnetCorePackages.sdk_10_0;
  dotnetRuntime = dotnetCorePackages.aspnetcore_10_0;
in
buildDotnetModule {
  pname = "passcore";
  inherit version src;

  dotnet-sdk = dotnetSdk;
  dotnet-runtime = dotnetRuntime;

  nugetDeps = ./deps.json;
  projectFile = "Unosquare.PassCore.sln";
  buildType = "Release";

  # Retarget every project from net6.0 to net10.0, use the prebuilt client
  # bundle, and drop the csproj targets that run npm/Parcel (Windows paths,
  # and Node is not available during the .NET build).
  postPatch = ''
    find src -name '*.csproj' -print0 | while IFS= read -r -d $'\0' f; do
      substituteInPlace "$f" --replace-fail 'net6.0' 'net10.0'
    done

    sed -i -e '/<Target Name="NpmInstall"/,/<\/Target>/d' \
           -e '/<Target Name="Parcel"/,/<\/Target>/d' \
      src/Unosquare.PassCore.Web/Unosquare.PassCore.Web.csproj

    mkdir -p src/Unosquare.PassCore.Web/wwwroot
    cp -r ${client}/wwwroot/. src/Unosquare.PassCore.Web/wwwroot/
  '';

  buildPhase = ''
    runHook preBuild
    dotnet publish -c Release -o ./appbuild \
      -p:PASSCORE_PROVIDER=LDAP \
      -p:EnforceCodeStyleInBuild=false \
      Unosquare.PassCore.sln
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r appbuild/. $out/
    cp ${./appsettings.json} $out/appsettings.json.default
    # The app reads appsettings.json from its content root (this directory).
    # The NixOS module provides the real file under /etc, so link it in.
    ln -s /etc/passcore/appsettings.json $out/appsettings.json
    runHook postInstall
  '';

  passthru = {
    inherit client;
    runtime = dotnetRuntime;
  };

  meta = {
    description = "Self-service password change utility for Active Directory";
    homepage = "https://github.com/unosquare/passcore";
    changelog = "https://github.com/unosquare/passcore/commits/${rev}";
    license = lib.licenses.mit;
    maintainers = [ ];
    platforms = lib.platforms.linux;
  };
}
