# Panel admin transportasi Sumatera Utara

Aplikasi Flutter untuk mengelola data backend CodeIgniter 4 dari ponsel Android. Admin masuk dengan akun server, memilih salah satu dari empat tab, lalu menambah data, mengetuk baris untuk mengubahnya, atau memilih **Hapus** dari menu baris.

## Hubungan dengan proyek transportasi

- **transport-aplication** menyimpan data transportasi di PostgreSQL. Rute `/api/moda`, `/api/lokasi`, `/api/penyedia`, dan `/api/jadwal` menyediakan daftar dan operasi tulis. [Rute backend](../transport-aplication/app/Config/Routes.php)
- **transport_aplication_android** membaca lokasi, menghitung estimasi tarif, dan menampilkan rekomendasi perjalanan ke destinasi wisata. Saat aplikasi penumpang meminta tarif atau rute lagi, backend menghitungnya dari data transportasi yang tersimpan. Katalog destinasi berasal dari JejakSumut melalui API baca. [Layanan aplikasi penumpang](../transport_aplication_android/lib/services/api_service.dart)

| Tab admin | Data yang dikelola |
| --- | --- |
| Moda | Jenis transportasi, misalnya bus atau kereta api |
| Lokasi | Nama, tipe simpul, lintang, dan bujur |
| Penyedia | Nama operator, moda, dan koordinat opsional |
| Jadwal | Penyedia, lokasi asal dan tujuan opsional, rentang jam berlaku, serta tarif per kilometer |

Pada formulir **Tambah lokasi** atau **Ubah lokasi**, ketuk peta, geser pin, atau pilih **Pakai GPS saya** untuk mengisi lintang dan bujur. Saat memakai GPS, izinkan akses lokasi selama aplikasi digunakan. Koordinat juga dapat diketik langsung. Tekan **Simpan** untuk mengirim titik yang dipilih.

Untuk database kosong, tambahkan moda sebelum membuat penyedia. Isi dua lokasi dan hubungkan keduanya pada jadwal agar rute dapat ditemukan di kalkulator tarif penumpang. Rentang jam dapat melintasi tengah malam. Backend menolak penghapusan lokasi yang masih dipakai jadwal. Menghapus penyedia turut menghapus jadwal miliknya. [Skema dan relasi](../transport-aplication/docs/erd.dbml)

## Menjalankan di Android

Dari folder `admin_transaction_aplication`, hubungkan perangkat Android atau nyalakan emulator, lalu jalankan:

```powershell
flutter pub get
flutter run
```

Alamat bawaan adalah `https://transport-aplication.wrldapp.xyz`, sama dengan aplikasi penumpang. Masuk dengan nama pengguna dan kata sandi admin yang dikonfigurasi di server. Pada backend, siapkan migrasi PostgreSQL, `database.default.*` untuk baca, `database.admin.*` untuk tulis, serta `API_KEY_PUBLIC`, `ADMIN_USERNAME`, `ADMIN_PASSWORD_HASH`, dan `JWT_SECRET`. [Panduan autentikasi backend](../transport-aplication/API_DOCUMENTATION.md)

Untuk backend lokal, jalankan dari folder `transport-aplication`:

```powershell
php spark serve --host 0.0.0.0 --port 8080
```

Jalankan panel dari folder Flutter di terminal lain. Contoh berikut menghubungkan emulator Android Studio ke laptop:

```powershell
flutter run --dart-define=TRANSPORT_BASE_URL=http://10.0.2.2:8080 --dart-define=TRANSPORT_PUBLIC_KEY=KUNCI_BACA_SERVER
```

Ganti `KUNCI_BACA_SERVER` dengan nilai `API_KEY_PUBLIC`. Untuk HP fisik, ganti `10.0.2.2` dengan alamat LAN laptop yang dapat dijangkau HP. Isi `TRANSPORT_BASE_URL` dengan alamat dasar server tanpa akhiran `/api`. Build debug mendukung HTTP untuk pengujian lokal. Gunakan HTTPS untuk rilis.

Panel mengirim kredensial ke `POST /api/auth/login`, memakai header `X-API-KEY` untuk daftar, dan memakai `Authorization: Bearer` untuk tambah, ubah, atau hapus. JWT disimpan di memori. Keluar, membuka ulang proses aplikasi, atau berakhirnya masa token mengharuskan login kembali.

## Pengujian dan APK

```powershell
flutter analyze
flutter test
flutter build apk --debug
```

APK debug dihasilkan di `build/app/outputs/flutter-apk/app-debug.apk`.

