#!/bin/bash
# Remove kwtSMS for WHM: deletes only the two Perl modules this package installed.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root." >&2
    exit 1
fi

DEST=/var/cpanel/perl/Cpanel/iContact/Provider
rm -f "$DEST/KwtSMS.pm" "$DEST/Schema/KwtSMS.pm"

cat <<MSG
kwtSMS for WHM removed (KwtSMS.pm and Schema/KwtSMS.pm).
Left in place on purpose:
  - the KWTSMS* and CONTACTKWTSMS lines in /etc/wwwacct.conf and /etc/wwwacct.conf.shadow
  - /var/log/kwtsms-whm.log and /var/cpanel/kwtsms-whm/
Remove them by hand if you want them gone.
MSG

# Names only, never the values.
for f in /etc/wwwacct.conf /etc/wwwacct.conf.shadow; do
    [ -r "$f" ] || continue
    found="$(grep -E '^KWTSMS(1USERNAME|2PASSWORD|USERNAME|PASSWORD)( |$)' "$f" | awk '{print $1}' | tr '\n' ' ' || true)"
    [ -z "$found" ] || printf '\nYour kwtSMS API login is still saved. To remove it, delete these lines from %s: %s\n' "$f" "$found"
done
