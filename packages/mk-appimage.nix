{
  pkgs,
  ...
}:

{
  pname,
  release,
  urlTemplate,
  installCommands,
  meta,
  postExtract ? "",
}:

let
  inherit (release) version;

  src = pkgs.fetchurl {
    inherit (release) sha256;
    url = builtins.replaceStrings [ "{version}" ] [ version ] urlTemplate;
  };

  appimageContents = pkgs.appimageTools.extract {
    inherit pname version src postExtract;
  };
in
pkgs.appimageTools.wrapAppImage {
  inherit
    pname
    version
    meta
    ;
  contents = appimageContents;
  extraInstallCommands = installCommands appimageContents;
  passthru = { inherit src; };
}
