#!/bin/bash
# 06-faucet-cc.sh — Dana test CC (Canton Coin) untuk operator di LocalNet.
#
# JUJUR: tap faucet di LocalNet adalah langkah MANUAL lewat Wallet UI —
# tidak ada perintah CLI faucet yang terverifikasi untuk paket ini.
# Script ini (a) memeriksa Wallet UI app-provider bisa dijangkau,
# (b) memeriksa party VaultOperator sudah ada, lalu (c) mencetak langkah
# manualnya. Alasan: dokumentasi LocalNet menyebut "LocalNet runs its
# registry and the Canton Coin faucet" dan tap faucet dilakukan lewat
# Wallet SDK / Wallet UI (validator API port 2000/3000 lewat nginx);
# endpoint faucet programatiknya tidak dikutip di sini karena belum
# diverifikasi — jangan menebak endpoint.
#
# PENTING: ke-8 smoke test (05-smoke-tests.sh) TIDAK butuh CC asli —
# mereka memakai stand-in CcCoin yang di-mint issuer di dalam test.
# CC asli baru dibutuhkan saat integrasi instrumen nyata (desain §7 #2),
# yaitu setelah smoke test hijau.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LEDGER_HOST="${LEDGER_HOST:-localhost}"
LEDGER_PORT="${LEDGER_PORT:-3901}"
TOKEN="${TOKEN_FILE:-$ROOT/.token}"
export JAVA_HOME=~/workspace/tools/jdk-17.0.21.1+2
export TMPDIR=~/workspace/tools/tmp
export PATH="$JAVA_HOME/bin:$HOME/.daml/bin:$PATH"
unset http_proxy https_proxy HTTP_PROXY HTTPS_PROXY all_proxy ALL_PROXY

echo "== Cek Wallet UI app-provider =="
if curl -fsS -m 10 -o /dev/null http://wallet.localhost:3000/ 2>/dev/null; then
  echo "OK   http://wallet.localhost:3000 bisa dijangkau"
else
  echo "WARN  http://wallet.localhost:3000 tidak menjawab."
  echo "      Tambahkan ke /etc/hosts bila *.localhost tidak resolve:"
  echo "      127.0.0.1 wallet.localhost scan.localhost sv.localhost"
  echo "      (UI tidak wajib untuk smoke test — lanjutkan manual bila perlu.)"
fi
echo "== Cek party VaultOperator =="
if [ -f "$TOKEN" ] && command -v daml >/dev/null 2>&1; then
  daml ledger list-parties --host "$LEDGER_HOST" --port "$LEDGER_PORT" \
    --access-token-file "$TOKEN" 2>/dev/null | grep -i vaultoperator \
    && echo "OK   party VaultOperator ada" \
    || echo "WARN  party VaultOperator belum ada — jalankan: bash scripts/03-create-parties.sh"
else
  echo "WARN  token/daml tidak ada — lewati cek party."
fi
cat <<'EOF'
== Langkah manual — tap faucet CC (sekali saja) ==
1. Buka Wallet UI app-provider: http://wallet.localhost:3000
   (login sebagai user app-provider; bila diminta, itu wallet validator lokal.)
2. Tap faucet Canton Coin untuk party VaultOperator.
   (LocalNet menjalankan faucet CC-nya sendiri; CC di sini TIDAK bernilai.)
3. Kirim sebagian CC hasil faucet ke party VaultOperator bila faucet
   memberikannya ke party lain — saldo harus terlihat di wallet UI.
4. Verifikasi saldo di Scan UI: http://scan.localhost:4000
   (cari party VaultOperator / holdings CC-nya.)

Bila butuh faucet programatik (bukan manual), jalurnya adalah Wallet SDK
(dokumentasi LocalNet bagian "Test Token Standard flows": skrip Node.js
membuat external party, mengambil CC dari faucet, lalu transfer) — skrip
itu belum ditulis di paket ini karena endpoint pastinya belum diverifikasi
di sini. Jangan menebak endpoint faucet.
EOF
