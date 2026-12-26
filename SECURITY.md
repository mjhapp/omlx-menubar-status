# Security Policy

## Reporting a vulnerability

**Please do not open a public issue for security vulnerabilities.**

Use GitHub's private vulnerability reporting for this repository (the
"Report a vulnerability" button on the Security tab).

Please include:

- A description of the issue and its impact
- Steps to reproduce, ideally with a proof of concept
- Affected versions — the app version (shown in the dashboard footer)
  and the oMLX server version

You should get an acknowledgment within a few days. Please give the
project a reasonable window to ship a fix before any public disclosure.

## Scope notes

- The app runs sandboxed and talks only to the oMLX servers the user
  configures. Server URLs and API keys are stored locally (API keys in
  the Keychain). There is no telemetry or analytics.
- Official releases are signed with a Developer ID certificate and
  notarized by Apple. Builds from source are unsigned (ad-hoc) and are
  not covered by this policy.
