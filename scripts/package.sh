#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid VERSION" >&2; exit 1; }
[[ $(uname -s) == Darwin ]] || { echo "Build on macOS with Xcode installed." >&2; exit 1; }

mkdir -p dist
stage=$(mktemp -d "$PWD/dist/build.XXXXXXXX")
mount="$stage/mounted"
mounted=0
cleanup() {
    # Detach before removing the temporary directory, including on a failed check.
    if [[ "$mounted" == 1 ]]; then
        hdiutil detach "$mount" || return 1
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
app="$stage/QuickSwitch.app"
executable="$app/Contents/MacOS/QuickSwitch"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp LICENSE "$app/Contents/Resources/QuickSwitch-LICENSE.txt"
sed "s/@@VERSION@@/$version/g" Resources/Info.plist > "$app/Contents/Info.plist"
if [[ -n "${SPARKLE_PUBLIC_KEY:-}" ]]; then
    [[ "$SPARKLE_PUBLIC_KEY" =~ ^[A-Za-z0-9+/]{43}=$ ]] || { echo "Invalid SPARKLE_PUBLIC_KEY" >&2; exit 1; }
    plutil -insert SUPublicEDKey -string "$SPARKLE_PUBLIC_KEY" "$app/Contents/Info.plist"
fi
plutil -lint "$app/Contents/Info.plist"

icons="$stage/AppIcon.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Resources/AppIcon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" Resources/AppIcon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$app/Contents/Resources/AppIcon.icns"

for arch in arm64 x86_64; do
    swift build -c release --arch "$arch" --product QuickSwitch
    dir=$(swift build -c release --arch "$arch" --show-bin-path)
    cp "$dir/QuickSwitch" "$stage/$arch"
done
xcrun lipo -create "$stage/arm64" "$stage/x86_64" -output "$executable"
chmod 755 "$executable"

# Copy the universal framework with the upstream signatures and symlinks intact.
sparkle=$(find "$PWD/.build/artifacts" -type d -name Sparkle.xcframework -print)
test -d "$sparkle"
framework=$(find "$sparkle" -type d -name Sparkle.framework -print)
test -d "$framework"
ditto "$framework" "$app/Contents/Frameworks/Sparkle.framework"
cp "$(dirname "$sparkle")/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE.txt"
if [[ -n "${GITHUB_ENV:-}" ]]; then
    tools="$(dirname "$sparkle")/bin"
    test -x "$tools/generate_appcast"
    test -x "$tools/sign_update"
    echo "SPARKLE_BIN=$tools" >> "$GITHUB_ENV"
fi
codesign --force --sign - --timestamp=none "$app"

verify_app() {
    local bundle="$1"
    local binary="$bundle/Contents/MacOS/QuickSwitch"
    local info="$bundle/Contents/Info.plist"
    test -x "$binary"
    test "$(plutil -extract CFBundleIdentifier raw "$info")" = "ph.devlin.QuickSwitch"
    test "$(plutil -extract CFBundleShortVersionString raw "$info")" = "$version"
    if [[ -n "${SPARKLE_PUBLIC_KEY:-}" ]]; then
        test "$(plutil -extract SUPublicEDKey raw "$info")" = "$SPARKLE_PUBLIC_KEY"
    fi
    test -s "$bundle/Contents/Resources/Sparkle-LICENSE.txt"
    xcrun lipo "$bundle/Contents/Frameworks/Sparkle.framework/Sparkle" -verify_arch arm64 x86_64
    xcrun lipo "$binary" -verify_arch arm64 x86_64
    codesign --verify --deep --strict --all-architectures "$bundle"
}
verify_app "$app"

archive="QuickSwitch-$version.zip"
ditto -c -k --keepParent "$app" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/check"
verify_app "$stage/check/QuickSwitch.app"

# Package the same signed bundle with a Finder drop target. No install scripts.
image="QuickSwitch-$version.dmg"
mkdir "$stage/payload" "$mount" "$stage/Applications"
ditto "$app" "$stage/payload/QuickSwitch.app"
ln -s /Applications "$stage/payload/Applications"
hdiutil create -volname QuickSwitch -fs HFS+ -format UDZO \
    -srcfolder "$stage/payload" "$stage/$image"
hdiutil verify "$stage/$image"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$stage/$image"
mounted=1
test "$(readlink "$mount/Applications")" = "/Applications"
verify_app "$mount/QuickSwitch.app"

# Simulate the Finder copy without modifying the runner's /Applications.
installed="$stage/Applications/QuickSwitch.app"
ditto "$mount/QuickSwitch.app" "$installed"
hdiutil detach "$mount"
mounted=0
verify_app "$installed"
cmp "$executable" "$installed/Contents/MacOS/QuickSwitch"
echo "Verified DMG, Applications link, and installed copy after ejecting."

if [[ -n "${QUICKSWITCH_SCREENSHOTS:-}" ]]; then
    python3 - "$installed/Contents/MacOS/QuickSwitch" "$QUICKSWITCH_SCREENSHOTS" <<'PY'
import subprocess, sys
capture = subprocess.run([sys.argv[1], "--capture-settings", sys.argv[2]], timeout=30)
if capture.returncode == 2:
    print("::warning::Settings capture unavailable. Keeping the previous screenshots.")
else:
    capture.check_returncode()
PY
fi

mv -f "$stage/$image" "$stage/$archive" dist/
shasum -a 256 "dist/$image" "dist/$archive"
