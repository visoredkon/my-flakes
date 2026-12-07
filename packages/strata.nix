{
  mkPrebuilt,
  pkgs,
  release,
  urlTemplate,
  ...
}:

let
  gdkPixbufLoaders = pkgs.runCommand "strata-gdk-pixbuf-loaders.cache" { } ''
    (
      for dir in \
        ${pkgs.gdk-pixbuf.out}/${pkgs.gdk-pixbuf.moduleDir} \
        ${pkgs.librsvg}/${pkgs.gdk-pixbuf.moduleDir} \
        ${pkgs.libavif}/${pkgs.gdk-pixbuf.moduleDir} \
        ${pkgs.libjxl}/${pkgs.gdk-pixbuf.moduleDir} \
        ${pkgs.libheif.lib}/${pkgs.gdk-pixbuf.moduleDir}; do
        GDK_PIXBUF_MODULEDIR="$dir" ${pkgs.gdk-pixbuf.dev}/bin/gdk-pixbuf-query-loaders
      done
    ) > $out
  '';

  sandboxHelpers = with pkgs; [
    coreutils
    ffmpeg
    ffmpegthumbnailer
    fontconfig
    imagemagick
    libraw
    squashfsTools
    util-linux
  ];

  binDeps = sandboxHelpers ++ [ pkgs.python3 ];

  runtimeLibs = with pkgs; [
    alsa-lib
    fontconfig
    libpulseaudio
    libx11
    libxcb
    libxcursor
    libxi
    libxkbcommon
    libxrandr
    vulkan-loader
    wayland
  ];
in
mkPrebuilt {
  pname = "strata";
  inherit release urlTemplate;

  dontBuild = true;
  sourceRoot = "strata-${release.version}-x86_64-unknown-linux-gnu";

  buildInputs = with pkgs; [
    cairo
    fontconfig
    gcc-unwrapped.lib
    gdk-pixbuf
    glib
    gsettings-desktop-schemas
    libxkbcommon
    librsvg
    pango
    poppler
    wayland
  ];

  nativeBuildInputs = with pkgs; [
    autoPatchelfHook
    wrapGAppsNoGuiHook
  ];

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix PATH : "${pkgs.lib.makeBinPath binDeps}"
      --set STRATA_SANDBOX_ROOT "/nix/store"
      --set STRATA_SANDBOX_PATH "${pkgs.lib.makeBinPath sandboxHelpers}"
      --set STRATA_SANDBOX_PRLIMIT "${pkgs.lib.getBin pkgs.util-linux}/bin/prlimit"
      --set STRATA_SANDBOX_GDK_PIXBUF_MODULE_FILE "${gdkPixbufLoaders}"
    )
    postFixupHooks+=('patchelf --add-rpath "${pkgs.lib.makeLibraryPath runtimeLibs}" "$out/bin/.strata-wrapped"')
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 strata "$out/bin/strata"
    install -Dm644 io.github.lgse.Strata.desktop "$out/share/applications/io.github.lgse.Strata.desktop"
    install -Dm644 io.github.lgse.Strata.svg "$out/share/icons/hicolor/scalable/apps/io.github.lgse.Strata.svg"
    install -Dm644 io.github.lgse.Strata.FileManager1.service "$out/share/dbus-1/services/org.freedesktop.FileManager1.service"
    install -Dm644 portal/strata.portal "$out/share/xdg-desktop-portal/portals/strata.portal"
    install -Dm644 portal/org.freedesktop.impl.portal.desktop.strata.service.in "$out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.strata.service"
    install -Dm644 LICENSE "$out/share/licenses/strata/LICENSE"
    install -Dm644 THIRD_PARTY_LICENSES.md "$out/share/licenses/strata/THIRD_PARTY_LICENSES.md"
    install -Dm644 UnRAR.txt "$out/share/licenses/strata/UnRAR.txt"
    install -d "$out/share/strata"
    printf 'manager = "Nix"\npackage = "strata"\n' > "$out/share/strata/install-source.toml"

    substituteInPlace "$out/share/applications/io.github.lgse.Strata.desktop" \
      --replace-fail 'Exec=strata' "Exec=$out/bin/strata"
    substituteInPlace "$out/share/dbus-1/services/org.freedesktop.FileManager1.service" \
      --replace-fail 'Exec=/usr/bin/strata' "Exec=$out/bin/strata"
    substituteInPlace "$out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.strata.service" \
      --replace-fail '@STRATA_EXECUTABLE@' "$out/bin/strata"

    runHook postInstall
  '';

  meta = with pkgs.lib; {
    description = "A fast, keyboard-first file manager for Linux";
    homepage = "https://github.com/lgse/strata";
    license = [
      licenses.mit
      licenses.unfreeRedistributable
    ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "strata";
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
  };
}
