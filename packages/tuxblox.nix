{
  lib,
  pkgs,
  release,
  urlTemplate,
  ...
}:

let
  inherit (release) version;

  releaseBaseUrl = "https://github.com/tuxblox/tuxblox/releases/download/${version}";

  fetchReleaseAsset =
    name: sha256:
    pkgs.fetchurl {
      inherit sha256;
      url = "${releaseBaseUrl}/${name}";
    };

  launcherSrc = pkgs.fetchurl {
    sha256 = release.launcherSha256;
    url = builtins.replaceStrings [ "{version}" ] [ version ] urlTemplate;
  };

  studioMcpSrc = fetchReleaseAsset "studio-mcp" release.studioMcpSha256;
  compatSrc = fetchReleaseAsset "compat.tar.zst" release.compatSha256;
  libtuxbloxSrc = fetchReleaseAsset "libtuxblox.tar.zst" release.libtuxbloxSha256;

  iconSrc = pkgs.fetchurl {
    sha256 = release.iconSha256;
    url = "https://raw.githubusercontent.com/tuxblox/tuxblox/${version}/assets/tuxblox.svg";
  };

  dynamicLinker = "${pkgs.stdenv.cc.libc}/lib/ld-linux-x86-64.so.2";

  runtimePath = lib.makeBinPath (
    with pkgs;
    [
      libnotify
      xdg-utils
    ]
  );

  rootSetup = pkgs.writeShellApplication {
    name = "tuxblox-root-setup";
    runtimeInputs = [ pkgs.python3 ];
    text = ''
      set -euo pipefail

      payloadDir="$1"
      root="$2"

      mkdir -p "$root"

      if [ -L "$root/compat" ] || [ ! -e "$root/compat" ]; then
        ln -sfn "$payloadDir/compat" "$root/compat"
      fi

      if [ ! -f "$root/studio-mcp" ] || [ -L "$root/studio-mcp" ] || ! cmp -s "$payloadDir/studio-mcp" "$root/studio-mcp"; then
        rm -f "$root/studio-mcp"
        install -Dm755 "$payloadDir/studio-mcp" "$root/studio-mcp"
      fi

      for entry in studio player; do
        rm -f "''${HOME:-}/.local/share/applications/tuxblox-roblox-$entry.desktop"
      done

      TUXBLOX_FLAGS_FILE="$root/flags.json" python3 - <<'EOF'
      import json
      import os

      path = os.environ["TUXBLOX_FLAGS_FILE"]
      try:
          with open(path, encoding="utf-8") as file:
              data = json.load(file)
      except (OSError, UnicodeDecodeError, json.JSONDecodeError):
          data = {}
      if not isinstance(data, dict):
          data = {}
      data["tbxFlagDisableUpdater"] = True
      tmpPath = path + ".tmp"
      with open(tmpPath, "w", encoding="utf-8") as file:
          json.dump(data, file, indent=4, sort_keys=True)
          file.write("\n")
      os.replace(tmpPath, path)
      EOF

      if [ -f "''${TUXBLOX_PREFIX:-$root/runtime/pfx}/user.reg" ]; then
        TUXBLOX_USER_REG="''${TUXBLOX_PREFIX:-$root/runtime/pfx}/user.reg" python3 - <<'EOF'
      import os

      path = os.environ["TUXBLOX_USER_REG"]
      name = "Software\\\\TuxBlox\\\\Drivers"

      def section_name(block):
          head = block.split("\n", 1)[0]
          end = head.find("]")
          if not head.startswith("[") or end <= 0:
              return ""
          return head[1:end]

      try:
          with open(path, encoding="utf-8", errors="surrogateescape") as file:
              blocks = [block for block in file.read().split("\n\n") if block.strip()]
      except OSError:
          raise SystemExit(0)

      blocks = [block for block in blocks if section_name(block) != name]

      with open(path, "w", encoding="utf-8", errors="surrogateescape", newline="\n") as file:
          file.write("\n\n".join(blocks) + "\n")
      EOF
      fi
    '';
  };

  x11HostLibs = with pkgs; [
    libGL
    libX11
    libXcomposite
    libXcursor
    libXdamage
    libXext
    libXfixes
    libXi
    libXinerama
    libXrandr
    libXrender
  ];

  wineDlopenLibs = with pkgs; [
    libXcomposite
    libXcursor
    libXext
    libXfixes
    libXi
    libXinerama
    libXrandr
    libXrender
  ];

  mediaHostLibs = with pkgs; [
    alsa-lib
    libpulseaudio
    libusb1
    libva
    libvorbis
    libogg
    v4l-utils
    mpg123
    opus
    speex
    libsndfile
    systemd
    vulkan-loader
  ];

  libtuxbloxPayload = pkgs.stdenv.mkDerivation {
    pname = "tuxblox-libtuxblox";
    inherit version;

    dontUnpack = true;

    nativeBuildInputs = with pkgs; [
      autoPatchelfHook
      libarchive
      zstd
    ];

    buildInputs = x11HostLibs;

    autoPatchelfFlags = [ "--preserve-origin" ];

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      bsdtar -xf ${libtuxbloxSrc} -C "$out"

      runHook postInstall
    '';
  };

  compatPayload = pkgs.stdenv.mkDerivation {
    pname = "tuxblox-compat";
    inherit version;

    dontUnpack = true;

    nativeBuildInputs = with pkgs; [
      autoPatchelfHook
      libarchive
      zstd
    ];

    buildInputs =
      with pkgs;
      [
        stdenv.cc.cc.lib
        ffmpeg_6
        libX11
        libgudev
        libpsl
        libxkbcommon
        nghttp2
        sqlite
      ]
      ++ mediaHostLibs;

    autoPatchelfFlags = [ "--preserve-origin" ];

    autoPatchelfIgnoreMissingDeps = [
      "libvpx.so.6"
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      bsdtar -xf ${compatSrc} -C "$out"
      rm -rf "$out/files/lib/tuxblox-webview"
      ln -s "${lib.getLib pkgs.libtheora}/lib/libtheoradec.so.2" "$out/files/lib/x86_64-linux-gnu/libtheoradec.so.1"
      ln -s "${lib.getLib pkgs.libtheora}/lib/libtheoraenc.so.2" "$out/files/lib/x86_64-linux-gnu/libtheoraenc.so.1"
      ln -s "${lib.getLib pkgs.freetype}/lib/libfreetype.so.6" "$out/files/lib/wine/x86_64-unix/libfreetype.so.6"
      ln -s "${lib.getLib pkgs.vulkan-loader}/lib/libvulkan.so.1" "$out/files/lib/wine/x86_64-unix/libvulkan.so.1"
      ln -s "${lib.getLib pkgs.libGL}/lib/libEGL.so.1" "$out/files/lib/wine/x86_64-unix/libEGL.so.1"
      ln -s "${lib.getLib pkgs.libGL}/lib/libGL.so.1" "$out/files/lib/wine/x86_64-unix/libGL.so.1"

      runHook postInstall
    '';
  };

  webviewPayload = pkgs.stdenv.mkDerivation {
    pname = "tuxblox-webview";
    inherit version;

    dontUnpack = true;

    nativeBuildInputs = with pkgs; [
      autoPatchelfHook
      libarchive
      zstd
    ];

    buildInputs = x11HostLibs ++ mediaHostLibs ++ (with pkgs; [ util-linux ]);

    autoPatchelfFlags = [ "--preserve-origin" ];

    autoPatchelfIgnoreMissingDeps = [
      "libvpx.so.6"
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      bsdtar -xf ${compatSrc} -C "$out" ./files/lib/tuxblox-webview
      ln -s "${lib.getLib pkgs.libtheora}/lib/libtheoradec.so.2" "$out/files/lib/tuxblox-webview/lib/x86_64-linux-gnu/libtheoradec.so.1"
      ln -s "${lib.getLib pkgs.libtheora}/lib/libtheoraenc.so.2" "$out/files/lib/tuxblox-webview/lib/x86_64-linux-gnu/libtheoraenc.so.1"

      for name in libwayland-client.so.0 libwayland-cursor.so.0 libwayland-egl.so.1 libwayland-server.so.0; do
        rm -f "$out/files/lib/tuxblox-webview/lib/x86_64-linux-gnu/$name"
        ln -s "${lib.getLib pkgs.wayland}/lib/$name" "$out/files/lib/tuxblox-webview/lib/x86_64-linux-gnu/$name"
      done

      helper="$out/files/lib/tuxblox-webview/libexec/webview2loader-host"
      mv "$helper" "$helper.real"
      cat > "$helper" <<EOF
      #!${pkgs.bash}/bin/bash
      unset LD_LIBRARY_PATH
      exec "$helper.real" "\$@"
      EOF
      chmod +x "$helper"

      runHook postInstall
    '';
  };
in
pkgs.stdenv.mkDerivation {
  pname = "tuxblox";
  inherit version;

  dontUnpack = true;
  dontPatchELF = true;

  nativeBuildInputs = with pkgs; [
    librsvg
    makeWrapper
    patchelf
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/tuxblox/compat"
    mkdir -p "$out/bin" "$out/share/applications" "$out/share/icons/hicolor/256x256/apps"

    cp -r "${compatPayload}/." "$out/lib/tuxblox/compat/"
    chmod -R u+w "$out/lib/tuxblox/compat"
    ln -s "${webviewPayload}/files/lib/tuxblox-webview" "$out/lib/tuxblox/compat/files/lib/tuxblox-webview"
    ln -s "${libtuxbloxPayload}" "$out/lib/tuxblox/libtuxblox"

    patchelf \
      --add-needed libXcomposite.so.1 \
      --add-needed libXcursor.so.1 \
      --add-needed libXext.so.6 \
      --add-needed libXfixes.so.3 \
      --add-needed libXi.so.6 \
      --add-needed libXinerama.so.1 \
      --add-needed libXrandr.so.2 \
      --add-needed libXrender.so.1 \
      --add-rpath "${lib.makeLibraryPath wineDlopenLibs}" \
      "$out/lib/tuxblox/compat/files/lib/wine/x86_64-unix/dispumd.so"

    install -Dm755 ${launcherSrc} "$out/lib/tuxblox/TuxBloxLauncher"
    install -Dm755 ${studioMcpSrc} "$out/lib/tuxblox/studio-mcp"
    install -Dm755 ${rootSetup}/bin/tuxblox-root-setup "$out/lib/tuxblox/tuxblox-root-setup"

    patchelf \
      --set-interpreter "${dynamicLinker}" \
      --set-rpath "\$ORIGIN/libtuxblox/lib/x86_64-linux-gnu:\$ORIGIN/libtuxblox/lib:${lib.getLib pkgs.libX11}/lib:${lib.getLib pkgs.vulkan-loader}/lib:${lib.getLib pkgs.stdenv.cc.libc}/lib" \
      "$out/lib/tuxblox/TuxBloxLauncher"

    patchelf \
      --set-interpreter "${dynamicLinker}" \
      --set-rpath "${lib.getLib pkgs.stdenv.cc.libc}/lib" \
      "$out/lib/tuxblox/studio-mcp"

    rsvg-convert -w 256 -h 256 ${iconSrc} -o "$out/share/icons/hicolor/256x256/apps/tuxblox.png"

    wrapperRun="XKB_CONFIG_ROOT=\"\''${XKB_CONFIG_ROOT:-${pkgs.xkeyboard-config}/share/X11/xkb}\"; export XKB_CONFIG_ROOT;"
    wrapperRun+=" root=\"\''${TUXBLOX_ROOT:-\''${HOME:?}/.tuxblox}\"; export TUXBLOX_ROOT=\"\$root\";"
    wrapperRun+=" \"$out/lib/tuxblox/tuxblox-root-setup\" \"$out/lib/tuxblox\" \"\$root\""
    runtimePath="${runtimePath}"

    makeWrapper "$out/lib/tuxblox/TuxBloxLauncher" "$out/bin/tuxblox" \
      --prefix PATH : "$runtimePath" \
      --prefix __EGL_VENDOR_LIBRARY_DIRS : "/run/opengl-driver/share/glvnd/egl_vendor.d" \
      --run "$wrapperRun"

    makeWrapper "$out/lib/tuxblox/studio-mcp" "$out/bin/studio-mcp" \
      --prefix PATH : "$runtimePath" \
      --run "$wrapperRun"

    cat > "$out/share/applications/net.tuxblox.TuxBlox.desktop" <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=TuxBlox
    Comment=Run Roblox on Linux
    Exec=tuxblox
    Icon=tuxblox
    Terminal=false
    Categories=Game;
    Keywords=Roblox;Studio;TuxBlox;Game;
    EOF

    cat > "$out/share/applications/net.tuxblox.TuxBlox.Place.desktop" <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=TuxBlox Studio
    Comment=via TuxBlox
    Exec=tuxblox --open-file %f
    Icon=tuxblox
    NoDisplay=true
    Terminal=false
    MimeType=application/x-roblox-place;application/x-roblox-place+xml;application/x-roblox-model;
    EOF

    cat > "$out/share/applications/net.tuxblox.TuxBlox.Player.desktop" <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=TuxBlox Player
    Comment=via TuxBlox
    Exec=tuxblox %u
    Icon=tuxblox
    NoDisplay=true
    Terminal=false
    MimeType=x-scheme-handler/roblox;x-scheme-handler/roblox-player;
    EOF

    cat > "$out/share/applications/net.tuxblox.TuxBlox.Studio.desktop" <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=TuxBlox Studio
    Comment=via TuxBlox
    Exec=tuxblox %u
    Icon=tuxblox
    NoDisplay=true
    Terminal=false
    MimeType=x-scheme-handler/roblox-studio;x-scheme-handler/roblox-studio-auth;
    EOF

    runHook postInstall
  '';

  passthru = {
    inherit compatPayload libtuxbloxPayload webviewPayload;
  };

  meta = {
    description = "Open-source compatibility layer and launcher that runs Roblox on Linux.";
    homepage = "https://github.com/tuxblox/tuxblox";
    license = lib.licenses.gpl3Plus;
    mainProgram = "tuxblox";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
