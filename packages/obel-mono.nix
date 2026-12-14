{
  pkgs,
  release,
  urlTemplate,
  ...
}:

pkgs.stdenvNoCC.mkDerivation {
  pname = "obel-mono";
  inherit (release) version;

  src = pkgs.fetchurl {
    inherit (release) sha256;
    url = builtins.replaceStrings [ "{version}" ] [ release.version ] urlTemplate;
  };

  nativeBuildInputs = with pkgs; [
    findutils
    nerd-font-patcher
    unzip
  ];

  dontStrip = true;

  unpackPhase = ''
    runHook preUnpack
    unzip -q "$src" -d .
    runHook postUnpack
  '';

  buildPhase = ''
    runHook preBuild
    set -euo pipefail

    mkdir -p patched
    jobs="''${NIX_BUILD_CORES:-$(nproc)}"
    find . -path '*/ttf/static/*.ttf' -type f -print0 \
      | xargs -0 -r -P "$jobs" -I{} \
          nerd-font-patcher --complete --mono --quiet --makegroups 0 --outputdir patched {}

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/fonts/truetype"
    count=0
    for f in patched/*.ttf; do
      [ -f "$f" ] || continue
      cp "$f" "$out/share/fonts/truetype/"
      count=$((count + 1))
    done
    if [ "$count" -eq 0 ]; then
      echo "error: no patched fonts produced" >&2
      exit 1
    fi

    runHook postInstall
  '';

  meta = with pkgs.lib; {
    description = "Obel Mono Nerd Font, a free monospace font for code (Roman & Italic, 100-900, patched with Nerd Fonts)";
    homepage = "https://typographic.systems/obel-mono";
    license = licenses.ofl;
    platforms = platforms.all;
  };
}
