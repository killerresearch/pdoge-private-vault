#!/bin/bash
# 99-stop-localnet.sh — Matikan LocalNet dan hapus datanya (down -v).
# Jalankan dari folder localnet/:  bash scripts/99-stop-localnet.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
QS_DIR="${QUICKSTART_DIR:-$ROOT/cn-quickstart}"
cd "$QS_DIR/quickstart" 2>/dev/null || { echo "ERROR: folder quickstart/ tidak ada di $QS_DIR"; exit 1; }
[ -f .env ] && IMAGE_TAG="$(grep -E '^IMAGE_TAG=' .env | cut -d= -f2 | tr -d ' "')"
export IMAGE_TAG
export LOCALNET_DIR="$PWD/docker/modules/localnet"
COMPOSE_FILE=""
for c in "$LOCALNET_DIR/docker-compose.yml" "$LOCALNET_DIR/docker-compose.yaml" "$LOCALNET_DIR/compose.yaml" "$LOCALNET_DIR/compose.yml"; do
  [ -f "$c" ] && COMPOSE_FILE="$c" && break
done
[ -n "$COMPOSE_FILE" ] || { echo "ERROR: file compose tidak ditemukan di $LOCALNET_DIR"; exit 1; }
docker compose -f "$COMPOSE_FILE" down -v
echo "LocalNet berhenti + data dihapus."
echo "Token lokal (bila ada) tetap di $ROOT/.token — hapus manual bila tidak perlu."
