{ fetchFromGitHub }:
# Shared upstream source for checkmate-backend and checkmate-frontend. The
# version and the source hash live here so both packages move together.
let
  version = "4.2.1";
in
{
  inherit version;

  src = fetchFromGitHub {
    owner = "bluewave-labs";
    repo = "Checkmate";
    tag = "v${version}";
    hash = "sha256-pfSEktlyUaUSRiUMoM6yjbjhqH8mi0VFwo5JzBFHwfQ=";
  };
}
