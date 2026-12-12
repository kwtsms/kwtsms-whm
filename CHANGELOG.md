# Changelog

## [1.0.0] - Unreleased

- First release: kwtSMS contact type for WHM Contact Manager.
- Alerts sent as one-line ASCII SMS through the kwtSMS API, cut to a page budget (1 to 7 pages, default 1).
- Test mode by default (`test=1`, nothing delivered) until "Send real SMS" is checked.
- Hourly cap (default 10) with one notice SMS when it is reached.
- One retry after 11 seconds when the API answers ERR028 (same number too soon).
- Log at `/var/log/kwtsms-whm.log` with masked numbers, no password, no message text.
- `install.sh`, `uninstall.sh` and `bin/kwtsms-whm-test`.
