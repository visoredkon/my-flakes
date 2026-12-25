{
  optimization,
  pkgs,
  release,
  ...
}:

(optimization.llvmStdenv pkgs.mako).overrideAttrs (
  old:
  {
    src = pkgs.fetchFromGitHub {
      owner = "emersion";
      repo = "mako";
      inherit (release) rev;
      hash = release.sourceSha256;
    };
  }
  // optimization.withMesonClangMold old
)
