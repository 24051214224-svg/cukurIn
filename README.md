# CukurIn

CukurIn adalah aplikasi reservasi barbershop. Pelanggan dapat melihat layanan
dan barber, mengajukan reservasi, memeriksa status serta antrean, dan melihat
riwayatnya. Repository ini berisi aplikasi Flutter customer dan REST API
Node.js/Express yang menggunakan PostgreSQL.

## Struktur dan arsitektur

```text
Frontend/                 Aplikasi Flutter untuk customer dan admin
API/src/                  REST API Express; entry point API/src/server.js
API/database/migrations/  Skema PostgreSQL berurutan
API/database/seeds/       Data awal layanan/gaya rambut dan seed barber
Backend/                  Placeholder (.gitkeep), bukan server aktif
src/                      File service lama; bukan entry point API aktif
```

```text
Flutter (Customer / Admin)
  -- HTTP/JSON; Bearer token untuk endpoint terautentikasi -->
Express REST API (API/src)
  -- SQL melalui node-postgres (pg) -->
PostgreSQL (database cukurin_db)
```

Flutter menyimpan access token login menggunakan secure storage. API menangani
autentikasi, validasi, dan aturan bisnis; PostgreSQL menyimpan data aplikasi.
API memeriksa koneksi database saat startup, tetapi tidak menjalankan migration
secara otomatis. `Backend/` hanya berisi placeholder; server aktif adalah
`API/src/server.js`. Folder root `src/` bukan entry point server.

## Teknologi dan prasyarat

| Komponen | Versi / catatan |
|---|---|
| Flutter | Flutter 3.47.2 dan Dart 3.13.2 digunakan untuk pemeriksaan di workspace ini. |
| Dart SDK | `Frontend/pubspec.yaml` mensyaratkan `^3.13.2`. |
| Node.js | Node.js 18 atau lebih baru (Express 5 mensyaratkan Node >=18); workspace ini menggunakan Node 26.13.1. |
| npm | API memakai `package-lock.json` lockfile v3; workspace ini menggunakan npm 11.20.0. |
| Express | 5.3.0; dependency API dikunci melalui `API/package-lock.json`. |
| PostgreSQL | Versi mayor tidak dipatok oleh repository. Gunakan PostgreSQL 13+ untuk fungsi `gen_random_uuid()` yang dipakai schema. |
| `psql` | Diperlukan untuk membuat database dan menerapkan file SQL migration. |
| Chrome / Android Emulator | Opsional, untuk menjalankan Flutter pada target tersebut. |

Flutter package utama yang dideklarasikan adalah `http`, `flutter_secure_storage`,
dan `google_fonts`. API menggunakan `pg` untuk koneksi PostgreSQL serta
`swagger-jsdoc` dan `swagger-ui-express` untuk dokumentasi API. Repository tidak
menyediakan konfigurasi Docker Compose.

## Menyiapkan API dan PostgreSQL

Langkah berikut ditujukan untuk database development baru. Jangan jalankan
ulang seluruh migration pada database yang telah berisi data.

1. Pasang dan jalankan PostgreSQL. Di Windows, pastikan service PostgreSQL
   berjalan (misalnya melalui aplikasi **Services**). Pastikan command-line
   client `psql` tersedia.
2. Dari PowerShell pada root repository, pasang dependency dan buat konfigurasi
   lokal:

   ```powershell
   Set-Location .\API
   npm ci
   Copy-Item .env.example .env
   ```

3. Edit `API/.env` hanya di komputer lokal. Isi konfigurasi koneksi database
   (`DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`) sesuai PostgreSQL
   Anda, dan tetapkan `JWT_SECRET` dengan nilai acak yang kuat. `PORT` memilih
   port API (default server: `3000`). Pengaturan lain yang tersedia antara lain
   `JWT_EXPIRES_IN`, `BUSINESS_TIME_ZONE`, dan `LOYALTY_RUPIAH_PER_POINT`.

   Buat nilai secret secara lokal, misalnya dengan Node.js:

   ```powershell
   node -e "console.log(require('node:crypto').randomBytes(32).toString('hex'))"
   ```

   Masukkan hasilnya langsung ke file lokal Anda; jangan menaruhnya di README,
   issue, screenshot, atau Git. Jangan membagikan isi `.env`. File template
   `.env.example` berisi contoh konfigurasi, bukan konfigurasi database Anda.

4. Buat database kosong. Sesuaikan variabel PowerShell berikut agar sama dengan
   koneksi lokal yang Anda tetapkan di `API/.env`; port `5433` adalah nilai
   contoh template dan dapat berbeda pada instalasi PostgreSQL Anda.

   ```powershell
   $DbHost = '127.0.0.1'
   $DbPort = 5433
   $DbUser = 'postgres'
   $DbName = 'cukurin_db'

   psql -h $DbHost -p $DbPort -U $DbUser -d postgres `
     -c "CREATE DATABASE $DbName;"
   if ($LASTEXITCODE -ne 0) { throw 'Pembuatan database gagal.' }
   ```

   `psql` dapat meminta password database secara interaktif.

5. Terapkan migration SQL secara berurutan ke database kosong. Repository belum
   menyediakan migration runner umum; server API tidak menerapkan migration
   otomatis. Perintah ini mengirim urutan file `001`–`020` ke satu sesi `psql`
   dan berhenti jika terjadi error:

   ```powershell
   $MigrationCommands = Get-ChildItem .\database\migrations\*.sql |
     Sort-Object Name |
     ForEach-Object { '\i "' + $_.FullName.Replace('\', '/') + '"' }

   $MigrationCommands | psql -h $DbHost -p $DbPort -U $DbUser `
     -d $DbName -v ON_ERROR_STOP=1
   if ($LASTEXITCODE -ne 0) { throw 'Penerapan migration gagal.' }
   ```

   Migration mencakup user, barber, layanan, jadwal, booking, antrean,
   review, gaya rambut, portfolio, voucher, loyalty, pembayaran, notifikasi,
   lifecycle antrean, time-off, relasi barber-layanan, status pembayaran, dan
   dukungan antrean walk-in.

   **Catatan migration:** jalankan rangkaian SQL ini hanya sekali untuk database
   baru yang kosong. Perintah tersebut tidak mencatat versi ke tabel
   `schema_migrations`; tidak ada migration umum atau file migration yang
   membuat tabel ledger tersebut. Script khusus
   `scripts/applyQueueMigration015.js` dan `scripts/applyWalkInMigration020.js`
   mengharapkan tabel/entri ledger yang sudah tersedia, sehingga bukan pengganti
   langkah initial setup di atas. Untuk database yang sudah berisi data, jangan
   mengulang seluruh SQL atau menjalankan script khusus tanpa memeriksa skema
   dan riwayatnya terlebih dahulu. Script 020 juga menolak target selain
   PostgreSQL lokal `127.0.0.1:5433/cukurin_db`.

6. (Opsional) Masukkan data awal layanan dengan `psql` dari folder `API`:

   ```powershell
   psql -h $DbHost -p $DbPort -U $DbUser -d $DbName `
     -v ON_ERROR_STOP=1 -f .\database\seeds\001_seed_services.sql
   ```

   Untuk katalog referensi gaya rambut, jalankan seed terpisah:

   ```powershell
   psql -h $DbHost -p $DbPort -U $DbUser -d $DbName `
     -v ON_ERROR_STOP=1 -f .\database\seeds\002_seed_hairstyles.sql
   ```

   Seed barber tersedia melalui `npm run seed:barber`. Seed ini memerlukan
   `SEED_BARBER_NAME`, `SEED_BARBER_EMAIL`, `SEED_BARBER_PHONE`, dan
   `SEED_BARBER_PASSWORD` yang diatur secara lokal di `.env`. Seed tersebut
   membuat profil barber, tetapi tidak menambahkan jadwal mingguannya. Agar
   barber memiliki slot yang dapat dipilih, jadwal juga harus dikonfigurasi.
   Jadwal dibuat melalui endpoint admin `POST /api/barbers/:barberId/schedules`
   yang didokumentasikan di Swagger dan memerlukan akun admin. Script
   `API/scripts/bootstrapAdmin.js` dibatasi untuk database test tertentu, bukan
   alur provisioning admin umum.

   Untuk membuat admin pertama pada database utama yang bernama `cukurin_db`,
   dari folder `API` jalankan `npm run admin:provision:first`. Script meminta
   konfirmasi nama database, lalu memeriksa nama database dari koneksi aktual
   sebelum membuat akun. Password dimasukkan secara tersembunyi. Script berhenti
   jika admin sudah ada atau email/nomor telepon sudah digunakan; akun yang ada
   tidak dipromosikan atau diubah. Pastikan juga konfigurasi koneksi mengarah ke
   server PostgreSQL utama yang benar—nama database saja tidak membedakan cluster
   yang berbeda.

   Setelah admin tersedia, gunakan endpoint admin untuk membuat barber dan
   layanan, atur layanan yang didukung setiap barber, lalu tambahkan jadwal
   kerja. Akun atau seed barber tidak otomatis mendapat jadwal, dan jadwal harus
   mencakup tanggal serta durasi layanan yang akan diuji. Seed layanan dan gaya
   rambut hanya mengisi katalog awal; seed tersebut tidak membuat barber,
   admin, atau jadwal.

7. Jalankan API dari folder `API`:

   ```powershell
   npm start
   ```

   API memeriksa koneksi PostgreSQL saat startup. Periksa
   `http://localhost:3000/api/health`; endpoint ini merespons sukses hanya
   ketika API dan database terhubung. Untuk mode watch tersedia `npm run dev`.

## Menjalankan Flutter

Dari PowerShell pada root repository:

```powershell
Set-Location .\Frontend
flutter pub get
flutter devices
```

Jalankan target yang tersedia:

```powershell
flutter run -d chrome
```

Untuk Android Emulator, mulai emulator dari Android Studio atau `flutter
emulators`, lalu gunakan device ID yang ditampilkan `flutter devices`:

```powershell
$DeviceId = 'emulator-5554' # ganti dengan device ID dari flutter devices
flutter run -d $DeviceId
```

Pastikan API sudah berjalan terlebih dahulu.

### URL API untuk target Flutter

Konfigurasi ada di `Frontend/lib/core/config/api_config.dart`.

| Target | URL debug default |
|---|---|
| Chrome / Flutter Web | `http://localhost:3000/api/` |
| Android Emulator | `http://10.0.2.2:3000/api/` |

`10.0.2.2` adalah alamat host komputer dari Android Emulator; `localhost` di
emulator menunjuk ke emulator itu sendiri. Untuk port berbeda atau perangkat
fisik, berikan URL API yang dapat dijangkau perangkat:

```powershell
flutter run -d chrome `
  --dart-define=CUKURIN_API_BASE_URL=http://localhost:3000/api/

$DeviceId = 'emulator-5554' # ganti dengan device ID dari flutter devices
flutter run -d $DeviceId `
  --dart-define=CUKURIN_API_BASE_URL=http://10.0.2.2:3000/api/
```

Gunakan alamat IP LAN komputer untuk perangkat fisik dan pastikan firewall
mengizinkan koneksi. Build non-debug mewajibkan `CUKURIN_API_BASE_URL` dan
memvalidasi agar menggunakan HTTPS.

## Fitur Customer

- Registrasi, login, pemulihan sesi, dan logout.
- Dashboard berisi reservasi aktif, layanan, barber, dan notifikasi.
- Reservasi: pilih satu atau beberapa layanan → pilih barber → pilih tanggal
  dan jam → periksa ringkasan → konfirmasi. Server memvalidasi ulang
  ketersediaan saat request dikirim.
- Status reservasi dan riwayat booking.
- Nomor antrean dan Smart ETA (perkiraan waktu mulai/selesai) ditampilkan
  ketika data antrean tersedia dari API. Booking yang masih menunggu konfirmasi
  dapat belum memiliki nomor antrean atau estimasi.
- Notifikasi dalam aplikasi menampilkan pemberitahuan reservasi dan perubahan
  antrean yang dikirim oleh API.
- Halaman akun menampilkan nama, email, dan nomor telepon.

Gaya rambut tersedia sebagai katalog referensi. Booking dibuat untuk satu
pelanggan; estimasi antrean bersumber dari data API dan bukan penyelesaian
layanan otomatis.

## Fitur Admin

Admin menggunakan aplikasi Flutter yang sama. Setelah login, aplikasi
mengarahkan akun ber-role `admin` ke dashboard Admin; tidak ada aplikasi atau
perintah run terpisah. Untuk membuat admin pertama pada database development,
ikuti langkah provisioning di bagian setup API.

- Dashboard menampilkan ringkasan operasional dari data API dan pengingat
  reservasi pending. Pengingat ini bukan push notification; jumlahnya berasal
  dari reservasi yang masih menunggu konfirmasi.
- Reservasi: lihat daftar dan detail, bedakan sumber Online/Walk-in, lalu
  konfirmasi atau batalkan sesuai status. Admin juga dapat mencatat check-in,
  memulai dan menyelesaikan layanan, serta mengonfirmasi pembayaran tunai.
  Penyelesaian layanan menunggu pembayaran tunai sebelum booking berstatus
  selesai.
- Walk-in: daftarkan pelanggan tanpa akun, pilih layanan dan barber manual
  atau otomatis. Walk-in masuk ke antrean yang sama dengan reservasi online.
- Barber dan layanan: kelola data serta status aktif, atur layanan yang dapat
  dikerjakan setiap barber, dan atur jadwal mingguan serta jam kerja.

Sistem juga menyediakan API untuk voucher, review, loyalty, portfolio,
notifikasi, gaya rambut, dan lifecycle/check-in antrean. Ketersediaan endpoint
tidak berarti setiap kapabilitas tersebut memiliki layar Flutter untuk semua
role.

## Troubleshooting Windows

### API gagal terhubung ke PostgreSQL

- Pastikan PostgreSQL berjalan dan port, host, nama database, user, serta
  password di `API/.env` cocok. Template lokal menggunakan
  `127.0.0.1:5433/cukurin_db`; instalasi PostgreSQL lain dapat memakai port
  berbeda.
- Periksa port dari PowerShell:

  ```powershell
  Test-NetConnection 127.0.0.1 -Port 5433
  ```

- Verifikasi koneksi dan target database dengan `psql`:

  ```powershell
  psql -h 127.0.0.1 -p 5433 -U postgres -d cukurin_db `
    -c "SELECT current_database(), inet_server_port();"
  ```

- Jika `psql` tidak dikenali, tambahkan folder `bin` instalasi PostgreSQL ke
  `PATH`, atau jalankan `psql.exe` menggunakan path lengkap.
- `GET http://localhost:3000/api/health` harus mengembalikan status sukses dan
  `database: "connected"`. Jika API tidak bisa start, pastikan `.env` tersedia
  di `API/` dan `JWT_SECRET` sudah diganti dengan nilai lokal yang kuat.

### Flutter tidak dapat mengakses API

- Pastikan API sedang berjalan dan periksa URL base yang dikonfigurasi.
- Gunakan `localhost` untuk Flutter Web/Chrome; gunakan `10.0.2.2` untuk Android
  Emulator. Pada perangkat fisik, gunakan IP LAN komputer dan izinkan koneksi
  API pada firewall.
- Pastikan URL berakhiran `/api/`. Untuk port/host khusus, berikan
  `CUKURIN_API_BASE_URL` dengan `--dart-define` seperti contoh di atas.
- Build non-debug menolak HTTP; siapkan endpoint HTTPS dan berikan URL tersebut
  secara eksplisit.

### Tidak ada barber atau slot reservasi

- Seed `001_seed_services.sql` hanya mengisi layanan; seed itu tidak membuat
  akun barber.
- Buat barber melalui dashboard Admin atau gunakan seed barber dengan variabel
  yang valid. Atur juga layanan barber dan jadwal mingguan. Tanpa jadwal yang
  mencakup tanggal serta durasi layanan, barber tidak memiliki slot yang dapat
  dipesan.

### Migration gagal atau muncul error objek sudah ada

- Pastikan database target memang database development baru dan belum memuat
  migration. Jangan menjalankan semua file SQL berulang kali.
- Pada database lama, periksa skema dan riwayat sebelum perubahan. Repository
  tidak menyediakan runner/ledger migration generik; error tersebut bukan
  alasan untuk menghapus atau membuat ulang database secara otomatis.

## Dokumentasi API dan pengujian

Setelah API berjalan, Swagger UI tersedia di:

**http://localhost:3000/api-docs**

Swagger mendokumentasikan route API yang terpasang, termasuk skema request,
response, dan autentikasi. Flutter customer saat ini menggunakan antara lain:

| Kegunaan | Endpoint |
|---|---|
| Registrasi, login, profil | `POST /api/auth/register`, `POST /api/auth/login`, `GET /api/auth/me` |
| Layanan dan barber | `GET /api/services`, `GET /api/barbers`, `GET /api/barbers/:barberId/schedules` |
| Reservasi | `GET /api/bookings`, `POST /api/bookings`, `GET /api/bookings/:id` |
| Antrean customer | `GET /api/queues/my` |
| Notifikasi | `GET /api/notifications`, `PATCH /api/notifications/:id/read` |

Jalankan test API dari `API/`:

```powershell
npm test
```

Jalankan analisis dan test Flutter dari `Frontend/`:

```powershell
flutter analyze
flutter test
```

Test integrasi PostgreSQL membutuhkan database test yang disiapkan terpisah;
lihat test dan konfigurasi terkait sebelum menjalankannya. Jangan jalankan test
integrasi terhadap database produksi.
