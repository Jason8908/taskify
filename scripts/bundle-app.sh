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
rm -rf "$app_dir"
mkdir -p "$contents_dir/MacOS" "$contents_dir/Resources"
cp "$bin_path/Taskify" "$contents_dir/MacOS/Taskify"
cp "$repo_root/AppBundle/Info.plist" "$contents_dir/Info.plist"
codesign --force --deep --sign - "$app_dir"
printf 'Ready to open: %s\n' "$app_dir"
