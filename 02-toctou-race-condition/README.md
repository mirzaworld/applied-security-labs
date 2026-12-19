# Exploiting a Time-of-Check to Time-of-Use (TOCTOU) Race

Privilege escalation against a setuid-root program that checks a file's permissions and then opens it as two separate steps. The work was done in a disposable Docker container and checked by an independent validator, who reproduced the result.

## Setup
- **Build:** a container image built from a Dockerfile.
  - It compiles the vulnerable program `race` with `gcc` and makes it owned by root with mode `4755` (setuid root).
  - It creates two files: `secret`, owned by root and unreadable to normal users (holds `SECRET INFORMATION`), and `public`, owned by the unprivileged user `testing` (holds `PUBLIC INFORMATION`).
- **Attacker:** a shell inside the container as the unprivileged user `testing`.
- **The program:** `race` first asks whether the *real* user may read the requested file, then opens and prints it with *root's* effective privileges. Between the check and the open there is a window. The program reports the window each run, and it measured **about 590 to 670 microseconds**.

## Attack
1. **Swap the link.** A loop kept re-pointing a symbolic link named `flip` between `public` (which `testing` may read) and `secret` (which `testing` may not).
2. **Fire repeatedly.** A second loop ran `./race flip` over and over.
3. **Win the race.** When the link pointed to `public` at the check and to `secret` at the open, the permission check passed and root's open read the secret.

## Result
The output mixed three outcomes, which is the signature of a race being won some of the time:
- `You do not have access to flip`: the check saw `secret` and refused, so the defence held on that run.
- `PUBLIC INFORMATION`: the check and the open both saw `public`.
- `SECRET INFORMATION`: the check saw `public`, the open saw `secret`. **The unprivileged user read a root-only file.**

Across a few thousand attempts, `SECRET INFORMATION` came back many times. A second analyst, acting as validator, repeated the attack on their own system and confirmed the result.

## Why it works
`access()`, a path check, and `open()`, a path use, resolve the path name independently. Anything that can change what the name points to between the two calls defeats the check. A symbolic link in a directory the attacker controls is the simplest way. Running the program setuid root turns a logic bug into privilege escalation.

## Fixes, in order of strength
1. **Drop privileges before touching user-supplied paths.** Use `seteuid(getuid())`, open the file as the real user, then restore privileges if they are still needed. The kernel then does the permission check atomically at `open()`.
2. **Check the object you opened, not the name.** Open first (with `O_NOFOLLOW` to refuse symbolic links), then `fstat()` the file descriptor and decide.
3. **Remove setuid where possible.** Use a narrowly scoped service or capability instead of a setuid-root binary.
4. **Harden the platform.** Keep `fs.protected_symlinks=1` (the Linux default on most distributions), which blocks following symbolic links in sticky world-writable folders. Also audit setuid binaries as part of build review.

## Mapping
CWE-367 (TOCTOU race condition), MITRE ATT&CK T1068 (exploitation for privilege escalation), NIST SP 800-53 AC-6 (least privilege) and SA-11 (developer testing and evaluation).

## What is not published
The target program's source (`race.c`) and its Dockerfile were provided as the target and are not included. The original screenshots are withheld. They show a lab host name and account, and one is a photo that shows other people.
