#!/bin/bash
# kwtsms-whm-get.sh: download, verify and install kwtSMS for WHM in one step.
#
# Run as root:
#   curl -fsSL https://github.com/kwtsms/kwtsms-whm/releases/latest/download/kwtsms-whm-get.sh -o kwtsms-whm-get.sh && bash kwtsms-whm-get.sh
#
# It downloads the release tarball and its .sha256 file from GitHub, checks the
# checksum (stops on a mismatch), unpacks to /root/kwtsms-whm-<version> and runs
# install.sh from there.
#
# Options:
#   --version X.Y.Z       release to install (default: the version of this script)
#   --file PATH           use a local tarball instead of downloading
#   --sha256 HEX          expected checksum for --file (default: PATH.sha256 if present)
#   -h, --help            show this help
set -euo pipefail

VERSION="1.1.1"
REPO_URL="https://github.com/kwtsms/kwtsms-whm"
UNPACK_PARENT="/root"
LOCAL_FILE=""
EXPECTED=""

usage() {
    sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

die() {
    echo "Error: $*" >&2
    exit 1
}

while [ $# -gt 0 ]; do
    case "$1" in
        --version)
            [ $# -ge 2 ] || die "--version needs a value"
            VERSION="$2"
            shift 2
            ;;
        --file)
            [ $# -ge 2 ] || die "--file needs a path"
            LOCAL_FILE="$2"
            shift 2
            ;;
        --sha256)
            [ $# -ge 2 ] || die "--sha256 needs a value"
            EXPECTED="$2"
            shift 2
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            die "unknown option: $1 (try --help)"
            ;;
    esac
done

if [ "$(id -u)" -ne 0 ]; then
    die "run as root."
fi

if ! printf '%s' "$VERSION" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$'; then
    die "version must look like 1.1.1"
fi
if [ -n "$EXPECTED" ] && ! printf '%s' "$EXPECTED" | grep -Eq '^[0-9A-Fa-f]{64}$'; then
    die "--sha256 must be 64 hex characters"
fi

NAME="kwtsms-whm-$VERSION"
TARBALL_NAME="$NAME.tar.gz"
TARGET="$UNPACK_PARENT/$NAME"

for tool in tar sha256sum grep awk; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool is required but not found."
done

if [ -n "$LOCAL_FILE" ]; then
    [ -f "$LOCAL_FILE" ] || die "file not found: $LOCAL_FILE"
    TARBALL="$LOCAL_FILE"
    if [ -z "$EXPECTED" ]; then
        if [ -f "$LOCAL_FILE.sha256" ]; then
            EXPECTED="$(awk 'NR==1 {print $1}' "$LOCAL_FILE.sha256")"
        else
            die "give --sha256 HEX or put $LOCAL_FILE.sha256 next to the file."
        fi
    fi
else
    if command -v curl >/dev/null 2>&1; then
        fetch() { curl -fsSL --proto '=https' --tlsv1.2 -o "$2" "$1"; }
    elif command -v wget >/dev/null 2>&1; then
        fetch() { wget -q --https-only -O "$2" "$1"; }
    else
        die "curl or wget is required."
    fi
    TARBALL="$UNPACK_PARENT/$TARBALL_NAME"
    BASE="$REPO_URL/releases/download/v$VERSION"
    echo "Downloading $BASE/$TARBALL_NAME"
    fetch "$BASE/$TARBALL_NAME" "$TARBALL" || die "download failed: $BASE/$TARBALL_NAME"
    fetch "$BASE/$TARBALL_NAME.sha256" "$TARBALL.sha256" || die "download failed: $BASE/$TARBALL_NAME.sha256"
    EXPECTED="$(awk 'NR==1 {print $1}' "$TARBALL.sha256")"
fi

printf '%s' "$EXPECTED" | grep -Eq '^[0-9A-Fa-f]{64}$' || die "no valid sha256 value found."
ACTUAL="$(sha256sum "$TARBALL" | awk '{print $1}')"
EXPECTED_LC="$(printf '%s' "$EXPECTED" | tr 'A-F' 'a-f')"
if [ "$ACTUAL" != "$EXPECTED_LC" ]; then
    echo "Expected: $EXPECTED_LC" >&2
    echo "Actual:   $ACTUAL" >&2
    die "sha256 mismatch, nothing was unpacked or installed."
fi
echo "sha256 OK: $ACTUAL"

# Every entry must sit inside kwtsms-whm-<version>/ and must not climb out of it.
LISTING="$(tar -tzf "$TARBALL" 2>/dev/null)" || die "$TARBALL is not a readable .tar.gz."
OUTSIDE="$(printf '%s\n' "$LISTING" | grep -Ev "^$NAME/" || true)"
[ -z "$OUTSIDE" ] || die "the tarball has entries outside $NAME/, not unpacking."
CLIMB="$(printf '%s\n' "$LISTING" | grep -E '(^|/)\.\.(/|$)' || true)"
[ -z "$CLIMB" ] || die "the tarball has '..' paths, not unpacking."
# Regular files and folders only: a symlink or hard link entry could point outside the target.
LINKS="$(tar -tvzf "$TARBALL" 2>/dev/null | grep -E '^[lh]' || true)"
[ -z "$LINKS" ] || die "the tarball has link entries, not unpacking."

# Keep an earlier unpacked copy instead of deleting it. A folder that holds only this script (taken out of the
# tarball to run it) is unpacked over, not kept as an old copy.
if [ -d "$TARGET" ] && [ "$(ls -A "$TARGET")" = "kwtsms-whm-get.sh" ]; then
    echo "Unpacking over $TARGET (it holds only kwtsms-whm-get.sh)"
elif [ -e "$TARGET" ]; then
    OLD="$TARGET.old.$(date +%Y%m%d%H%M%S)"
    mv "$TARGET" "$OLD"
    echo "Existing $TARGET moved to $OLD"
fi

tar -xzf "$TARBALL" -C "$UNPACK_PARENT"
[ -f "$TARGET/install.sh" ] || die "install.sh not found in $TARGET."

echo "Unpacked to $TARGET"
cd "$TARGET"
bash install.sh

echo
echo "Done. Follow the next steps printed above."
echo "Test command: /usr/local/cpanel/3rdparty/bin/perl $TARGET/bin/kwtsms-whm-test"
