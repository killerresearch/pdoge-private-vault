#!/bin/bash
# 00-check-prereqs.sh — Cek prasyarat sebelum menjalankan LocalNet.
# Jalankan dari folder localnet/:  bash scripts/00-check-prereqs.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FAIL=0
need() { # need <cmd> <keterangan>
  if command -v "$1" >/dev/null 2>&1; then echo "OK   $1 ($2)"; else echo "HILANG  $1 ($2)"; FAIL=1; fi
}
echo "== Prasyarat PDOGE Private Vault — LocalNet =="
need docker "Docker Engine (untuk menjalankan cn-quickstart)"
need python3 "untuk membuat token JWT LocalNet (stdlib saja)"
need curl "untuk health check"
need git "untuk clone cn-quickstart"
if docker compose version >/dev/null 2>&1; then echo "OK   docker compose plugin"; else echo "HILANG  docker compose plugin (butuh Docker dengan plugin Compose)"; FAIL=1; fi
if command -v daml >/dev/null 2>&1; then echo "OK   daml ($(daml --version 2>/dev/null | head -1))"; else echo "HILANG  daml (Daml SDK 2.10.0 — lihat README)"; FAIL=1; fi
if command -v java >/dev/null 2>&1; then echo "OK   java ($(java -version 2>&1 | head -1))"; else echo "HILANG  java (Java 17+ — butuh untuk daml ledger/script)"; FAIL=1; fi
echo "--- port yang akan dipakai LocalNet (harus bebas / bisa dialihkan) ---"
for p in 5432 2000 3000 4000 2901 3901 4901 2975 3975 4975; do
  if (command -v ss >/dev/null 2>&1 && ss -tln 2>/dev/null | grep -q ":$p ") || (exec 3<>"/dev/tcp/127.0.0.1/$p" 2>/dev/null); then
    echo "SIBUK  port $p (sudah ada yang listen)"
    [ "$p" = "5432" ] && echo "       -> set DB_PORT=5440 sebelum start (lihat README §3)"
    [ "$p" = "2000" ] || [ "$p" = "3000" ] || [ "$p" = "4000" ] && echo "       -> nginx UI tidak akan jalan, tapi Ledger API tetap jalan"
  else
    echo "bebas  port $p"
  fi
done
echo "--- DAR ---"
if [ -f "$ROOT/../.daml/dist/pdoge-private-vault-0.1.0.dar" ]; then
  echo "OK   DAR ada: $ROOT/../.daml/dist/pdoge-private-vault-0.1.0.dar"
else
  echo "HILANG  DAR belum di-build — jalankan: cd $ROOT/.. && daml build"
  FAIL=1
fi
if [ "$FAIL" -eq 0 ]; then echo "== Semua prasyarat OK =="; else echo "== Ada prasyarat yang belum terpenuhi (lihat di atas) =="; exit 1; fi
