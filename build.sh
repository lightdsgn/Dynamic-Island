#!/bin/bash
# Compila a Ilha SEM precisar do Xcode (só as Command Line Tools).
#   ./build.sh         → compila e abre o app
#   ./build.sh dmg     → compila e gera o Ilha.dmg
#   ./build.sh app     → só compila (build/Ilha.app)
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:-run}"
NAME="Ilha"
BUNDLE_ID="com.ilha.notch"
VERSION="${VERSION:-2.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"
MIN_MACOS="14.0"

if ! xcrun --find swiftc >/dev/null 2>&1; then
    echo "❌ Falta o compilador Swift. Rode no Terminal:  xcode-select --install"
    echo "   (instala as Command Line Tools da Apple, ~1 GB) e depois rode este script de novo."
    exit 1
fi

SDK="$(xcrun --sdk macosx --show-sdk-path)"
ARCH="$(uname -m)"
BUILD="build"
APP="$BUILD/$NAME.app"

echo "🏝  Compilando a Ilha ($ARCH)…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

SOURCES=()
while IFS= read -r -d '' f; do SOURCES+=("$f"); done < <(find Ilha -name '*.swift' -print0)

xcrun swiftc \
    -O \
    -parse-as-library \
    -swift-version 5 \
    -sdk "$SDK" \
    -target "$ARCH-apple-macos$MIN_MACOS" \
    -module-name "$NAME" \
    -o "$APP/Contents/MacOS/$NAME" \
    "${SOURCES[@]}"

sed -e "s/\$(EXECUTABLE_NAME)/$NAME/" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/$BUNDLE_ID/" \
    -e "s/\$(PRODUCT_NAME)/$NAME/" \
    -e "s/\$(MARKETING_VERSION)/$VERSION/" \
    -e "s/\$(CURRENT_PROJECT_VERSION)/$BUILD_NUMBER/" \
    -e "s/\$(MACOSX_DEPLOYMENT_TARGET)/$MIN_MACOS/" \
    Ilha/Resources/Info.plist > "$APP/Contents/Info.plist"
printf "APPL????" > "$APP/Contents/PkgInfo"

# "Tocando agora" de qualquer player (YouTube Music, navegador…) via mediaremote-adapter.
ADAPTER="Vendor/mediaremote-adapter"
if [ -d "$ADAPTER" ]; then
    echo "🎵 Compilando o leitor de \"Tocando agora\"…"
    FW="$APP/Contents/Resources/MediaRemoteAdapter.framework"
    mkdir -p "$FW/Versions/A/Resources"
    ADAPTER_SOURCES=()
    for f in adapter/env adapter/get adapter/globals adapter/keys adapter/now_playing adapter/repeat \
             adapter/seek adapter/send adapter/shuffle adapter/speed adapter/stream adapter/commands \
             adapter/test private/MediaRemote utility/Debounce utility/helpers; do
        ADAPTER_SOURCES+=("$ADAPTER/src/$f.m")
    done
    xcrun clang -dynamiclib -fobjc-arc -fvisibility=default -O2 \
        -isysroot "$SDK" -arch "$ARCH" -mmacosx-version-min="$MIN_MACOS" \
        -I"$ADAPTER/include" -I"$ADAPTER/src" \
        -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
        -install_name "@rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter" \
        -o "$FW/Versions/A/MediaRemoteAdapter" "${ADAPTER_SOURCES[@]}"
    cat > "$FW/Versions/A/Resources/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
<key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleName</key><string>MediaRemoteAdapter</string>
</dict></plist>
PLIST
    ln -sfn A "$FW/Versions/Current"
    ln -sfn Versions/Current/MediaRemoteAdapter "$FW/MediaRemoteAdapter"
    ln -sfn Versions/Current/Resources "$FW/Resources"
    codesign --force --sign - "$FW" >/dev/null 2>&1
    cp "$ADAPTER/bin/mediaremote-adapter.pl" "$APP/Contents/Resources/"
fi

codesign --force --deep --sign - "$APP" >/dev/null 2>&1
echo "✅ App pronto: $APP"

case "$MODE" in
    run)
        pkill -x "$NAME" 2>/dev/null || true
        while pgrep -x "$NAME" >/dev/null; do sleep 0.2; done
        open "$APP"
        ;;
    dmg)
        echo "📦 Montando o DMG…"
        STAGE="$BUILD/dmg"
        rm -rf "$STAGE" && mkdir -p "$STAGE"
        cp -R "$APP" "$STAGE/"
        ln -s /Applications "$STAGE/Aplicativos"
        rm -f "$NAME.dmg"
        hdiutil create -volname "$NAME" -srcfolder "$STAGE" -ov -format UDZO "$NAME.dmg" >/dev/null
        echo "✅ $NAME.dmg criado. Abra e arraste a Ilha para Aplicativos."
        [ -z "${CI:-}" ] && open -R "$NAME.dmg"
        true
        ;;
    app) ;;
esac
