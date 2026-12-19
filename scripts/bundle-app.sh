#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: ./scripts/bundle-app.sh [--release] [-h|--help]

Build Taskify and package it as .build/Taskify.app.
USAGE
}

configuration="debug"
while (($# > 0)); do
    case "$1" in
        --release)
            configuration="release"
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'Unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

if [[ "$configuration" == "release" ]]; then
    swift build -c release
    bin_path="$(swift build --show-bin-path -c release)"
else
    swift build
    bin_path="$(swift build --show-bin-path)"
fi

app_dir="$repo_root/.build/Taskify.app"
contents_dir="$app_dir/Contents"
icon_master="$repo_root/AppBundle/AppIcon-1024.png"

if [[ ! -f "$icon_master" ]]; then
    printf 'Missing master icon: %s\n' "$icon_master" >&2
    exit 1
fi

tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/taskify-iconset.XXXXXX")"
trap 'rm -rf "$tmp_dir"' EXIT
iconset_dir="$tmp_dir/AppIcon.iconset"
mkdir -p "$iconset_dir"

icon_specs=(
    "16 icon_16x16.png"
    "32 icon_16x16@2x.png"
    "32 icon_32x32.png"
    "64 icon_32x32@2x.png"
    "128 icon_128x128.png"
    "256 icon_128x128@2x.png"
    "256 icon_256x256.png"
    "512 icon_256x256@2x.png"
    "512 icon_512x512.png"
    "1024 icon_512x512@2x.png"
)
for spec in "${icon_specs[@]}"; do
    read -r size filename <<< "$spec"
    sips -s format png -z "$size" "$size" "$icon_master" --out "$iconset_dir/$filename" >/dev/null
done

rm -rf "$app_dir"
mkdir -p "$contents_dir/MacOS" "$contents_dir/Resources"
cp "$bin_path/Taskify" "$contents_dir/MacOS/Taskify"
cp "$repo_root/AppBundle/Info.plist" "$contents_dir/Info.plist"
iconutil -c icns "$iconset_dir" -o "$contents_dir/Resources/AppIcon.icns"
touch "$app_dir"
codesign --force --deep --sign - "$app_dir"
printf 'Ready to open: %s\n' "$app_dir"
