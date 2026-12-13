# kwtSMS for WHM

Send cPanel WHM server alerts as SMS through [kwtSMS](https://www.kwtsms.com).

This adds a "kwtSMS" contact type to WHM > Server Contacts > Contact Manager, next to Email, Slack and Pushbullet. When WHM raises an alert at the importance level you chose, the alert goes out as an SMS to the numbers you configure.

## Requirements

- A WHM/cPanel server where you have root.
- A kwtSMS account with credits and API access: <https://www.kwtsms.com>
- cPanel's Perl with HTTP::Tiny, JSON::PP, IO::Socket::SSL and Net::SSLeay (the installer checks this).

## Install

One line, as root on the WHM server (it downloads the script, then runs it):

```
curl -fsSL https://raw.githubusercontent.com/kwtsms/kwtsms-whm/v1.1.0/kwtsms-whm-get.sh -o kwtsms-whm-get.sh && bash kwtsms-whm-get.sh
```

The script downloads the release tarball and its `.sha256` file, stops if the checksum does not match, unpacks to `/root/kwtsms-whm-1.1.0` and runs `install.sh` there. To use a tarball you already have: `bash kwtsms-whm-get.sh --file /root/kwtsms-whm-1.1.0.tar.gz --sha256 <hex>`.

The manual way:

1. Download `kwtsms-whm-1.1.0.tar.gz` and `kwtsms-whm-1.1.0.tar.gz.sha256` from the releases page of this repository.
2. Check it: `sha256sum -c kwtsms-whm-1.1.0.tar.gz.sha256`
3. Unpack it, then run as root inside the folder: `bash install.sh`

The installer copies two files into `/var/cpanel/perl/Cpanel/iContact/Provider/` and compile-checks them. Apart from the download in the one-line install, it makes no network calls.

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
/usr/local/cpanel/3rdparty/bin/perl /root/kwtsms-whm-1.1.0/bin/kwtsms-whm-test
```

It reads the saved WHM settings, sends "kwtSMS for WHM test from <hostname>" and prints `TEST MODE` clearly when real sending is off. It never prints the password.

WHM shows a Test link in Contact Manager only for its own types (Post to URL, Pushbullet and Slack). Use this command for kwtSMS.

## Costs and the hourly cap

Each SMS page uses kwtSMS credits, per recipient. To protect you from alert storms:

- Alerts are one line, plain ASCII, cut to the page budget you set (1 page = 160 characters, more pages = 153 each) and end in `...` when cut.
- At most "Max alerts per hour" are sent per server (default 10). After that, alerts are skipped and one short notice SMS is sent for that hour.
- Messages sent in test mode are held by kwtSMS until you delete them in the Queue of your account.

Activity is logged to `/var/log/kwtsms-whm.log` (root only): time, TEST or LIVE, masked numbers, pages, result, message ID or error code. The log never holds the password or the message text.

## Uninstall

Run `./uninstall.sh` as root. It removes only the two installed modules. The settings in `/etc/wwwacct.conf` and `/etc/wwwacct.conf.shadow`, the log and `/var/cpanel/kwtsms-whm/` are left; remove them by hand if you want.

## FAQ

**No SMS arrives.** Either "kwtSMS: send real SMS" is Off (test mode delivers nothing), or the Sender ID is still `KWT-SMS`, a shared test sender that is throttled and not for production. Check `/var/log/kwtsms-whm.log`: the line says TEST or LIVE and shows the result.

**Where are the API username and password?** On the API page of your kwtSMS account. They are separate from your login.

**Error ERR003 or ERR004.** Wrong API credentials, or API access is not enabled for the account.

**Error ERR024.** The API only accepts listed IPs. Add this server's IP in your kwtSMS API settings.

**Error ERR010 or ERR011.** No credits or not enough credits.

**Error ERR028.** Two alerts to the same number inside your account's duplicate window. The module waits 11 seconds and sends once more; a second ERR028 is reported as a failure.

## Upgrading from 1.0.0

1.1.0 renames the saved setting keys so WHM lists the fields in a sensible order. Run the installer again, then open WHM > Basic Setup and save the kwtSMS fields once. Until you do, the values saved by 1.0.0 are still used.

The installer then lists the old 1.0.0 setting names it finds in `/etc/wwwacct.conf` and `/etc/wwwacct.conf.shadow` (names only, never values). After you save the new fields, delete those lines: one of them holds the old API password.

## Tested on

Unit tests (`prove -Ilib -It/lib t/`, Perl core modules) and the installer in a clean container. Field order, defaults and the icon in WHM's own screens depend on your WHM version: if anything looks wrong, tell us the WHM version.

## Known gaps

- No Test link for kwtSMS in Contact Manager (WHM has them for its own types only); use the test command.
- No Arabic README yet.
- Default importance level of a new contact type is "All"; set it to "High only" by hand.

## Support

support@kwtsms.com, <https://www.kwtsms.com>

## License

MIT, see LICENSE.
