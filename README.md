# Applied Security Labs
Hands-on work across three core security problems: proving digital evidence has not changed in transit, exploiting and fixing a race condition in privileged code, and finding and fixing cross-site scripting in a web app.

**Author:** Mirza Saad Ali Baig

## Highlights
- **Signed evidence hand-offs.** Wrote a Bash tool that lets three custodians pass digital evidence along with SHA3-256 fingerprints, UTC timestamps and RSA signatures. Each custodian verifies the previous signature before signing. A recorded run shows a one-byte change, a wrong key and a malformed hand-off all being rejected.
- **Race condition exploit.** Exploited a time-of-check to time-of-use race in a setuid-root program by flipping a symbolic link inside a window of about 600 microseconds. An unprivileged user read a root-only file, and an independent validator reproduced the result. Fixes are written up in order of strength.
- **XSS, two ways.** Built a Flask app with reflected and stored XSS, used both to show phishing and defacement payloads, and had the attack validated against a peer's instance. Review also found a more serious issue: the Werkzeug debugger was exposed on every interface.

## Projects
| # | Project | Focus | Key tools | Frameworks |
|---|---------|-------|-----------|------------|
| 01 | [Digital evidence chain of custody](01-evidence-chain-of-custody/) | Integrity, non-repudiation, fail-closed verification | Bash, OpenSSL (SHA3-256, RSA), zip | NIST SP 800-86, SP 800-61, SP 800-53 AU-10, SI-7 |
| 02 | [TOCTOU race condition](02-toctou-race-condition/) | Privilege escalation through a setuid race, and its fixes | Docker, gcc, symbolic links, shell loops | CWE-367, MITRE ATT&CK T1068, SP 800-53 AC-6 |
| 03 | [Reflected and stored XSS](03-web-xss-reflected-stored/) | Output encoding, CSP, debug exposure | Python, Flask, browser dev tools | CWE-79, CWE-489, OWASP ASVS V5, SP 800-53 SI-10 |

## Skills demonstrated
- **Digital forensics and incident response:** evidence integrity, chain of custody, hashing and digital signatures
- **Secure scripting:** strict-mode Bash, fail-closed error handling, input validation, safe temporary files
- **Software security:** race conditions, setuid risk, least privilege, symbolic-link attacks
- **Web application security:** XSS (reflected and stored), output encoding, Content Security Policy, secure cookies, debug-mode exposure
- **Frameworks:** NIST SP 800-61, SP 800-86 and SP 800-53; MITRE ATT&CK; CWE; OWASP ASVS

## Ethics & scope
All testing ran on the author's own machine, in disposable containers, or in a paired exercise where each participant attacked only an instance the partner was running for that purpose. No keys, third-party target code or screenshots that show personal details or other people are published.

## Use
Shared for professional evaluation. All rights reserved; see [LICENSE](LICENSE).
