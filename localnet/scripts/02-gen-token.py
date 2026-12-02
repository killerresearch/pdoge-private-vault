#!/usr/bin/env python3
"""02-gen-token.py — Buat token JWT untuk Ledger API LocalNet (stdlib saja).

LocalNet (tanpa OAuth2/Keycloak) menerima JWT HS256 ("unsafe-jwt-hmac-256"):
  secret   = "unsafe"        (secret dev publik dari dokumentasi LocalNet)
  audience = "https://canton.network.global"
  subject  = "ledger-api-user" (admin di semua validator LocalNet)
Token berlaku 1 jam. Tulis ke localnet/.token (mode 600).

PERINGATAN: secret "unsafe" adalah secret dev PUBLIK yang tertulis di
dokumentasi Canton. Token ini hanya berlaku di LocalNet milik sendiri.
Jangan pernah pakai token/secret ini di jaringan bersama (DevNet/TestNet/
MainNet) — di sana token diterbitkan oleh Keycloak/validator masing-masing.

Sumber: https://docs.canton.network/sdks-tools/development-tools/localnet
("Authenticating to the Ledger API").
"""
import base64
import hashlib
import hmac
import json
import os
import sys
import time

SECRET = "unsafe"
AUDIENCE = "https://canton.network.global"
SUBJECT = "ledger-api-user"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def main() -> int:
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", ".token")
    now = int(time.time())
    header = {"alg": "HS256", "typ": "JWT"}
    payload = {"aud": AUDIENCE, "sub": SUBJECT, "exp": now + 3600, "iat": now}
    signing_input = (
        b64url(json.dumps(header, separators=(",", ":")).encode("ascii"))
        + "."
        + b64url(json.dumps(payload, separators=(",", ":")).encode("ascii"))
    )
    sig = hmac.new(
        SECRET.encode("ascii"), signing_input.encode("ascii"), hashlib.sha256
    ).digest()
    token = signing_input + "." + b64url(sig)
    with open(out, "w", encoding="ascii") as f:
        f.write(token)
    os.chmod(out, 0o600)
    print(f"Token ditulis ke {out} (berlaku 1 jam, sub={SUBJECT})")
    print("Pakai: daml ledger ... --access-token-file localnet/.token")
    return 0


if __name__ == "__main__":
    sys.exit(main())
