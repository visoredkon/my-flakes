{
  mkPrebuilt,
  release,
  urlTemplate,
  ...
}:

mkPrebuilt {
  pname = "sculta";
  inherit release urlTemplate;

  dontBuild = true;
  sourceRoot = ".";

  installPhase = ''
    runHook preInstall

    install -Dm755 sculta "$out/bin/sculta"
    install -Dm755 sculta-mcp "$out/bin/sculta-mcp"

    runHook postInstall
  '';
}
