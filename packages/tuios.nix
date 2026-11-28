{
  optimization,
  pkgs,
  release,
  ...
}:

optimization.withGoOptimizations {
  goBuilder = pkgs.buildGoModule;

  pname = "tuios";
  inherit (release) vendorHash version;

  src = pkgs.fetchFromGitHub {
    owner = "Gaurav-Gosain";
    repo = "tuios";
    inherit (release) rev;
    hash = release.sourceSha256;
  };

  subPackages = [
    "cmd/tuios"
    "cmd/tuios-web"
  ];

  env = {
    GOTOOLCHAIN = "local";
  };

  postPatch = ''
    go work edit -dropuse=./e2e/tui
  '';

  modBuildPhase = ''
    runHook preBuild
    go work vendor
    runHook postBuild
  '';

  ldflags = [
    "-X main.version=${release.version}"
    "-X main.builtBy=nix"
  ];

  nativeBuildInputs = [ pkgs.installShellFiles ];
  nativeCheckInputs = [ pkgs.git ];

  postInstall = ''
    installShellCompletion --cmd tuios \
      --bash <("$out/bin/tuios" completion bash) \
      --fish <("$out/bin/tuios" completion fish) \
      --zsh <("$out/bin/tuios" completion zsh)
  '';

  meta.mainProgram = "tuios";
}
