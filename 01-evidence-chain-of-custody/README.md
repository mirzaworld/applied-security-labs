# Digital Evidence Chain of Custody with Signed Hand-offs

A Bash tool that lets three custodians pass a piece of digital evidence along and prove, at every hand-off, that the evidence has not changed and that the previous custodian really signed it.

## Problem
An evidence file is only useful in an investigation or a proceeding if every person who held it can show it was not altered while in their care. A shared folder and a spreadsheet log do not prove that. Each hand-off needs a fingerprint of the evidence, a time, and a signature that only the releasing custodian could have made.

## What the tool does
`custody.sh` runs in one of three roles.

| Role | Input | Checks before signing | Output |
|---|---|---|---|
| `-1` first custodian | evidence, own private key | evidence and key exist | `custodian1.zip` |
| `-2` second custodian | evidence, custodian 1 zip and public key, own private key | custodian 1 signature verifies against the evidence | `custodian2.zip` |
| `-3` third custodian | evidence, custodian 2 zip and public key, own private key | custodian 2 signature verifies against the evidence | `custodian3.zip` |

Each signed message is the SHA3-256 digest of the evidence followed by a UTC timestamp. The custodian signs it with OpenSSL (`openssl dgst -sha3-256 -sign`). The hand-off zip carries exactly two files, `timestamp.txt` and `signature.bin`. The evidence itself never goes into the zip, so it can travel on a separate, controlled channel.

## Defensive design choices
- **Fail closed.** `set -euo pipefail`, and every failure path goes through one `die` function that writes to stderr and exits non-zero. A failed verification stops the hand-off; nothing is signed.
- **Verify before you sign.** Custodians 2 and 3 rebuild the previous message from the evidence they actually hold and the previous timestamp, then verify. A changed byte or the wrong public key fails here.
- **Strict hand-off format.** The zip must contain exactly `timestamp.txt` and `signature.bin`. Anything extra or missing is rejected, which blocks smuggled files and renamed payloads.
- **No clobbering.** The script refuses to run if `timestamp.txt` or `signature.bin` already exists in the working folder.
- **Clean up.** Temporary files are created with `mktemp` and removed by a trap on `EXIT`, `INT` and `TERM`.
- **Dependency check.** It confirms `openssl`, `zip` and `unzip` are installed before doing anything.

## Evidence
[`sample-run.txt`](sample-run.txt) is a full run with three throwaway RSA-2048 key pairs and 4 KiB of random evidence (OpenSSL 4.1). It shows:
- the clean three-custodian chain succeeding;
- one appended byte in the evidence being caught at the next hand-off;
- the wrong custodian's public key being rejected;
- a hand-off zip with an extra file being rejected.

No keys are published. The keys used in the original exercise were generated for it and are not included.

## Limits and next improvement
Each custodian verifies only the custodian immediately before them. Custodian 3 trusts that custodian 2 checked custodian 1. A reviewer at the end therefore has to keep every zip and public key and verify all three links. The next version would hash the previous signature into each new message, so the final signature commits to the whole chain. It would also verify the full chain in one command, and use public keys pinned in advance (or certificates) rather than keys passed on the command line.

## Frameworks
NIST SP 800-86 (forensic data collection and integrity), NIST SP 800-61 (evidence gathering and handling during incident response), NIST SP 800-53 AU-10 (non-repudiation) and SI-7 (software, firmware and information integrity), FIPS 202 (SHA-3).

## Run it
```bash
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out c1_priv.pem
openssl pkey -in c1_priv.pem -pubout -out c1_pub.pem      # repeat for c2, c3
./custody.sh -1 evidence.bin c1_priv.pem custodian1.zip
./custody.sh -2 evidence.bin custodian1.zip c1_pub.pem c2_priv.pem custodian2.zip
./custody.sh -3 evidence.bin custodian2.zip c2_pub.pem c3_priv.pem custodian3.zip
```
