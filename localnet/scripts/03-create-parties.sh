#!/bin/bash
# 03-create-parties.sh — Alokasikan party vault di participant app-provider.
# Party yang dibuat: VaultOperator, Alice, Bob, Carol, PdogeIssuer, CcIssuer.
# (Nama sama dengan yang dipakai test script di daml/PrivateVaultTest.daml.)
#
# CATATAN: test script mengalokasikan partynya sendiri lewat allocateParty,
# jadi langkah ini TIDAK wajib untuk smoke test (05). Langkah ini untuk alur
# manual/operator: party yang sudah ada di sini bisa dipakai frontend atau
# skrip Daml Script lain tanpa allocateParty ulang. Alokasi bersifat idempotent
# ("allocate ... if it doesn't exist") — aman dijalankan ulang.
#
# Auth: token dari 02-gen-token.py (sub=ledger-api-user, admin). Party yang
# dialokasikan lewat token itu otomatis bisa dipakai user tersebut.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LEDGER_HOST="${LEDGER_HOST:-localhost}"
LEDGER_PORT="${LEDGER_PORT:-3901}"
TOKEN="${TOKEN_FILE:-$ROOT/.token}"
export JAVA_HOME=~/workspace/tools/jdk-17.0.21.1+2
export TMPDIR=~/workspace/tools/tmp
export PATH="$JAVA_HOME/bin:$HOME/.daml/bin:$PATH"
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY all_proxy ALL_PROXY

command -v java >/dev/null 2>&1 || { echo "ERROR: java tidak ditemukan. Set JAVA_HOME ke JDK 17+."; exit 1; }
command -v daml >/dev/null 2>&1 || { echo "ERROR: daml tidak ditemukan di PATH."; exit 1; }
[ -f "$TOKEN" ] || { echo "ERROR: token tidak ada: $TOKEN — jalankan dulu: python3 scripts/02-gen-token.py"; exit 1; }

for party in VaultOperator Alice Bob Carol PdogeIssuer CcIssuer; do
  echo "--- allocate-party $party (ledger $LEDGER_HOST:$LEDGER_PORT) ---"
  daml ledger allocate-party --host "$LEDGER_HOST" --port "$LEDGER_PORT" \
    --access-token-file "$TOKEN" "$party" || {
      echo "ERROR: gagal mengalokasikan $party (cek token masih berlaku + LocalNet ready)"
      exit 1
    }
done
echo "== 6 party sudah ada di participant app-provider =="
echo "Verifikasi: daml ledger list-parties --host $LEDGER_HOST --port $LEDGER_PORT --access-token-file $TOKEN"
