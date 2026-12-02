#!/bin/bash
# 04-upload-dar.sh — Upload DAR vault ke participant app-provider LocalNet.
# DAR dibangun dari repo ini (cd .. && daml build) bila belum ada.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LEDGER_HOST="${LEDGER_HOST:-localhost}"
LEDGER_PORT="${LEDGER_PORT:-3901}"
TOKEN="${TOKEN_FILE:-$ROOT/.token}"
DAR="${DAR_PATH:-$ROOT/../.daml/dist/pdoge-private-vault-0.1.0.dar}"
export JAVA_HOME=~/workspace/tools/jdk-17.0.21.1+2
export TMPDIR=~/workspace/tools/tmp
export PATH="$JAVA_HOME/bin:$HOME/.daml/bin:$PATH"
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY all_proxy ALL_PROXY

command -v java >/dev/null 2>&1 || { echo "ERROR: java tidak ditemukan. Set JAVA_HOME ke JDK 17+."; exit 1; }
command -v daml >/dev/null 2>&1 || { echo "ERROR: daml tidak ditemukan di PATH."; exit 1; }
[ -f "$TOKEN" ] || { echo "ERROR: token tidak ada: $TOKEN — jalankan dulu: python3 scripts/02-gen-token.py"; exit 1; }
if [ ! -f "$DAR" ]; then
  echo "DAR tidak ada — build dulu ..."
  (cd "$ROOT/.." && daml build) || { echo "ERROR: daml build gagal"; exit 1; }
fi
echo "Upload $DAR ke $LEDGER_HOST:$LEDGER_PORT ..."
daml ledger upload-dar --host "$LEDGER_HOST" --port "$LEDGER_PORT" \
  --access-token-file "$TOKEN" "$DAR" || {
    echo "ERROR: upload gagal. Kemungkinan: token kedaluwarsa (buat ulang lewat 02-gen-token.py)"
    echo "atau LocalNet belum ready (cek http://localhost:3975/readyz)."
    exit 1
  }
echo "== DAR ter-upload =="
echo "Lanjut: bash scripts/05-smoke-tests.sh"
