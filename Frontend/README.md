# CukurIn Flutter — Customer dan Admin

Aplikasi Flutter CukurIn untuk Customer dan Admin. Keduanya menggunakan
aplikasi yang sama; setelah login, role akun menentukan dashboard yang
ditampilkan. Kode layar berada di `lib/screens/`, integrasi REST API di
`lib/services/`, dan tema Urban Blue di `lib/core/theme/`.

Panduan lengkap menyiapkan PostgreSQL, API, migration, seed, dan akun admin
tersedia di [README utama](../README.md). README ini merangkum cara menjalankan
Flutter secara lokal.

## Prasyarat

- Flutter SDK dengan Dart `^3.13.2` atau yang kompatibel.
- Chrome untuk menjalankan Flutter Web, atau Android SDK dan Android Emulator
  untuk menjalankan Android.
- API CukurIn sudah berjalan. Instruksi menyiapkan PostgreSQL dan API ada di
  [README utama](../README.md).

## Instalasi dan menjalankan

Jalankan dari folder `Frontend`:

```powershell
flutter pub get
flutter devices
```

Chrome:

```powershell
flutter run -d chrome
```

Untuk Android, gunakan ID perangkat yang ditampilkan oleh `flutter devices`:

```powershell
$DeviceId = 'emulator-5554' # ganti dengan device ID dari flutter devices
flutter run -d $DeviceId
```

Pastikan PostgreSQL dan API sudah berjalan sebelum mengakses fitur yang
membutuhkan data server. Untuk membuka dashboard Admin, jalankan aplikasi
dengan cara yang sama lalu login menggunakan akun ber-role `admin`.

## Konfigurasi URL API

`lib/core/config/api_config.dart` menentukan URL debug default:

- Chrome / Flutter Web: `http://localhost:3000/api/`
- Android Emulator: `http://10.0.2.2:3000/api/`

`10.0.2.2` mengarah ke komputer host dari emulator Android. Jangan gunakan
`localhost` untuk mengakses API host dari emulator. Untuk alamat atau port lain,
set `CUKURIN_API_BASE_URL` saat menjalankan Flutter:

```powershell
flutter run -d chrome `
  --dart-define=CUKURIN_API_BASE_URL=http://localhost:3000/api/

$DeviceId = 'emulator-5554' # ganti dengan device ID dari flutter devices
flutter run -d $DeviceId `
  --dart-define=CUKURIN_API_BASE_URL=http://10.0.2.2:3000/api/
```

Gunakan alamat IP LAN komputer untuk perangkat fisik. Build non-debug wajib
menerima URL API eksplisit dan hanya menerima HTTPS. Jangan masukkan token,
password, atau credential API ke dalam `--dart-define`.

## Fitur aplikasi

Dashboard Customer mencakup reservasi, pemilihan layanan/barber/tanggal/jam,
riwayat, status/antrean, estimasi, notifikasi, dan halaman akun. Admin memiliki
dashboard operasional, pengelolaan reservasi dan Walk-in, pembayaran tunai,
serta katalog barber/layanan dan jadwal. Detail alur dan batasan fitur tercatat
di README utama.

## Pemeriksaan

Jalankan dari folder `Frontend`:

```powershell
flutter analyze
flutter test
```
