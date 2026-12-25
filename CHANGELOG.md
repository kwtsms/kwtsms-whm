# Changelog

## [1.1.1]

- The one-line install takes the newest release. The install script is now a file of the release.
- Upgrading keeps a dated copy of the two old files in `/var/cpanel/kwtsms-whm/`.
- `uninstall.sh` names the lines that still hold your API login.
- Smaller download: the release archives hold only the files a server needs.
- Bug fixes.

## [1.1.0]

- One-line install: download `kwtsms-whm-get.sh` and run it as root. It checks the download before installing.
- Basic Setup now lists the kwtSMS fields in a logical order: recipient numbers, API username, API password, Sender ID, send real SMS, max pages, max alerts per hour. Every field name starts with "kwtSMS".
- "Send real SMS" is now clearly On or Off, with Off (test mode) as the default. The help text no longer talks about a checkbox.
- The Sender ID, max pages (1) and max alerts per hour (10) show their defaults.
- The kwtSMS logo replaces the placeholder icon in Contact Manager.
- The test command now sends through the same code path as a real alert.
- Upgrading: save the kwtSMS fields once in Basic Setup. Values saved by 1.0.0 keep working until you do. The installer lists the old 1.0.0 setting names it finds, so you can delete them afterwards.

## [1.0.0]

- First release: kwtSMS contact type for WHM Contact Manager.
- Alerts sent as one-line ASCII SMS through the kwtSMS API, cut to a page budget (1 to 7 pages, default 1).
- Test mode by default (`test=1`, nothing delivered) until "Send real SMS" is checked.
- Hourly cap (default 10) with one notice SMS when it is reached.
- One retry after 11 seconds when the API answers ERR028 (same number too soon).
- Log at `/var/log/kwtsms-whm.log` with masked numbers, no password, no message text.
- `install.sh`, `uninstall.sh` and `bin/kwtsms-whm-test`.
