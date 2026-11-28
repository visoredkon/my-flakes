{
  mkPrebuilt,
  pkgs,
  release,
  urlTemplate,
  ...
}:

mkPrebuilt {
  pname = "ntn";
  inherit release urlTemplate;

  dontBuild = true;
  sourceRoot = "ntn-x86_64-unknown-linux-musl";

  nativeBuildInputs = [ pkgs.installShellFiles ];

  installPhase = ''
    runHook preInstall

    install -Dm755 ntn "$out/bin/ntn"

    runHook postInstall
  '';

  postFixup = ''
    installShellCompletion --cmd ntn \
      --bash <("$out/bin/ntn" completions bash) \
      --fish <("$out/bin/ntn" completions fish) \
      --zsh <("$out/bin/ntn" completions zsh)
  '';
}
