#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid VERSION" >&2; exit 1; }
[[ $(uname -s) == Darwin ]] || { echo "Build on macOS with Xcode installed." >&2; exit 1; }

mkdir -p dist
stage=$(mktemp -d "$PWD/dist/build.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/QuickSwitch.app"
executable="$app/Contents/MacOS/QuickSwitch"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
sed "s/@@VERSION@@/$version/g" Resources/Info.plist > "$app/Contents/Info.plist"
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
xcrun lipo "$executable" -verify_arch arm64 x86_64
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict --all-architectures --verbose=2 "$app"

archive="QuickSwitch-$version.zip"
ditto -c -k --keepParent "$app" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/check"
checked="$stage/check/QuickSwitch.app"
test -x "$checked/Contents/MacOS/QuickSwitch"
test "$(plutil -extract CFBundleShortVersionString raw "$checked/Contents/Info.plist")" = "$version"
codesign --verify --strict --all-architectures "$checked"
# Keep local installs outside the build output. Only the versioned ZIP is distributed.
mv -f "$stage/$archive" "dist/$archive"
echo "Created dist/$archive"
