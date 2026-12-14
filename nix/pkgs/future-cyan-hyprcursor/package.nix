{
  lib,
  stdenv,
  fetchFromGitLab,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "future-cyan-hyprcursor";
  version = "unstable-cf4126d";

  src = fetchFromGitLab {
    owner = "Pummelfisch";
    repo = "future-cyan-hyprcursor";
    rev = "cf4126d17f4520aceb688d8a60daca4a1f0b9e80";
    hash = "sha256-a7LdP2VH0UlMPwW9vbBolOuPQMJa0WNpmJfLLv3JZ4g=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/share/icons
    cp -r Future-Cyan-Hyprcursor_Theme $out/share/icons/

    runHook postInstall
  '';

  meta = {
    description = "Future Cyan cursor theme for Hyprcursor";
    homepage = "https://gitlab.com/Pummelfisch/future-cyan-hyprcursor";
    maintainers = with lib.maintainers; [ robertjakub ];
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.all;
  };
})
