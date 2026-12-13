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
