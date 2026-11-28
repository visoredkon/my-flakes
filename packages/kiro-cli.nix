{
  mkPrebuilt,
  pkgs,
  release,
  urlTemplate,
  ...
}:

mkPrebuilt {
  pname = "kiro-cli";
  inherit release urlTemplate;

  dontBuild = true;
  sourceRoot = ".";

  buildInputs = with pkgs; [
    alsa-lib
    gcc-unwrapped.lib
  ];
  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    installShellFiles
    unzip
  ];

  postPhases = [ "postPatchelf" ];

  unpackPhase = ''
    unzip "$src"
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/bin"
    install -Dm755 kirocli/bin/kiro-cli "$out/bin/kiro-cli"
    install -Dm755 kirocli/bin/kiro-cli-chat "$out/bin/kiro-cli-chat"
    ln -s "$out/bin/kiro-cli" "$out/bin/q"

    runHook postInstall
  '';

  postPatchelf = ''
    installShellCompletion --cmd kiro-cli \
      --bash <("$out/bin/kiro-cli" completion bash) \
      --fish <("$out/bin/kiro-cli" completion fish) \
      --zsh <("$out/bin/kiro-cli" completion zsh)
  '';
}
