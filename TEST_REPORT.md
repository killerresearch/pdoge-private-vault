# TEST_REPORT — PDOGE Private Vault prototype

**Tanggal laporan:** 2 Desember 2026 ~00:10 WIB
**Diperbarui:** 2 Desember 2026 ~23:30 WIB (percobaan `daml test` ulang 23:26 + jalur GitHub Actions disiapkan)
**Prototype:** `~/workspace/pdoge-private-vault/` — Daml SDK 2.10.0, Java 17 Temurin
**Desain:** `~/workspace/your_files/pdoge-private-swaps-desain.md` (§10 threat model, §11 invariant, §12 audit/mainnet)

> **Jujur di awal: TIDAK ADA SATU PUN test yang sudah tereksekusi.**
> Kode berhasil dikompilasi (`daml build` ✅), tapi kedua runner test
> (`daml test` dan `daml sandbox` + `daml script`) terblokir masalah
> lingkungan di VM ini — bukan karena test-nya gagal, melainkan karena
> runner-nya tidak bisa start. Rincian + bukti ada di §2 dan §3.
> Jangan klaim test "lolos" sebelum laporan ini diperbarui dengan hasil
> eksekusi yang sebenarnya.

---

## Ringkasan status

| Item | Status |
|---|---|
| `daml build` (kompilasi → DAR) | ✅ **LOLOS** |
| `daml test` (8 script, mesin in-memory) | ❌ **TERBLOKIR** — scenario service tidak bisa start (GRPCIOTimeout) |
| `daml sandbox` + `daml script` (ledger sungguhan) | ❌ **TERBLOKIR** — Canton mati saat start (client gRPC menerima byte non-HTTP/2 `"muse:"`); tracing 21:10 + 21:20 WIB mempersempit penyebab ke koneksi JVM → egress proxy (§8), penyebab pasti belum teridentifikasi |
| Test invariant baru (§11, I1–I10) | ✅ Ditulis + terkompilasi, **belum tereksekusi** |
| Integrasi instrumen $PDOGE SupaNova asli | ⏳ Belum — masih stand-in (lihat §5) |
| Frontend vault | ⏳ Belum dibangun |
| **Paket deployment LocalNet** (`localnet/`) | ✅ **Dibuat 2026-12-02 ~21:35** — script + README lengkap; **BELUM PERNAH DIEKSEKUSI** (Docker tidak ada di VM ini; sintaks shell/Python dicek, lihat §9) |
| **Brief aplikasi TestNet** (`~/workspace/your_files/pdoge-testnet-brief.md`) | ✅ **Dibuat 2026-12-02 ~21:35** — syarat + yang harus fikri siapkan; **belum ada yang diajukan** |

---

## 1. Yang lolos: `daml build`

- **Terakhir berhasil:** 2026-12-02 00:04 WIB (setelah test invariant baru ditambahkan).
- **Output:** `.daml/dist/pdoge-private-vault-0.1.0.dar` — 445.897 byte.
- **Warning satu-satunya:** 7-tuple di `setup` tidak punya instance Show/Eq
  (`File: daml/PrivateVaultTest.daml, Range: 30:1-30:6`) — tidak berbahaya,
  sudah ada sejak awal, tidak memengaruhi kompilasi.
- Artinya: **seluruh kode kontrak + semua 8 test script adalah Daml yang
  valid** — tidak ada error tipe, tidak ada choice/controller yang salah
  tulis, tidak ada fungsi yang tidak ditemukan. Ini membuktikan kode
  *terkompilasi*, bukan membuktikan logikanya benar saat jalan — itu
  tugas test di §2/§3 yang masih terblokir.

---

## 2. Yang terblokir: `daml test`

### Gejala

```
damlc: user error (Failed to start scenario service:
  BErrorClient (ClientIOError GRPCIOTimeout))
```

Terjadi konsisten ~4–5 detik setelah `daml test` dijalankan, pada
**4+ percobaan** (2026-12-01 ~23:52, ~23:53, ~23:53:55, dan
2026-12-02 00:06 WIB — termasuk setelah semua perbaikan di bawah).

### Bukti root-cause yang sudah dikumpulkan

1. **Service-nya sendiri sehat.** Dijalankan manual, `scenario-service.jar`
   start dalam ~4 detik (saat JVM hangat) dan mencetak `PORT=...` +
   `Server started.`
2. **Bukan startup yang lambat.** Log `--log-level DEBUG` menunjukkan
   damlc sudah melihat `Server started.` pada ~2,7 detik — dan gagal
   **setelah itu**. Jadi yang gagal adalah koneksi gRPC client damlc
   ke service, bukan start service-nya.
3. **Service bisa dijangkau dan bicara HTTP/2.** Service mengikat
   `[::ffff:127.0.0.1]:PORT` (IPv4-mapped). TCP connect mentah ke
   `127.0.0.1:PORT` berhasil; handshake HTTP/2 mentah (preface +
   frame SETTINGS) dibalas service dengan frame SETTINGS yang benar
   (40 byte). Jalur jaringan loopback sehat.
4. **Bukan urutan resolusi `localhost`.** Awalnya `localhost` resolve
   ke `::1` dulu (dan `::1` ditolak — tidak ada yang listen di sana).
   Diperbaiki via `/etc/gai.conf` (`precedence ::ffff:0:0/96 100`);
   `getaddrinfo("localhost")` kini mengembalikan `127.0.0.1` dulu —
   `daml test` **tetap gagal**.
   > **Catatan 2026-12-02 ~21:10:** pengecekan ulang menemukan baris
   > `precedence::ffff:0:0/96 100` di `/etc/gai.conf` **masih berkomentar**
   > — perbaikan itu TIDAK aktif lagi (kemungkinan terhapus saat VM
   > replacement; `/etc` tidak persisten). `localhost` kembali resolve
   > `::1` dulu. Ini bukan penyebab `daml test` gagal (waktu perbaikan
   > aktif pun `daml test` tetap gagal), tapi catatan ini penting untuk
   > debugging lanjutan: jangan mengandalkan `/etc/gai.conf` bertahan
   > antar restart VM.
5. **Bukan proxy env.** Menjalankan dengan semua variabel proxy di-unset
   (`http_proxy`, `https_proxy`, `HTTP_PROXY`, `HTTPS_PROXY`,
   `all_proxy`, `ALL_PROXY`) — **tetap gagal** dengan error yang sama.
6. **Bukan `--port` service.** `scenario-service.jar --port 6866`
   ditolak (`Unknown option --port`) — service memilih port sendiri
   dan mencetaknya; damlc membacanya dari stdout. Menjalankan jar
   tanpa argumen adalah cara yang benar.

### Kesimpulan sementara

Penyebabnya ada di interaksi client gRPC Haskell di dalam `damlc`
dengan VM ini, dan **belum terpecahkan**. Ini **bukan** masalah kode
kontrak (kode terkompilasi; service-nya sehat dan terjangkau).
Kandidat yang belum dicoba: menjalankan `daml test` di mesin/container
tanpa setup egress-proxy, atau di network namespace bersih; atau
melewati `daml test` sepenuhnya dan memakai `daml script` di ledger
(lihat §3 — yang itu pun terblokir, dengan penyebab berbeda).

### Percobaan ulang 2 Desember 2026 ~23:26 WIB (fikri: "Beresin 8 test Daml dulu")

- `daml test --jobs 1` dijalankan ulang dengan log penuh
  (`log/daml-test-20261202-2326.log`, 216 byte): hasil **SAMA** —
  `damlc: user error (Failed to start scenario service:
  BErrorClient (ClientIOError GRPCIOTimeout))`, exit code 1, ~5 detik.
  Tidak ada satu pun test yang tereksekusi. Blokir lokal terkonfirmasi
  ulang — bukan fluke.
- **Jalur GitHub Actions disiapkan (belum dieksekusi):**
  `.github/workflows/daml-test.yml` (runner ubuntu-latest, Java 17
  Temurin via setup-java@v4, install Daml SDK 2.10.0 via
  `curl -sSL https://get.daml.com/ | sh -s 2.10.0` — sintaks installer
  + aset `daml-sdk-2.10.0-linux.tar.gz` diverifikasi 2026-12-02,
  lalu `daml build` + `daml test --jobs 1`; YAML ter-parse dan
  langkah-langkahnya terverifikasi cocok dengan perintah yang
  didokumentasikan di §6) + `.gitignore` (`.daml/`, `*.dar`, `log/`,
  state LocalNet). **Repo BELUM dibuat dan BELUM ada yang di-push**
  — pembuatan repo + push menunggu parent (persetujuan fikri).
  Hipotesis: runner GitHub punya network normal (tanpa egress proxy),
  jadi scenario service seharusnya terjangkau — belum terbukti sampai
  workflow benar-benar jalan.

---

## 3. Yang terblokir: `daml sandbox` + `daml script`

### Gejala

`daml sandbox --dar .daml/dist/pdoge-private-vault-0.1.0.dar --port 6865`
memulai Canton, lalu Canton mati dengan:

```
io.grpc.StatusRuntimeException: INTERNAL: http2 exception
Caused by: io.netty.handler.codec.http2.Http2Exception:
  First received frame was not SETTINGS.
  Hex dump for first 5 bytes: 6d7573653a
```

Hex `6d7573653a` = ASCII `"muse:"` — client gRPC internal Canton
menerima teks biasa yang dimulai `"muse:"`, bukan frame HTTP/2
SETTINGS. Sesuatu yang bukan gRPC menjawab di sisi yang dihubungi
client ledger internal Canton. File port (`--port-file`) tidak pernah
tertulis — sandbox tidak pernah mencapai status ready — sehingga
`daml script` tidak bisa dicoba sama sekali.

### Yang sudah dicoba

- Menjalankan dengan semua variabel proxy di-unset — **error sama**.
- Memeriksa port 6865/6866 setelah Canton mati: tidak ada proses yang
  listen di sana (tidak ada tabrakan port yang terlihat saat itu).
- Alamat target koneksi yang gagal **tidak tercantum** di log, jadi
  tidak bisa dipastikan ke mana client itu menghubungi.

### Catatan insiden saat debugging

- `pkill -f "canton"` sempat membunuh shell sendiri karena pola
  `canton` cocok dengan baris perintah shell itu sendiri. Pelajaran:
  bunuh proses berdasarkan PID yang disimpan, jangan pernah `pkill -f`
  dengan pola yang ada di baris perintah sendiri.

---

## 4. Inventaris test (8 script — ditulis, terkompilasi, BELUM tereksekusi)

Pemetaan lengkap ke invariant ada di desain §11 (I1–I10).

| # | Test | Membuktikan |
|---|---|---|
| 1 | `testDepositTransferWithdraw` | Happy path: deposit 200 PDOGE → 2 note 100 → transfer privat ke Bob → Bob withdraw ke alamat baru. I1, I7, I8. |
| 2 | `testPrivateSwap` | Swap atomik: note 100 PDOGE Alice ↔ note 9 CC Carol; kedua note pindah pemilik sekaligus. I5, I10. |
| 3 | `testNegativeCases` (6 kasus) | Orang asing tidak bisa transfer note orang (I3); orang asing tidak bisa withdraw note orang (I3); denominasi bebas 137,5 ditolak (I4); jumlah deposit ≠ jumlah denominasi ditolak (I4); double-withdraw gagal (I2); swap dengan aset yang salah gagal atomik (I5/I10). |
| 4 | `testInvariantConservation` | **Baru.** Skenario multi-user/multi-operasi (Alice 3×100, Bob 1×1000, Carol 3×9 CC; transfer; withdraw; swap). Konservasi I1 + backing I6 + counter I9 dicek ulang **setelah setiap langkah** untuk PDOGE dan CC; I7/I8 dicek di tiap langkah. |
| 5 | `testInvariantDoubleSpend` | **Baru.** I2 lewat tiga jalur: withdraw→withdraw, swap→withdraw note lama, accept offer yang sama 2x — semuanya harus gagal. |
| 6 | `testInvariantFailedSwapUnchanged` | **Baru.** I5/I10: swap yang gagal (jumlah salah) tidak mengubah apa pun — pemilik, denominasi, jumlah note, dan offer tetap seperti semula. |
| 7 | `testInvariantOwnerOnlySwap` | **Baru.** I3 di sisi swap: orang asing tidak bisa accept offer dengan note orang lain; maker tidak bisa accept offer sendiri dengan note orang lain; taker yang dimaksud tetap bisa accept setelahnya. |
| 8 | `testKnownWeaknessDuplicateCommitment` | **Baru — mendokumentasikan kelemahan, bukan lolos/gagal keamanan.** Membuktikan dua note bisa dibuat dengan commitment/`noteId` yang sama (F-01, desain §10 T12): dua contract id berbeda, satu noteId. Tidak memungkinkan double-spend, tapi indexer off-ledger yang memakai noteId sebagai kunci akan bingung. Perbaikan masuk checklist audit §12. |

---

## 5. Apa yang masih simulasi / fake

- **Test berjalan di mesin in-memory** (`daml test`), bukan ledger Canton
  sungguhan — dan saat ini bahkan itu pun belum bisa jalan (§2).
- **`PdogeCoin` / `CcCoin` adalah stand-in**, bukan instrumen $PDOGE
  SupaNova asli dan bukan Canton Coin asli. Integrasi nyata = ganti
  stand-in dengan interface holding yang sebenarnya, lalu buktikan
  ulang semua invariant (§11, T13).
- **Commitment di test adalah label teks biasa** (`"cmt-..."`), BUKAN
  `sha256(denomination || secret)` yang sebenarnya. Penghitungan hash
  di sisi browser belum diimplementasikan.
- **Tidak ada frontend, participant, atau party key sungguhan.**
- **Terminal "GENERATE A PROOF" di website PDOGE tetap fake** (animasi
  browser) — tidak ada hubungannya dengan prototype ini dan tidak
  boleh disebut ZK.

---

## 6. Cara menjalankan ulang

Lingkungan yang sudah disiapkan di VM ini:

- Java 17 Temurin: `~/workspace/tools/jdk-17.0.21.1+2`
- Daml SDK 2.10.0: `~/.daml/bin` (instalasi manual; `/tmp` hanya
  tmpfs 512 MB, jadi selalu pakai `TMPDIR=~/workspace/tools/tmp`)
- Perintah build (berhasil):
  ```
  cd ~/workspace/pdoge-private-vault
  export JAVA_HOME=~/workspace/tools/jdk-17.0.21.1+2
  export TMPDIR=~/workspace/tools/tmp
  export PATH="$JAVA_HOME/bin:$HOME/.daml/bin:$PATH"
  daml build
  ```
  > **Jebakan shell (ditemukan 2026-12-02 ~21:30):** jangan gabungkan
  > ketiganya dalam satu baris `export` —
  > `export JAVA_HOME=... PATH="...$JAVA_HOME..."` mengekspansi
  > `$JAVA_HOME` **sebelum** assignment JAVA_HOME berlaku, jadi PATH
  > mendapat nilai kosong dan `java` tidak ditemukan. Selalu pakai
  > baris `export` terpisah seperti di atas (dan cek `which java`).
- Perintah test (saat ini terblokir, §2):
  ```
  daml test --jobs 1
  ```
- Perintah sandbox (saat ini terblokir, §3):
  ```
  daml sandbox --dar .daml/dist/pdoge-private-vault-0.1.0.dar \
    --port 6865 --port-file ~/workspace/tools/tmp/sandbox.port
  # setelah ready:
  daml script --dar .daml/dist/pdoge-private-vault-0.1.0.dar \
    --script-name PrivateVaultTest:testDepositTransferWithdraw \
    --ledger-host localhost --ledger-port 6865
  ```

## 7. Langkah selanjutnya untuk membuka blokir

1. ~~Coba `daml test` di mesin/container tanpa setup egress-proxy, atau
   di network namespace bersih.~~ **SUDAH DICOBA, GAGAL** — `unshare -n`
   tidak bisa menaikkan `lo` (Operation not permitted, tanpa
   CAP_NET_ADMIN). Jangan coba lagi di VM ini.
2. **Jalur utama sekarang: LocalNet** — paket `localnet/` (lihat §9).
   Jalankan di mesin yang punya Docker + ≥4 GB RAM bebas; 8 test dieksekusi
   di ledger asli lewat `05-smoke-tests.sh`.
3. Untuk sandbox di VM ini: penyebab pasti koneksi JVM → egress proxy
   (§8) masih belum teridentifikasi — butuh menangkap 194 byte balasan
   proxy sebelum JVM mati, atau menjalankan Canton di mesin tanpa egress
   proxy. Jangan ulangi run sandbox tanpa variasi baru.
4. Alternatif: `daml script` ke Canton testnet publik setelah akses
   party tersedia — butuh keputusan fikri di desain §9; brief syaratnya
   sudah ditulis (`~/workspace/your_files/pdoge-testnet-brief.md`),
   **belum ada yang diajukan**.

> **Update 2 Desember 2026 ~23:30 WIB:** percobaan lokal ulang gagal
> lagi (lihat §2) — jalur utama sekarang **GitHub Actions**
> (`.github/workflows/daml-test.yml`, sudah disiapkan + terverifikasi;
> repo belum dibuat, push menunggu persetujuan fikri). Bila workflow
> hijau, 8 test resmi tereksekusi untuk pertama kalinya. LocalNet
> tetap jalur cadangan (butuh mesin ber-Docker).

---

## 8. Sandbox run ulang 2026-12-02 21:10 + 21:20 WIB — tracing `"muse:"`

### Yang dilakukan

Dua run `daml sandbox` (proxy env di-unset, `TMPDIR=~/workspace/tools/tmp`,
`JAVA_HOME=~/workspace/tools/jdk-17.0.21.1+2`, log lengkap). Selama run,
sampling berkala `ss -tnp`, cek environment JVM live dari
`/proc/<pid>/environ`, dan replay percobaan koneksi ke proxy.

Log: `log/canton-20261202-2110.log`, `log/canton-20261202-2120.log`,
`log/ss-20261202-2110.log`, `log/ss-20261202-2120.log`,
`log/jvm-env-2120.log`; runner `run-sandbox-2110.sh` / `run-sandbox-2120.sh`.

### Gejala — sama seperti sebelumnya, plus detail baru

- Canton start, Ledger API mengikat `127.0.0.1:6865`, lalu participant
  mati dengan error yang sama: client gRPC internal menerima frame
  pertama bukan SETTINGS, hex `6d7573653a` (`"muse:"`).
- **Detail baru 1 — JVM sempat hidup lebih lama:** setelah main thread
  mati karena exception, JVM **tetap hidup ~3–4 menit** dengan Ledger API
  masih LISTENING (terkonfirmasi via `/proc/<pid>/net/tcp6`: port
  6865/6866/6867 di `::ffff:127.0.0.1`). Tapi API **tidak melayani**:
  `daml ledger list-parties --host localhost --port 6865` →
  `daml-helper: GRPCIOTimeout`. Jadi upload DAR / `daml script` tetap
  tidak mungkin. Semua PID sandbox mati sekitar ~21:25; port bebas lagi.
- **Detail baru 2 — smoking gun:** JVM Canton (pid 6980) memegang **satu
  koneksi TCP ke egress proxy Hatch `[fd8b:4f84:7d32:99::1]:3128`**
  (CLOSE-WAIT, 194 byte belum dibaca di receive buffer) — satu-satunya
  socket outbound JVM dalam 170 sampel; **tidak satu pun socket
  6865–6868 pernah muncul** di output `ss -tnp`.
- **Detail baru 3 — kontradiksi:** environment JVM yang ditangkap langsung
  dari `/proc/6980/environ` **tidak mengandung** `http_proxy` /
  `https_proxy` (launcher meng-unset-nya), dan cmdline-nya **tidak punya**
  flag `-D` proxy. Jadi **bagaimana** stack gRPC itu memilih proxy
  **belum teridentifikasi**. Bukan dari env, bukan dari flag JVM.
- **Replay proxy tidak mereproduksi `"muse:"`:** CONNECT ke
  `127.0.0.1:6865` lewat proxy → 0 byte (tutup cepat) pada percobaan
  ulang, menggantung 8 detik pada percobaan pertama; preface HTTP/2
  mentah ke proxy → 0 byte (ditutup). 194 byte balasan proxy yang
  sebenarnya hilang saat JVM exit — tidak sempat ditangkap.

### Temuan sampingan (terverifikasi 21:10–21:25)

- `/etc/gai.conf` fix TIDAK aktif (lihat catatan di §2 butir 4).
- `ss` tanpa `-l`/`-a` **tidak menampilkan** listening socket — pembacaan
  "tidak ada yang listen" sebelumnya sebagian adalah blind spot sampler.
- Tidak ada `JAVA_TOOL_OPTIONS` / `_JAVA_OPTIONS` di environment.
- `net.properties` punya `http.nonProxyHosts=localhost|127.*|[::1]`.
- iptables/nft tidak bisa dibaca (Operation not permitted) — intersepsi
  transparan **belum** bisa dikesampingkan, tapi `ss` menunjukkan JVM
  terhubung ke IP:port proxy secara langsung (redirect akan menunjukkan
  tujuan aslinya).
- String `"muse"` di biner Daml SDK adalah false positive
  ("museum"/"amusement").
- Java: Temurin 17 di `~/workspace/tools/jdk-17.0.21.1+2` (abaikan duplikat
  `jdk-17.0.21.1+2-jre`); `TMPDIR=~/workspace/tools/tmp`.

### Kesimpulan

`sandbox` **tetap terblokir di VM ini.** Bukti terkuat sekarang: JVM Canton
membuka koneksi ke egress proxy Hatch saat start, dan client gRPC internal
menerima balasan non-HTTP/2 dari arah itu. Tapi mekanisme pemilihannya
(env bersih, tanpa flag JVM) belum terungkap — **jangan klaim sudah
menemukan root cause**. Langkah berikutnya yang masuk akal: tangkap 194
byte balasan proxy sebelum JVM mati, atau jalankan Canton di mesin tanpa
egress proxy (LocalNet, §9).

---

## 9. Deliverable sesi ini (2026-12-02 ~21:05–21:35 WIB)

### Paket deployment LocalNet — `~/workspace/pdoge-private-vault/localnet/`

- `README.md` — gambaran LocalNet (3 validator + PostgreSQL + faucet CC),
  tabel port, cara auth JWT, langkah 0–6 + teardown, troubleshooting.
- `scripts/00-check-prereqs.sh` — cek docker/compose/daml/java/port + DAR.
- `scripts/01-start-localnet.sh` — clone cn-quickstart, `docker compose up -d`,
  tunggu `/readyz` (app-provider :3975). Cari file compose modul secara
  otomatis; bila tidak ditemukan, mencetak perintah manual persis dari docs.
- `scripts/02-gen-token.py` — token JWT HS256 LocalNet (secret `unsafe`,
  aud `https://canton.network.global`, sub `ledger-api-user`, 1 jam;
  Python stdlib saja) → `.token` (mode 600).
- `scripts/03-create-parties.sh` — alokasi VaultOperator, Alice, Bob,
  Carol, PdogeIssuer, CcIssuer di ledger app-provider (:3901).
- `scripts/04-upload-dar.sh` — upload DAR (build dulu bila belum ada).
- `scripts/05-smoke-tests.sh` — jalankan ke-8 test via `daml script`
  (dengan `set -o pipefail` supaya test gagal tidak dilaporkan lolos).
- `scripts/06-faucet-cc.sh` — cek Wallet UI + party, lalu langkah manual
  tap faucet (faucet programatik TIDAK ditulis — endpoint belum
  terverifikasi; 8 smoke test tidak butuh CC asli karena memakai
  stand-in `CcCoin`).
- `scripts/99-stop-localnet.sh` — `down -v`.
- `.env.example` — override LEDGER_HOST/PORT, TOKEN_FILE, DAR_PATH,
  QUICKSTART_DIR, DB_PORT.
- **Verifikasi yang dilakukan:** `bash -n` semua script .sh lolos;
  `02-gen-token.py` lolos parse AST; flag CLI diverifikasi lewat
  `daml ledger allocate-party --help`, `daml ledger upload-dar --help`,
  `daml script --help` (Daml 2.10.0); 8 nama test diverifikasi lewat grep
  di `PrivateVaultTest.daml`. **Tidak ada eksekusi end-to-end** — Docker
  tidak ada di VM ini. Jangan klaim paket ini "sudah dites".

### Brief aplikasi TestNet — `~/workspace/your_files/pdoge-testnet-brief.md`

Satu halaman (Indonesia): syarat Canton Network (sponsor SV, IP egress
allowlist 2–7 hari, onboarding secret 48 jam sekali pakai, persetujuan
Tokenomics Committee, form menolak email pribadi, reset 3–6 bulan),
yang harus fikri siapkan (keputusan §9 dulu, identitas, VPS/IP statis,
bukti test hijau di LocalNet), jalur LocalNet → DevNet → TestNet,
alternatif tanpa validator sendiri (belum terkonfirmasi), dan larangan
submit sebelum §9 selesai. **Tidak ada aplikasi yang diajukan.**

### Keputusan fikri yang masih dibutuhkan (desain §9 — belum berubah)

1. **Testnet mana** — rekomendasi: LocalNet → DevNet → TestNet.
2. **Operator vault** — fikri sendiri atau pihak ketiga (operator bisa
   melihat isi pool).
3. **Denominasi** — prototype 10/100/1.000 PDOGE; $PDOGE ~0,0001 CC
   membuat 100 PDOGE ≈ 0,01 CC — mungkin 10.000/100.000/1.000.000.
4. **Fee operator** — 0 atau tetap per aksi.
5. **OTC dua pihak vs AMM privat** di Fase 2 (AMM butuh oracle).
6. **Cap nilai** awal (mis. maks 1 jt PDOGE/user/hari sampai audit selesai).
7. Nama/narasi — tetap "Private Swaps & Transfers", jujur "confidential,
   not anonymous", jangan klaim "ZK"/"zero-knowledge"/"untraceable".
