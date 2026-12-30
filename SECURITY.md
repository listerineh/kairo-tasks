# Security policy

## Reporting a vulnerability

Report vulnerabilities privately through GitHub: **Security → Report a vulnerability** on this repository ([private vulnerability reporting](https://docs.github.com/code-security/security-advisories/guidance-on-reporting-and-writing-information-about-vulnerabilities/privately-reporting-a-security-vulnerability)). Do not open a public issue, pull request or discussion.

Include:

- what is affected (app screen, table, bucket, Edge Function);
- steps to reproduce or a proof of concept;
- the impact you see (data exposed, actions possible);
- the app version and platform, if relevant.

## What to expect

| Step | Target |
| --- | --- |
| Acknowledgement | Within 3 business days |
| Initial assessment | Within 7 business days |
| Fix for a confirmed high or critical issue | As soon as possible, normally within 30 days |

You will be kept informed until the issue is resolved, and credited in the advisory if you wish.

## Supported versions

| Version | Supported |
| --- | --- |
| Latest release (2.x) | Yes |
| Older releases | No; update to the latest |

## Scope

In scope: the mobile app, the Supabase schema and its Row Level Security policies, Storage buckets, and the Edge Functions in `supabase/functions/`.

Out of scope: denial of service, social engineering, findings that need a rooted or jailbroken device with the user's own credentials, and issues in third-party services (Supabase, Firebase, the stores) themselves. Report those to the vendor.

Please do not access, modify or delete other users' data while testing. Use accounts you own.

How data is protected is described in [privacy and data protection](docs/security/privacy.md).
