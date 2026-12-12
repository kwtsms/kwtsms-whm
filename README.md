# kwtSMS for WHM

Send cPanel WHM server alerts as SMS through [kwtSMS](https://www.kwtsms.com).

This adds a "kwtSMS" contact type to WHM > Server Contacts > Contact Manager, next to Email, Slack and Pushbullet. When WHM raises an alert at the importance level you chose, the alert goes out as an SMS to the numbers you configure.

## Requirements

- A WHM/cPanel server where you have root.
- A kwtSMS account with credits and API access: <https://www.kwtsms.com>
- cPanel's Perl with HTTP::Tiny, JSON::PP, IO::Socket::SSL and Net::SSLeay (the installer checks this).

## Install

1. Download the release tarball and its `.sha256` file from the releases page of this repository.
2. Check it: `sha256sum -c kwtsms-whm-1.0.0.tar.gz.sha256`
3. Unpack it and run as root: `./install.sh`

The installer copies two files into `/var/cpanel/perl/Cpanel/iContact/Provider/` and compile-checks them. It makes no network calls.

## Setup

1. Open WHM > Basic Setup and find the kwtSMS fields:

| Field | What to enter |
|---|---|
| Recipient phone numbers | Comma-separated, with country code, for example `965XXXXXXXX`. An 8-digit Kuwait number gets 965 added. Up to 200 numbers. |
| API username, API password | From the API page of your kwtSMS account. These are not your login name or your mobile number. |
| Sender ID | Default `KWT-SMS`. This is a shared test sender with throttled delivery. For real alerts, register a private Sender ID in your kwtSMS account and enter it here. |
| Send real SMS | Leave unchecked first. Unchecked = test mode: the request is sent with `test=1` and nothing is delivered. |
| Max SMS pages per alert | 1 to 7, default 1. |
| Max alerts per hour | Default 10. |

2. Run the test (below) in test mode and check the result.
3. Tick "Send real SMS" and save.

## Contact Manager importance

Open WHM > Server Contacts > Contact Manager and set the importance for the kwtSMS row. "High only" is recommended: every SMS costs credits, and the default level of a new contact type is "All".

Per-level recipients are not part of this package: Contact Manager sets the importance per contact type.

## Test command

```
/usr/local/cpanel/3rdparty/bin/perl bin/kwtsms-whm-test
```

It reads the saved WHM settings, sends "kwtSMS for WHM test from <hostname>" and prints `TEST MODE` clearly when real sending is off. It never prints the password.

## Costs and the hourly cap

Each SMS page uses kwtSMS credits, per recipient. To protect you from alert storms:

- Alerts are one line, plain ASCII, cut to the page budget you set (1 page = 160 characters, more pages = 153 each) and end in `...` when cut.
- At most "Max alerts per hour" are sent per server (default 10). After that, alerts are skipped and one short notice SMS is sent for that hour.
- Messages sent in test mode are held by kwtSMS until you delete them in the Queue of your account.

Activity is logged to `/var/log/kwtsms-whm.log` (root only): time, TEST or LIVE, masked numbers, pages, result, message ID or error code. The log never holds the password or the message text.

## Uninstall

Run `./uninstall.sh` as root. It removes only the two installed modules. The settings in `/etc/wwwacct.conf` and `/etc/wwwacct.conf.shadow`, the log and `/var/cpanel/kwtsms-whm/` are left; remove them by hand if you want.

## FAQ

**No SMS arrives.** Either "Send real SMS" is unchecked (test mode delivers nothing), or the Sender ID is still `KWT-SMS`, a shared test sender that is throttled and not for production. Check `/var/log/kwtsms-whm.log`: the line says TEST or LIVE and shows the result.

**Where are the API username and password?** On the API page of your kwtSMS account. They are separate from your login.

**Error ERR003 or ERR004.** Wrong API credentials, or API access is not enabled for the account.

**Error ERR024.** The API only accepts listed IPs. Add this server's IP in your kwtSMS API settings.

**Error ERR010 or ERR011.** No credits or not enough credits.

**Error ERR028.** Two alerts to the same number inside your account's duplicate window. The module waits 11 seconds and sends once more; a second ERR028 is reported as a failure.

## Tested on

Unit tests only (`prove -l t`, Perl core modules). It has not yet been tested on a real WHM server.

## Known gaps

- Not tested on a real WHM: the exact data WHM passes to a provider, whether Contact Manager shows a Test link for this type, and whether the files survive cPanel updates are unconfirmed.
- The icon is a placeholder square. TODO brand icon.
- No Arabic README yet.
- Default importance level of a new contact type is "All"; set it to "High only" by hand.

## Support

support@kwtsms.com, <https://www.kwtsms.com>

## License

MIT, see LICENSE.
