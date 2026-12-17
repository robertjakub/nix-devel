{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "shuffle-orborus";
  version = "unstable-2026-12-17";

  src = fetchFromGitHub {
    owner = "Shuffle";
    repo = "orborus";
    rev = "25c507afa68a227df2d444e35bb56d1905c58365";
    hash = "sha256-n13kBHkshMd4GlGylhQ6USRKBF76cO5ta4hyzI7os4s=";
  };

  vendorHash = "sha256-1nPXQYrFi85CQ+57giBik6lUN/8U9xPOtq4/WVMWAPk=";

  # Do not force CGO_ENABLED=0: osctrl's darwin.go uses cgo (import "C") and is
  # the only file providing isolateHost/remoteControlBatch/Screenshot on darwin.

  # Upstream ships no tests that need a running Docker daemon or Shuffle backend.
  doCheck = false;

  meta = {
    description = "Shuffle Orborus: sensor and container orchestrator runner for Shuffle";
    homepage = "https://github.com/Shuffle/orborus";
    license = lib.licenses.agpl3Only;
    mainProgram = "orborus";
    platforms = lib.platforms.unix;
  };
})
