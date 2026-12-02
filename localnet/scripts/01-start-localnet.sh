#!/bin/bash
# 01-start-localnet.sh — Nyalakan LocalNet (cn-quickstart) TANPA aplikasi QuickStart.
# Hanya butuh Docker + plugin Compose (tidak butuh Nix/direnv/JDK/Node).
# Jalankan dari folder localnet/:  bash scripts/01-start-localnet.sh
# Sumber perintah: https://docs.canton.network/sdks-tools/development-tools/localnet
# ("Start LocalNet without the QuickStart application").
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
QS_DIR="${QUICKSTART_DIR:-$ROOT/cn-quickstart}"
REPO_URL="https://github.com/hyperledger/cn-quickstart.git"

if ! command -v docker >/dev/null 2>&1; then echo "ERROR: docker tidak ditemukan."; exit 1; fi
if ! docker compose version >/dev/null 2>&1; then echo "ERROR: plugin 'docker compose' tidak ditemukan."; exit 1; fi

if [ ! -d "$QS_DIR" ]; then
  echo "Clone cn-quickstart ke $QS_DIR ..."
  git clone "$REPO_URL" "$QS_DIR" || {
    echo "ERROR: clone gagal. Clone manual repo yang ditautkan dari"
    echo "https://docs.canton.network/sdks-tools/development-tools/localnet"
    echo "ke $QS_DIR lalu jalankan lagi script ini."
    exit 1
  }
fi
cd "$QS_DIR/quickstart" || { echo "ERROR: folder quickstart/ tidak ada di $QS_DIR"; exit 1; }

# IMAGE_TAG = versi Splice yang di-pin cn-quickstart di .env
if [ -f .env ]; then IMAGE_TAG="$(grep -E '^IMAGE_TAG=' .env | cut -d= -f2 | tr -d ' "')"
else echo "ERROR: .env tidak ditemukan di $PWD"; exit 1; fi
[ -n "$IMAGE_TAG" ] || { echo "ERROR: IMAGE_TAG kosong di .env"; exit 1; }
export IMAGE_TAG
export LOCALNET_DIR="$PWD/docker/modules/localnet"
echo "IMAGE_TAG=$IMAGE_TAG"
echo "LOCALNET_DIR=$LOCALNET_DIR"

# PostgreSQL LocalNet mengikat 5432; alihkan bila sudah dipakai.
if (exec 3<>"/dev/tcp/127.0.0.1/5432" 2>/dev/null); then
  echo "Port 5432 sudah dipakai — pakai DB_PORT=5440"
  export DB_PORT=5440
fi

# Cari file compose modul LocalNet (namanya bisa berbeda antar versi cn-quickstart).
COMPOSE_FILE=""
for c in "$LOCALNET_DIR/docker-compose.yml" "$LOCALNET_DIR/docker-compose.yaml" "$LOCALNET_DIR/compose.yaml" "$LOCALNET_DIR/compose.yml"; do
  [ -f "$c" ] && COMPOSE_FILE="$c" && break
done
if [ -z "$COMPOSE_FILE" ]; then
  echo "ERROR: file compose modul LocalNet tidak ditemukan di $LOCALNET_DIR"
  echo "Buka https://docs.canton.network/sdks-tools/development-tools/localnet"
  echo "bagian 'Start LocalNet without the QuickStart application' dan jalankan"
  echo "perintah persis yang tertulis di sana (dengan LOCALNET_DIR dan IMAGE_TAG di atas)."
  exit 1
fi
echo "Compose file: $COMPOSE_FILE"
docker compose -f "$COMPOSE_FILE" up -d || exit 1

echo "Menunggu validator siap (maks ~10 menit) ..."
echo " - JSON API app-provider: http://localhost:3975/readyz"
echo " - Healthcheck Canton app-provider: http://localhost:3900/"
for i in $(seq 1 100); do
  if curl -fsS -m 5 http://localhost:3975/readyz >/dev/null 2>&1; then
    echo "READY: JSON API app-provider menjawab /readyz (HTTP 200)."
    echo " - Ledger API gRPC app-provider : localhost:3901"
    echo " - JSON API app-provider         : http://localhost:3975"
    echo " - Wallet UI app-provider        : http://wallet.localhost:3000"
    echo " - Wallet UI app-user            : http://wallet.localhost:2000"
    echo " - Scan UI                       : http://scan.localhost:4000"
    echo "Lanjut: bash scripts/02-gen-token.py lalu scripts/03-create-parties.sh"
    exit 0
  fi
  sleep 6
done
echo "TIMEOUT: validator belum ready setelah ~10 menit."
echo "Cek: docker compose -f $COMPOSE_FILE ps ; docker compose -f $COMPOSE_FILE logs --tail 100"
exit 1
