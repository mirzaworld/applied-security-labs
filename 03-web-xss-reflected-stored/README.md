# Reflected and Stored Cross-Site Scripting (XSS)

A deliberately vulnerable Flask application, written to show both main kinds of XSS. It was exploited locally, and a peer then validated it in a system-owner and validator exercise.

## The application
[`xss_demo_app.py`](xss_demo_app.py) has two routes. Each builds HTML with Python f-strings and inserts user input without encoding it.

| Route | Input | Flaw | Type |
|---|---|---|---|
| `/hello?name=` | query string | `name` is placed straight into the `<h1>` | Reflected |
| `/view_comments` | POST form | every comment is kept in memory and written back into the page for every visitor | Stored |

## Exploitation
- **Reflected:** a crafted `/hello?name=` link carrying a script payload ran in the browser of whoever opened it. One payload raised a fake prompt asking the user to call a named person with their password. This is how a reflected XSS link becomes a phishing tool on a trusted domain.
- **Stored:** a comment holding a script payload ran for every later visitor to `/view_comments`. One payload rewrote the page to show a defacement message.
- **Peer validation:** in the group exercise one student ran the app as system owner, and another attacked it as validator. A stored payload left a message on the owner's page that named both roles, showing that the attack worked against someone else's running instance.

## Second finding: debug server exposed
The app ends with `app.run(host='0.0.0.0', port=8080, debug=True)`. Debug mode with the Werkzeug debugger, bound to every interface, gives anyone who can reach the port an interactive Python console when an error page appears. That means remote code execution if the PIN protection is bypassed or leaked (CWE-489, active debug code). It is a worse finding than the XSS and is easy to miss in a lab app.

## Fixes
1. **Encode output by context.** Render through Jinja2 templates (`render_template`), which escape HTML by default, or wrap values in `markupsafe.escape()`. Never build HTML with f-strings from user input.
2. **Validate input**, and for stored content keep only an allow-list of formatting, or none.
3. **Content Security Policy** with no `unsafe-inline` scripts, so an injected script tag does not run even if encoding is missed.
4. **Cookie flags** `HttpOnly`, `Secure` and `SameSite` to limit what a script that does run can steal.
5. **Debug off, local only.** Use `debug=False` outside development and bind to `127.0.0.1` unless remote access is needed.

## Mapping
CWE-79 (cross-site scripting), CWE-489 (active debug code), OWASP Top 10 Injection category, OWASP ASVS V5 (validation, sanitisation and encoding), NIST SP 800-53 SI-10 (information input validation) and SA-11 (developer testing).

## Run it (local only)
```bash
python3 -m venv .venv && . .venv/bin/activate && pip install flask
python3 xss_demo_app.py      # then browse to http://127.0.0.1:8080/hello?name=test
```
Run it only on your own machine; it is vulnerable by design. Screenshots are withheld because they show browser tabs with personal and classmates' details.
