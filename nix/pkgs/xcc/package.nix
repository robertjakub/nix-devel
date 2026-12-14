{
  lib,
  stdenv,
  fetchurl,
  expat,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "xcc";
  version = "0.6.3";

  # The host rejects clients without a browser-like User-Agent.
  src = fetchurl {
    url = "https://plasma-gate.weizmann.ac.il/pub/xcc/xcc-${finalAttrs.version}.tar.gz";
    hash = "sha256-VGmvEQ9XIN8DiVYj9yxYFB5+GS8IUCYYwxeZgVW/f8M=";
    curlOptsList = [
      "-A"
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"
    ];
  };

  buildInputs = [ expat ];

  meta = {
    description = "XCC - XML Compiler-Compiler, generates XML format parsers";
    homepage = "https://plasma-gate.weizmann.ac.il/pub/xcc/";
    license = lib.licenses.gpl2Plus;
    platforms = lib.platforms.unix;
    mainProgram = "xcc";
  };
})
