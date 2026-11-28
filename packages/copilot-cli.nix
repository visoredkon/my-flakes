{
  mkPrebuilt,
  pkgs,
  release,
  urlTemplate,
  ...
}:

mkPrebuilt {
  pname = "copilot-cli";
  inherit release urlTemplate;

  dontBuild = true;
  sourceRoot = ".";

  buildInputs = with pkgs; [
    gcc-unwrapped.lib
  ];
  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    installShellFiles
  ];

  postPhases = [ "postPatchelf" ];

  installPhase = ''
    runHook preInstall

    install -Dm755 copilot "$out/bin/copilot"

    runHook postInstall
  '';

  postPatchelf = ''
    HOME=$(mktemp -d)
    export HOME

    installShellCompletion --cmd copilot \
      --bash <("$out/bin/copilot" completion bash) \
      --fish <("$out/bin/copilot" completion fish) \
      --zsh <("$out/bin/copilot" completion zsh)
  '';
}
