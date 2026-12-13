# Security Policy

## Supported versions

| Version | Supported |
|---|---|
| 1.1.x | Yes |
| 1.0.x | No, upgrade to 1.1.x |

## Reporting a vulnerability

Report security vulnerabilities through kwtSMS support: https://www.kwtsms.com/support.html

Please include:
- Description of the vulnerability
- Steps to reproduce
- Potential impact

We respond within 48 hours. Do not disclose publicly until a fix is released.

## Scope

- The installer (`kwtsms-whm-get.sh`, `install.sh`, `uninstall.sh`): download checks, unpacking, file permissions
- API credential exposure in logs, WHM pages or command output
- Phone number exposure in logs
- Sending without the admin's consent (test mode, hourly cap, page budget)
