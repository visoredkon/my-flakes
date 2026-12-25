{
  lib,
  release,
  urlTemplate,
  mkAppImage,
  ...
}:

mkAppImage {
  pname = "learnharness";
  inherit release urlTemplate;

  postExtract = ''
    chmod -R u+w "$out/resources"

    files="$(grep -rIl 'https://api.firecrawl.dev' "$out/resources" || true)"

    if [ -z "$files" ]; then
      echo "learnharness: Firecrawl API URL not found" >&2
      exit 1
    fi

    while IFS= read -r file; do
      sed -i 's#https://api.firecrawl.dev#http://127.0.0.1:3002#g' "$file"
    done <<< "$files"

    if grep -rIl 'https://api.firecrawl.dev' "$out/resources" >/dev/null; then
      echo "learnharness: Firecrawl API URL remains after patch" >&2
      exit 1
    fi
  '';

  installCommands = appimageContents: ''
    install -m 444 -D ${appimageContents}/learnharness.desktop $out/share/applications/learnharness.desktop

    install -m 444 -D ${appimageContents}/learnharness.png \
      $out/share/icons/hicolor/512x512/apps/learnharness.png

    substituteInPlace $out/share/applications/learnharness.desktop \
      --replace-fail 'Exec=AppRun' 'Exec=learnharness'
  '';

  meta = {
    description = "An agent harness for learning: adaptive teaching, practice, and a persistent knowledge graph.";
    homepage = "https://github.com/amosblomqvist/learnharness";
    license = lib.licenses.agpl3Only;
    mainProgram = "learnharness";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
