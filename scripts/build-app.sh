#!/usr/bin/env sh
# PleyServer.app on a disk image, from a macOS release folder (deploy/macos), on a Mac:
#   ./scripts/build-app.sh dist/pley-server-<version>-macos-<arch> [<out dir>]
# Output: <out dir>/pley-server-<version>-macos-<arch>.dmg (default: dist).
# scripts/build.sh --archive runs it. deploy/macos/README.md says what the
# app does and how it opens; it is signed ad hoc, as the desktop app is.
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
macos="$root/deploy/macos"

[ $# -ge 1 ] || { echo "usage: $0 <release folder> [<out dir>]" >&2; exit 2; }
command -v hdiutil > /dev/null 2>&1 || { echo "hdiutil and codesign come with macOS" >&2; exit 2; }
release=$(cd "$1" && pwd)
name=$(basename "$release")
case "$name" in
    pley-server-*-macos-arm64) arch=arm64 ;;
    pley-server-*-macos-x86_64) arch=x86_64 ;;
    *) echo "$name isn't a macOS release folder (pley-server-<version>-macos-<arm64|x86_64>)" >&2; exit 2 ;;
esac
version=${name#pley-server-}
version=${version%-macos-"$arch"}
for f in pley pley-transcoder LICENSE.txt LICENSING.md README.md pley.example.toml; do
    [ -f "$release/$f" ] || { echo "$release has no $f" >&2; exit 2; }
done
out=${2:-$root/dist}
mkdir -p "$out"
out=$(cd "$out" && pwd)

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# The app: both programs side by side, as pley needs them, and pley-ffmpeg
# beside them where the release folder has it (scripts/build.sh --ffmpeg),
# the menu bar's Info.plist, the icon, the words macOS shows for it in each
# language, and the licenses, FFmpeg's with its sources in pley-ffmpeg/.
app="$work/image/PleyServer.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$release/pley" "$release/pley-transcoder" "$app/Contents/MacOS/"
ffmpeg=0
if [ -f "$release/ffmpeg" ]; then
    for f in ffprobe pley-ffmpeg/LICENSE.txt; do
        [ -f "$release/$f" ] || { echo "$release has ffmpeg but no $f" >&2; exit 2; }
    done
    ffmpeg=1
    cp "$release/ffmpeg" "$release/ffprobe" "$app/Contents/MacOS/"
    cp -R "$release/pley-ffmpeg" "$app/Contents/Resources/"
fi
chmod 755 "$app/Contents/MacOS/"*
sed -e "s/@VERSION@/$version/g" "$macos/Info.plist.in" > "$app/Contents/Info.plist"
grep -q '@[A-Z]*@' "$app/Contents/Info.plist" && { echo "Info.plist.in has a placeholder build-app.sh doesn't fill" >&2; exit 1; }
plutil -lint -s "$app/Contents/Info.plist"
printf 'APPL????' > "$app/Contents/PkgInfo"
cp -R "$macos/Resources/"*.lproj "$app/Contents/Resources/"
cp "$root/apps/server/assets/pley.icns" "$app/Contents/Resources/"
cp "$release/LICENSE.txt" "$release/LICENSING.md" "$release/README.md" "$release/pley.example.toml" \
    "$app/Contents/Resources/"

# Signed ad hoc: the linker signs each program but not the app around it,
# and Gatekeeper calls a downloaded app without a signature of its own
# damaged, with no way to open it. The programs first, as the app's
# signature covers what is in it.
xattr -cr "$app"
if [ "$ffmpeg" = 1 ]; then
    codesign --force --sign - "$app/Contents/MacOS/ffmpeg" "$app/Contents/MacOS/ffprobe"
fi
codesign --force --sign - "$app/Contents/MacOS/pley-transcoder"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"

# The disk image: the app beside a link to Applications, to drag it onto.
ln -s /Applications "$work/image/Applications"
dmg="$out/$name.dmg"
rm -f "$dmg"
# hdiutil sometimes finds the disk busy (Spotlight, an antivirus): try again.
for try in 1 2 3; do
    hdiutil create -quiet -volname PleyServer -srcfolder "$work/image" -fs HFS+ -format UDZO "$dmg" && break
    [ "$try" -lt 3 ] || exit 1
    rm -f "$dmg"
    sleep 5
done
echo "wrote $dmg"
