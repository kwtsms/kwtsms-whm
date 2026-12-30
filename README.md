<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/readme-header-dark.png">
  <img alt="kwtSMS: SMS gateway for Kuwait" src=".github/assets/readme-header-light.png">
</picture>

# kwtSMS for WHM

[![Release](https://img.shields.io/github/v/release/kwtsms/kwtsms-whm)](https://github.com/kwtsms/kwtsms-whm/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](https://opensource.org/license/mit)

Send cPanel WHM server alerts as SMS through kwtSMS, the Kuwaiti SMS gateway. Free and open source.

This adds a "kwtSMS" contact type to WHM > Server Contacts > Contact Manager, next to Email, Slack and Pushbullet. When WHM raises an alert at the importance level you chose, the alert goes out as an SMS to the numbers you configure.

All kwtSMS integrations: [kwtsms.com/integrations](https://www.kwtsms.com/integrations/)

kwtSMS delivers to Zain, Ooredoo, STC and Virgin in Kuwait and to more than 200 countries, with your own Sender ID, free API testing and credits that do not expire.

Video, WHM server alerts by SMS: [English](https://youtu.be/TcqxOZjTEYs) | [العربية](https://youtu.be/_jKxbl4gnXk)

## Features

- A kwtSMS contact type in WHM Contact Manager, with its fields in WHM Basic Setup.
- Alerts sent as one-line plain ASCII SMS, cut to a page budget you set (1 to 7 pages).
- Test mode by default: nothing is delivered until you turn on "kwtSMS: send real SMS".
- An hourly cap per server, with one notice SMS when it is reached.
- One retry after 11 seconds on ERR028 (same number too soon).
- A log of every send with masked numbers, never the password or the message text.
- Installer with a checksum check, and an uninstaller that removes only the two installed modules.

## Requirements

- A WHM/cPanel server where you have root.
- A kwtSMS account with credits and API access. Free signup: <https://www.kwtsms.com/cportal/signup/>
- cPanel's Perl with HTTP::Tiny, JSON::PP, IO::Socket::SSL and Net::SSLeay (the installer checks this).

## Install

One line, as root on the WHM server (it downloads the script, then runs it):

```
curl -fsSL https://github.com/kwtsms/kwtsms-whm/releases/latest/download/kwtsms-whm-get.sh -o kwtsms-whm-get.sh && bash kwtsms-whm-get.sh
```

The script downloads the release tarball and its `.sha256` file, stops if the checksum does not match, unpacks to `/root/kwtsms-whm-1.1.1` and runs `install.sh` there. To use a tarball you already have: `bash kwtsms-whm-get.sh --file /root/kwtsms-whm-1.1.1.tar.gz --sha256 <hex>`.

The manual way:

1. Download `kwtsms-whm-1.1.1.tar.gz` and `kwtsms-whm-1.1.1.tar.gz.sha256` from the releases page of this repository.
2. Check it: `sha256sum -c kwtsms-whm-1.1.1.tar.gz.sha256`
3. Unpack it, then run as root inside the folder: `bash install.sh`

The installer copies two files into `/var/cpanel/perl/Cpanel/iContact/Provider/` and compile-checks them. On an upgrade it first copies the two old files to `/var/cpanel/kwtsms-whm/backup-<date>/`, and puts them back if the install fails. Apart from the download in the one-line install, it makes no network calls.

## Verify the download

The release notes and the `kwtsms-whm-1.1.1.tar.gz.sha256` file on the releases page list the sha256 of the tarball; the one-line install and `sha256sum -c` check it for you. The release archives also carry GitHub build provenance. To check it:

```
gh attestation verify kwtsms-whm-1.1.1.tar.gz --repo kwtsms/kwtsms-whm
gh attestation verify kwtsms-whm-get.sh --repo kwtsms/kwtsms-whm
```

## Setup

1. **Install** (above).
2. **WHM > Basic Setup:** fill in the kwtSMS fields, listed here in the order WHM shows them.

| Field | What to enter |
|---|---|
| kwtSMS recipient phone numbers | Comma-separated, with country code, for example `965XXXXXXXX`. An 8-digit Kuwait number gets 965 added. Up to 200 numbers. |
| kwtSMS: API username | From the API page of your kwtSMS account. This is not your login name or your mobile number. |
| kwtSMS: API password | From the same API page. This is not your login password. |
| kwtSMS: Sender ID | Default `KWT-SMS`. This is a shared test sender with throttled delivery. For real alerts, register a private Sender ID in your kwtSMS account and enter it here. |
| kwtSMS: send real SMS | Off (default) = test mode: the request is sent with `test=1` and nothing is delivered. On = real SMS, credits are used. Leave it Off first. |
| kwtSMS: max SMS pages per alert | 1 to 7, default 1. |
| kwtSMS: max alerts per hour | Default 10. |

3. **WHM > Server Contacts > Contact Manager:** set the importance for the kwtSMS row. "High only" is recommended: every SMS costs credits, and the default level of a new contact type is "All". Contact Manager sets the importance per contact type; per-level recipients are not part of this package.
4. **Test:** run the test command (below) in test mode and check the result. Then set "kwtSMS: send real SMS" to On in Basic Setup and save.

## Test command

```
/usr/local/cpanel/3rdparty/bin/perl /root/kwtsms-whm-1.1.1/bin/kwtsms-whm-test
```

It reads the saved WHM settings, sends "kwtSMS for WHM test from <hostname>" and prints `TEST MODE` clearly when real sending is off. It never prints the password.

WHM shows a Test link in Contact Manager only for its own types (Post to URL, Pushbullet and Slack). Use this command for kwtSMS.

## Costs and the hourly cap

Each SMS page uses kwtSMS credits, per recipient. To protect you from alert storms:

- Alerts are one line, plain ASCII, cut to the page budget you set (1 page = 160 characters, more pages = 153 each) and end in `...` when cut.
- At most "Max alerts per hour" are sent per server (default 10). After that, alerts are skipped and one short notice SMS is sent for that hour.
- Messages sent in test mode are held by kwtSMS, with their credits, until you delete them from the Sending Queue of your account.

Activity is logged to `/var/log/kwtsms-whm.log` (root only): time, TEST or LIVE, masked numbers, pages, result, message ID or error code. The log never holds the password or the message text.

## Arabic

Alerts are sent as plain ASCII text so that each SMS stays within one 160-character page. Arabic and other non-ASCII characters in an alert are removed or replaced by an ASCII form. There is no Arabic README yet.

## FAQ

**No SMS arrives.** Either "kwtSMS: send real SMS" is Off (test mode delivers nothing), or the Sender ID is still `KWT-SMS`, a shared test sender that is throttled and not for production. Check `/var/log/kwtsms-whm.log`: the line says TEST or LIVE and shows the result.

**Where are the API username and password?** On the API page of your kwtSMS account. They are separate from your login.

**Error ERR003 or ERR004.** Wrong API credentials, or API access is not enabled for the account.

**Error ERR024.** The API only accepts listed IPs. Add this server's IP in your kwtSMS API settings.

**Error ERR010 or ERR011.** No credits or not enough credits.

**Error ERR028.** Two alerts to the same number inside your account's duplicate window. The module waits 11 seconds and sends once more; a second ERR028 is reported as a failure.

**What is a Sender ID?** The name shown as the sender on the phone. See the [Sender ID help](https://www.kwtsms.com/sender-id-help.html).

More answers: <https://www.kwtsms.com/faq/>

## Upgrading from 1.0.0

1.1.0 renames the saved setting keys so WHM lists the fields in a sensible order. Run the installer again, then open WHM > Basic Setup and save the kwtSMS fields once. Until you do, the values saved by 1.0.0 are still used.

The installer then lists the old 1.0.0 setting names it finds in `/etc/wwwacct.conf` and `/etc/wwwacct.conf.shadow` (names only, never values). After you save the new fields, delete those lines: one of them holds the old API password.

## Uninstall

Run `./uninstall.sh` as root. It removes only the two installed modules. If your kwtSMS API login is still saved in WHM, it names the lines to delete (never the values). The settings in `/etc/wwwacct.conf` and `/etc/wwwacct.conf.shadow`, the log and `/var/cpanel/kwtsms-whm/` are left; remove them by hand if you want.

## Tested on

- cPanel & WHM 138.0 (build 40) on CloudLinux 9.9: install, Basic Setup fields, Contact Manager row and icon, the test command in test mode, uninstall and reinstall.
- Unit tests (`prove -Ilib -It/lib t/`, Perl core modules) and the installer in a clean container.

Field order, defaults and the icon in WHM's own screens can differ on other WHM versions: if anything looks wrong, tell us your WHM version.

## Known gaps

- No Test link for kwtSMS in Contact Manager (WHM has them for its own types only); use the test command.
- Default importance level of a new contact type is "All"; set it to "High only" by hand.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Support

Help: https://www.kwtsms.com/support.html | FAQ: https://www.kwtsms.com/faq/ |
API: [developers](https://www.kwtsms.com/developers.html), [API reference](https://www.kwtsms.com/api-documentation.html) |
[Issues](https://github.com/kwtsms/kwtsms-whm/issues) | support@kwtsms.com

## Security

See [SECURITY.md](SECURITY.md). Report security problems privately, not in a public issue.

## License

MIT, (c) kwtSMS (BoxLink Center). See [LICENSE](LICENSE).
