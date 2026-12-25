#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ "$(uname -s)" != Darwin ]]; then
  echo "The native Peek app requires macOS and Apple's developer tools." >&2
  exit 1
fi
mkdir -p build/modules
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
compiler="${SWIFT_EXEC:-swiftc}"
common=(-swift-version 5 -sdk "$sdk" -module-cache-path build/modules)
sources=(mac/Sessions.swift mac/Vault.swift mac/Archive.swift mac/Prompt.swift mac/Server.swift)

if [[ "$1" == test ]]; then
  "$compiler" "${common[@]}" "${sources[@]}" mac/tests/main.swift -o build/PeekTests
  build/PeekTests "$PWD/build/www"
  exit 0
fi

[[ "$1" == package ]] || exit 2
# File providers may attach Finder metadata to .app folders in Documents.
# Stage in the local temporary directory so signing sees only our resources.
stage="$(mktemp -d "${TMPDIR:-/tmp}/peek-package.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/Peek.app"
contents="$app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources/Licenses" dist
for arch in arm64 x86_64; do
  echo "Compiling Peek for $arch"
  "$compiler" "${common[@]}" -O -module-name Peek -target "$arch-apple-macosx13.0" \
    "${sources[@]}" mac/main.swift -o "$stage/Peek-$arch"
done
binary="$contents/MacOS/Peek"
lipo -create "$stage/Peek-arm64" "$stage/Peek-x86_64" -output "$binary"
lipo "$binary" -verify_arch arm64 x86_64
chmod 755 "$binary"
cp -X mac/Info.plist "$contents/"
plutil -lint "$contents/Info.plist"
cp -X mac/Peek.icns mac/laptop.png "$contents/Resources/"
cp -RX build/www "$contents/Resources/"
cp -X LICENSE "$contents/Resources/Licenses/Peek.txt"
for lib in react react-dom scheduler lucide-react; do
  cp -X "node_modules/$lib/LICENSE" "$contents/Resources/Licenses/$lib.txt"
done

# This community beta has a local ad hoc signature and no Apple notarization.
codesign --force --sign - --options runtime --timestamp=none "$app"
codesign --verify --all-architectures --deep --strict --verbose=2 "$app"
"$binary" --self-test
archive="Peek-macOS-universal.zip"
ditto -c -k --keepParent --norsrc --noextattr "$app" "$stage/$archive"
ditto -x -k "$stage/$archive" "$stage/verify"
codesign --verify --all-architectures --deep --strict "$stage/verify/Peek.app"
"$stage/verify/Peek.app/Contents/MacOS/Peek" --self-test
mv "$stage/$archive" "dist/$archive"
(cd dist && shasum -a 256 "$archive" > "$archive.sha256" && shasum -a 256 -c "$archive.sha256")
