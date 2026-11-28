{
  mkPrebuilt,
  pkgs,
  release,
  urlTemplate,
  ...
}:

mkPrebuilt {
  pname = "opencode";
  inherit release urlTemplate;

  dontBuild = true;
  sourceRoot = ".";

  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    installShellFiles
    makeWrapper
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 package/bin/opencode "$out/bin/opencode"

    wrapProgram "$out/bin/opencode" \
      --prefix LD_LIBRARY_PATH : ${
        pkgs.lib.makeLibraryPath [
          pkgs.wayland
          pkgs.libxcb
          pkgs.libxau
          pkgs.libxdmcp
        ]
      }

    runHook postInstall
  '';

  postPhases = [ "postPatchelf" ];

  postPatchelf = ''
    HOME=$(mktemp -d)
    export HOME

    installShellCompletion --cmd opencode \
      --bash <($out/bin/opencode --completions bash) \
      --zsh <($out/bin/opencode --completions zsh) \
      --fish <($out/bin/opencode --completions fish)
  '';
}
