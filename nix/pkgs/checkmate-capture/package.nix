{
  lib,
  fetchFromGitHub,
  buildGoModule,
}:

buildGoModule (finalAttrs: {
  pname = "checkmate-capture";
  version = "2.0.1";

  src = fetchFromGitHub {
    owner = "bluewave-labs";
    repo = "capture";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ZjOUxBprjVUJ2PMjxV80GmOQWPMF1iBVzUiWqH61iBo=";
  };

  proxyVendor = true;
  vendorHash = "sha256-tzXagIcVcKrGfoxrnKHXoHzvV+m0ZDyeXDZAjMRJVJU=";

  ldflags = [ "-X main.Version=${finalAttrs.version}" ];

  doCheck = false;

  meta = {
    description = "A monitoring agent that collects and exposes hardware information through a RESTful API";
    homepage = "https://github.com/bluewave-labs/capture";
    changelog = "https://github.com/bluewave-labs/capture/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    mainProgram = "capture";
    maintainers = with lib.maintainers; [ robertjakub ];
  };
})
