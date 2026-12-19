#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'USAGE'
Usage: ./scripts/release.sh <version> [--build <number>] [--dry-run] [-h|--help]

Build, test, version-stamp, zip, checksum, and publish a GitHub Release for Taskify.

Arguments:
  <version>           Release version, with or without leading "v" (e.g. 0.1.0 or v0.1.0)

Options:
  --build <number>    CFBundleVersion value (default: git commit count on HEAD)
  --dry-run           Run tests, build, stamp, re-sign, zip, and checksum without tagging,
                      pushing, or publishing to GitHub
  -h, --help          Show this help message
USAGE
}

raw_version=""
build_number=""
dry_run=0

while (($# > 0)); do
    case "$1" in
        --build)
            if (($# < 2)); then
                printf 'Missing value for --build\n' >&2
                usage >&2
                exit 2
            fi
            build_number="$2"
            shift
            ;;
        --dry-run)
            dry_run=1
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        -*)
            printf 'Unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
        *)
            if [[ -n "$raw_version" ]]; then
                printf 'Unexpected argument: %s\n' "$1" >&2
                usage >&2
                exit 2
            fi
            raw_version="$1"
            ;;
    esac
    shift
done

if [[ -z "$raw_version" ]]; then
    printf 'Missing required <version> argument.\n' >&2
    usage >&2
    exit 2
fi

short_version="${raw_version#v}"
if [[ ! "$short_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]]; then
    printf 'Invalid version "%s". Expected semantic version such as 0.1.0 or v0.1.0.\n' "$raw_version" >&2
    exit 2
fi
tag="v${short_version}"

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

if [[ -z "$build_number" ]]; then
    build_number="$(git rev-list --count HEAD)"
fi

if [[ ! "$build_number" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    printf 'Invalid --build value "%s". Expected digits or dot-separated digits (e.g. 42).\n' "$build_number" >&2
    exit 2
fi

if [[ -n "$(git status --porcelain)" ]]; then
    printf 'Git working tree is not clean. Commit or stash changes before releasing.\n' >&2
    exit 1
fi

current_branch="$(git rev-parse --abbrev-ref HEAD)"
if [[ "$current_branch" != "main" ]]; then
    if ((dry_run)); then
        printf 'Note: running --dry-run on branch "%s" (real releases require "main").\n' "$current_branch"
    else
        printf 'Refusing to release from branch "%s". Switch to "main" first.\n' "$current_branch" >&2
        exit 1
    fi
fi

if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
    if ((dry_run)); then
        printf 'Note: local tag "%s" already exists.\n' "$tag"
    else
        printf 'Tag "%s" already exists locally.\n' "$tag" >&2
        exit 1
    fi
fi

if ((!dry_run)); then
    if ! command -v gh >/dev/null 2>&1; then
        printf 'GitHub CLI (gh) is required to publish a release.\n' >&2
        exit 1
    fi
    if ! gh auth status >/dev/null 2>&1; then
        printf 'GitHub CLI is not authenticated. Run "gh auth login" first.\n' >&2
        exit 1
    fi
fi

printf 'Running swift test...\n'
swift test

printf 'Building release app bundle...\n'
./scripts/bundle-app.sh --release

app_dir="$repo_root/.build/Taskify.app"
plist_path="$app_dir/Contents/Info.plist"

printf 'Stamping version %s (build %s) into Info.plist...\n' "$short_version" "$build_number"
plutil -replace CFBundleShortVersionString -string "$short_version" "$plist_path"
plutil -replace CFBundleVersion -string "$build_number" "$plist_path"
plutil -lint "$plist_path" >/dev/null

printf 'Re-signing %s ad-hoc...\n' "$app_dir"
codesign --force --deep --sign - "$app_dir"
codesign --verify --deep --strict "$app_dir"

arch="$(uname -m)"
release_dir="$repo_root/.build/releases/$tag"
archive_name="Taskify-${tag}-${arch}.zip"
archive_path="$release_dir/$archive_name"
checksum_path="${archive_path}.sha256"

rm -rf "$release_dir"
mkdir -p "$release_dir"

printf 'Archiving %s...\n' "$archive_name"
ditto -c -k --keepParent "$app_dir" "$archive_path"
(
    cd "$release_dir"
    shasum -a 256 "$archive_name" > "${archive_name}.sha256"
)

printf '\nRelease artifacts ready:\n'
printf '  Archive:  %s\n' "$archive_path"
printf '  SHA-256:  %s\n' "$(cat "$checksum_path")"

if ((dry_run)); then
    printf '\nDry run complete. No git tag, push, or GitHub Release was created.\n'
    printf 'To publish for real, run on main:\n'
    printf '  git tag -a %s -m "Release %s"\n' "$tag" "$tag"
    printf '  git push origin main %s\n' "$tag"
    printf '  gh release create %s %s %s --title "Taskify %s" --generate-notes\n' \
        "$tag" "$archive_path" "$checksum_path" "$tag"
    exit 0
fi

printf 'Tagging %s...\n' "$tag"
git tag -a "$tag" -m "Release $tag"

printf 'Pushing main and %s to origin...\n' "$tag"
git push origin main "$tag"

printf 'Creating GitHub Release %s...\n' "$tag"
gh release create "$tag" \
    "$archive_path" \
    "$checksum_path" \
    --title "Taskify $tag" \
    --generate-notes
