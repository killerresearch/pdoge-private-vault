# PDOGE Private Vault — Paket Deployment LocalNet

Paket ini menjalankan vault `pdoge-private-vault` (Daml) di **LocalNet Canton**
— jaringan Canton lokal lengkap dengan 3 validator — supaya ke-8 test script
bisa dieksekusi di **ledger asli** (bukan in-memory), setelah `daml test` dan
`daml sandbox` terbukti terblokir di VM ini (lihat `../TEST_REPORT.md` §3/§8).

> **STATUS JUJUR — BELUM DITES.** Paket ini ditulis dari dokumentasi resmi
> Canton LocalNet (docs.canton.network, diperbarui 18 Nov 2026) + verifikasi
> flag CLI Daml 2.10.0 (`daml ledger allocate-party/upload-dar`, `daml script
> --help`, 2026-12-02). **Docker TIDAK ada di VM ini, jadi tidak satu pun
> script di sini pernah dieksekusi.** Jalankan di mesin yang punya Docker.
> Bila ada langkah yang gagal, laporkan output persisnya — jangan menebak.

## Apa itu LocalNet

LocalNet (cn-quickstart) menjalankan, di Docker:

| Komponen | Peran |
|---|---|
| **sv** (Super Validator) | synchronizer (sequencer + mediator) + aplikasi SV |
| **app-provider** | participant + wallet — **di sinilah DAR di-upload & test jalan** |
| **app-user** | participant + wallet kedua |
| PostgreSQL, JSON API, Scan, wallet UI | pendukung; faucet CC ikut jalan di LocalNet |

Port (pola `<prefix><suffix>`, suffix: ledger API 901, admin 902, JSON API 975,
validator admin 903, healthcheck HTTP 900, gRPC 961):

| Layanan | sv | app-provider | app-user |
|---|---|---|---|
| Ledger API (gRPC) | localhost:4901 | **localhost:3901** | localhost:2901 |
| JSON API | :4975 | **:3975** | :2975 |
| Healthcheck HTTP | :4900 | :3900 | :2900 |
| Wallet UI | http://sv.localhost:4000 | **http://wallet.localhost:3000** | http://wallet.localhost:2000 |
| Scan UI | http://scan.localhost:4000 | — | — |

## Prasyarat (mesin tujuan)

- Docker Engine + plugin `docker compose`
- git, curl, python3 (stdlib saja)
- Daml SDK 2.10.0 (`daml` di PATH) + Java 17+
- Port bebas: 5432 (PostgreSQL; bisa dialihkan ke 5440), 2000/3000/4000 (nginx UI),
  2901/3901/4901 (ledger), 2975/3975/4975 (JSON API)
- RAM: LocalNet menjalankan 3 validator + PostgreSQL — siapkan ≥ 4 GB bebas
  (VM ini hanya punya ~1,7 GB bebas; **jangan jalankan LocalNet di VM ini**).

## Cara menjalankan (berurutan)

```bash
cd pdoge-private-vault/localnet
bash scripts/00-check-prereqs.sh   # 0. cek docker/daml/java/port + DAR
bash scripts/01-start-localnet.sh  # 1. clone cn-quickstart, docker compose up -d, tunggu ready
python3 scripts/02-gen-token.py    # 2. token JWT LocalNet (1 jam) -> .token
bash scripts/03-create-parties.sh  # 3. alokasi party VaultOperator, Alice, Bob, Carol, PdogeIssuer, CcIssuer
bash scripts/04-upload-dar.sh     # 4. upload DAR ke participant app-provider
bash scripts/05-smoke-tests.sh    # 5. jalankan ke-8 Daml Script -> PASS/FAIL per test
bash scripts/06-faucet-cc.sh      # 6. faucet CC (manual lewat Wallet UI) + verifikasi
bash scripts/99-stop-localnet.sh  # 9. matikan LocalNet + hapus data (down -v)
```

Variabel yang bisa di-override (lihat `.env.example`):
`LEDGER_HOST` (default localhost), `LEDGER_PORT` (default 3901),
`TOKEN_FILE` (default `localnet/.token`), `DAR_PATH`,
`QUICKSTART_DIR` (default `localnet/cn-quickstart`).

## Auth — token JWT LocalNet

LocalNet **tanpa** aplikasi QuickStart menjalankan OAuth2 **mati**, jadi
Ledger API menerima JWT HS256 ("unsafe-jwt-hmac-256"):

- secret `unsafe`, audience `https://canton.network.global`,
  subject `ledger-api-user` — user ini admin di semua validator LocalNet
  (bisa upload DAR, alokasi party, kelola user).
- Token dibuat oleh `02-gen-token.py` (Python stdlib: `hmac` + `base64` saja),
  berlaku 1 jam, disimpan di `.token` (mode 600).
- Party yang dialokasikan lewat token ini otomatis bisa dipakai user itu
  (hak CanActAs/CanReadAs diberikan saat alokasi).
- **Secret `unsafe` adalah secret dev PUBLIK dari dokumentasi Canton.**
  Token ini hanya berlaku di LocalNet milik sendiri. Jangan pernah dipakai
  di jaringan bersama (DevNet/TestNet/MainNet) — di sana auth memakai
  Keycloak/validator masing-masing.
- Bila `make setup` pernah dijalankan (mode QuickStart app, OAuth2 nyala),
  token shared-secret **tidak** berlaku — paket ini memakai jalur tanpa-app,
  jadi OAuth2 mati.

## Alur smoke test (deposit → transfer → withdraw → swap)

`05-smoke-tests.sh` menjalankan ke-8 test dari `daml/PrivateVaultTest.daml`
di ledger app-provider (port 3901). Tiap test mengalokasikan partynya sendiri
dan memakai **stand-in** `CcCoin`/`PdogeCoin` yang di-mint issuer di dalam
test — **tidak butuh CC asli**. Yang diuji:

1. `testDepositTransferWithdraw` — deposit → transfer privat → withdraw
2. `testPrivateSwap` — swap privat dua pihak (atomic)
3. `testNegativeCases` — deposit 0, transfer ke diri sendiri, dsb. ditolak
4. `testInvariantConservation` — I1: total note = total deposit − withdraw
5. `testInvariantDoubleSpend` — I2: note tidak bisa dipakai dua kali
6. `testInvariantFailedSwapUnchanged` — I3: swap gagal = keadaan utuh
7. `testInvariantOwnerOnlySwap` — I4: hanya pemilik yang bisa swap
8. `testKnownWeaknessDuplicateCommitment` — **DIHARAPKAN GAGAL**
   (mendokumentasikan kelemahan yang sudah diketahui: commitment yang sama
   bisa dipakai ulang — lihat TEST_REPORT.md §5. Bila test ini tiba-tiba
   lolos, berarti ada yang berubah di kontrak; catat.)

Sukses = test 1–7 PASS dan test 8 gagal dengan cara yang sudah
didokumentasikan. **CC asli baru dibutuhkan setelah ini**, saat integrasi
instrumen nyata (desain §7 #2) — faucet ada di langkah 6.

## Troubleshooting

- **Port 5432 sudah dipakai** → script 01 otomatis memakai `DB_PORT=5440`.
- **Port 2000/3000/4000 sibuk** → UI nginx tidak jalan, tapi Ledger API
  tetap jalan; smoke test tidak butuh UI.
- **`*.localhost` tidak resolve** → tambahkan ke `/etc/hosts`:
  `127.0.0.1 wallet.localhost scan.localhost sv.localhost`.
- **Token kedaluwarsa** (error auth setelah ±1 jam) → jalankan ulang
  `python3 scripts/02-gen-token.py`.
- **File compose modul tidak ditemukan** (script 01 gagal) → buka
  https://docs.canton.network/sdks-tools/development-tools/localnet bagian
  "Start LocalNet without the QuickStart application" dan jalankan perintah
  persis yang tertulis di sana dengan `LOCALNET_DIR` + `IMAGE_TAG` yang
  dicetak script. Jangan menebak nama file compose.
- **`daml ledger` / `daml script` GRPCIOTimeout padahal LocalNet ready**
  (gejala yang sama seperti `daml sandbox` di VM ini — klien gRPC
  ter-routing ke egress proxy): pastikan variabel proxy benar-benar unset
  di shell itu (script sudah meng-unset-nya); bila tetap gagal, jalankan
  dari mesin **tanpa** egress proxy. Lihat `../TEST_REPORT.md` §8.
- **OAuth2 aktif** (Keycloak) → paket ini tidak berlaku; matikan mode
  QuickStart-app atau jalankan LocalNet tanpa-app seperti langkah 1.

## Referensi

- LocalNet: https://docs.canton.network/sdks-tools/development-tools/localnet
  (diakses 2026-12-02; halaman diperbarui 2026-11-18)
- Desain vault: `../your_files/pdoge-private-swaps-desain.md` (§9, §12)
- Status jujur: `../TEST_REPORT.md`
