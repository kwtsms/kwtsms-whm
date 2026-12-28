#!/bin/bash
# Install kwtSMS for WHM: copies the two Perl modules into cPanel's site-local tree.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root." >&2
    exit 1
fi

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST=/var/cpanel/perl/Cpanel/iContact/Provider

if [ -x /usr/local/cpanel/3rdparty/bin/perl ]; then
    PERL=/usr/local/cpanel/3rdparty/bin/perl
else
    PERL="$(command -v perl || true)"
fi
if [ -z "$PERL" ]; then
    echo "No perl found." >&2
    exit 1
fi
echo "Using perl: $PERL"

missing=0
for mod in HTTP::Tiny JSON::PP IO::Socket::SSL Net::SSLeay; do
    if ! "$PERL" "-M$mod" -e1 2>/dev/null; then
        echo "Missing Perl module in $PERL: $mod" >&2
        missing=1
    fi
done
if [ "$missing" -ne 0 ]; then
    echo "Aborting: HTTPS to kwtSMS needs all four modules." >&2
    exit 1
fi

# An upgrade keeps a copy of the files that work now.
STATE=/var/cpanel/kwtsms-whm
install -d -m 0700 -o root -g root "$STATE"
BACKUP=""
if [ -f "$DEST/KwtSMS.pm" ] && [ -f "$DEST/Schema/KwtSMS.pm" ]; then
    BACKUP="$STATE/backup-$(date +%Y%m%d%H%M%S)"
    install -d -m 0700 -o root -g root "$BACKUP" "$BACKUP/Schema"
    cp -p "$DEST/KwtSMS.pm" "$BACKUP/KwtSMS.pm"
    cp -p "$DEST/Schema/KwtSMS.pm" "$BACKUP/Schema/KwtSMS.pm"
    echo "Copy of the installed files: $BACKUP"
fi

rollback() {
    if [ -n "$BACKUP" ]; then
        cp -p "$BACKUP/KwtSMS.pm" "$DEST/KwtSMS.pm"
        cp -p "$BACKUP/Schema/KwtSMS.pm" "$DEST/Schema/KwtSMS.pm"
        echo "Install failed, the files from before are back in place." >&2
        exit 1
    fi
    rm -f "$DEST/KwtSMS.pm" "$DEST/Schema/KwtSMS.pm"
    echo "Install failed, the two files were removed again." >&2
    exit 1
}
trap rollback ERR

install -d -m 0755 -o root -g root "$DEST" "$DEST/Schema"
install -m 0644 -o root -g root "$SRC/lib/Cpanel/iContact/Provider/KwtSMS.pm" "$DEST/KwtSMS.pm"
install -m 0644 -o root -g root "$SRC/lib/Cpanel/iContact/Provider/Schema/KwtSMS.pm" "$DEST/Schema/KwtSMS.pm"
for f in "$DEST/Schema/KwtSMS.pm" "$DEST/KwtSMS.pm"; do
    "$PERL" -I/var/cpanel/perl -I/usr/local/cpanel -c "$f" || rollback
done
trap - ERR

# Version 1.0.0 saved its settings under older names, the API password among them. List the names (never the values).
OLD_KEYS=""
for f in /etc/wwwacct.conf /etc/wwwacct.conf.shadow; do
    [ -r "$f" ] || continue
    found="$(grep -E '^KWTSMS(USERNAME|PASSWORD|SENDER|LIVE|MAXPAGES|HOURLYCAP)( |$)' "$f" | awk '{print $1}' | tr '\n' ' ' || true)"
    [ -z "$found" ] || OLD_KEYS="$OLD_KEYS    $f: $found
"
done

cat <<MSG

kwtSMS for WHM installed.

Next steps:
  1. WHM > Basic Setup: fill in the kwtSMS fields (recipient numbers, API
     username and password from the API page of your kwtSMS account, Sender ID).
     Leave "kwtSMS: send real SMS" Off first: that is test mode, nothing is delivered.
  2. WHM > Server Contacts > Contact Manager: set the kwtSMS importance.
     "High only" is recommended, every SMS costs credits.
  3. Run the test:  $PERL $SRC/bin/kwtsms-whm-test
  4. When the test passes, set "kwtSMS: send real SMS" to On in Basic Setup.
MSG

if [ -n "$OLD_KEYS" ]; then
    printf '\nOld 1.0.0 settings found (names only):\n%s' "$OLD_KEYS"
    echo "  After you fill in the new kwtSMS fields in Basic Setup, delete these lines from those files."
fi
