#!/bin/bash
# 05-smoke-tests.sh — Jalankan ke-8 Daml Script test vault di LocalNet (ledger asli).
# Tiap test mengalokasikan partynya sendiri (allocateParty) di dalam script,
# jadi tidak bergantung pada 03-create-parties.sh — tapi DAR harus sudah
# ter-upload (04-upload-dar.sh).
# Keluar 0 bila semua lolos; selain itu 1 + daftar yang gagal.
set -u
set -o pipefail # PENTING: tanpa ini, `daml script | tail` selalu lolos (exit code tail)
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
[ -f "$DAR" ] || { echo "ERROR: DAR tidak ada: $DAR — jalankan dulu: bash scripts/04-upload-dar.sh"; exit 1; }

TESTS="testDepositTransferWithdraw testPrivateSwap testNegativeCases testInvariantConservation testInvariantDoubleSpend testInvariantFailedSwapUnchanged testInvariantOwnerOnlySwap testKnownWeaknessDuplicateCommitment"
PASS=0; FAIL=0; FAILED=""
for t in $TESTS; do
  echo "=== $t ==="
  if daml script --dar "$DAR" --script-name "PrivateVaultTest:$t" \
      --ledger-host "$LEDGER_HOST" --ledger-port "$LEDGER_PORT" \
      --access-token-file "$TOKEN" 2>&1 | tail -5; then
    echo "PASS: $t"; PASS=$((PASS + 1))
  else
    echo "FAIL: $t"; FAIL=$((FAIL + 1)); FAILED="$FAILED $t"
  fi
done
echo "=============================="
echo "LOLOS: $PASS / 8    GAGAL: $FAIL / 8"
[ -n "$FAILED" ] && echo "Yang gagal:$FAILED"
[ "$FAIL" -eq 0 ] && echo "Semua 8 test lolos di ledger LocalNet (bukan in-memory)." && exit 0
echo "Ada test gagal — lihat output di atas; jangan lanjut ke TestNet sebelum hijau."
exit 1
