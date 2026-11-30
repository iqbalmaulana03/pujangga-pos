# PR #87 / issue #76 — Android E2E diskon grosir

## Menjalankan ulang

Gunakan Flutter 3.47.9 / Dart 3.13.7 dan ponsel Android ARM64 dengan izin instalasi USB. Dari worktree PR, jalankan `rtk flutter pub get --enforce-lockfile`, lalu:

```powershell
rtk proxy python tools/run_wholesale_e2e.py --device <serial> --flutter <path-flutter.bat> --adb <path-adb.exe>
```

Runner memverifikasi ID APK sebelum instalasi dan menolak mengganti paket uji yang sudah ada. Paket `com.pujanggapos.pujangga_pos.pr87e2e` dihapus pada akhir proses; inventaris paket sebelum/sesudah harus identik. Database berada di direktori cache sementara paket tersebut, disuntikkan melalui `appDatabaseProvider`, dan lokasi koneksi efektif diperiksa menggunakan `PRAGMA database_list` sebelum data sintetis ditulis. Database aplikasi utama tidak dipakai. Opsi `--reuse-built-apk` hanya menerima APK yang hash-nya cocok dengan hasil sebelumnya dan revisi/hash sumber yang sama.

## Cakupan

- IDR, USD, SGD: masing-masing enam checkout melalui kartu katalog, tombol tambah, input kuantitas langsung, jalur scanner, pajak manual nol, dan pajak manual tujuh.
- Harga eceran 100, harga grosir 20 mulai dua unit, diskon awal 80. Pada dua unit: subtotal 40, diskon 40, total baris nol.
- Turun kembali ke satu unit menghasilkan harga eceran 100 dan diskon tetap 40. Pajak otomatis menjadi 6; pajak manual dipertahankan. Naik kembali ke dua unit tidak menghasilkan nilai negatif.
- Checkout melalui UI asli, tampilan struk sukses, pembacaan header/detail SQLite, pengurangan stok dua unit per penjualan, dan penghapusan unit terakhir tanpa penjualan tambahan.
- Tutup/buka ulang koneksi SQLite: enam penjualan, enam detail, enam mutasi stok masing-masing -2, saldo 88, `integrity_check=ok`, dan `foreign_key_check` kosong untuk setiap mata uang.

Scanner menggunakan layar/rute asli dan callback `MobileScanner.onDetect` dengan barcode sintetis. Pengujian ini tidak membuktikan pembacaan optik kamera. Mode pajak manual diatur melalui controller publik karena layar transaksi tidak memiliki editor pajak manual; perubahan keranjang dan checkout tetap melalui UI. Input teks memakai fasilitas integration test, bukan keyboard fisik.

## Hasil

Pada 30 November 2026, pukul 16:07–16:11 WIB, seluruh tiga tes integrasi lulus di Redmi Note 11 Pro / Android 13: **18 checkout** dan tiga pemeriksaan pembukaan ulang SQLite. Paket uji sudah dihapus dan inventaris paket sebelum/sesudah identik. Lihat [hasil terstruktur](pr87-wholesale-result.json) untuk revisi dasar `12bbd9f`, hash sumber tes/controller, hash APK hasil `flutter test`, dan semua penanda pemeriksaan. Sumber produk tidak berubah selama E2E; tambahan tes yang belum di-commit saat eksekusi diidentifikasi oleh hash dalam hasil tersebut.

151 tes controller/widget terkait juga lulus pada sesi ini. `flutter analyze --no-pub` dan `git diff --check` bersih. Tidak ada perubahan kode produk yang diperlukan.

Percobaan sebelumnya mencatat penolakan instalasi USB dan gangguan daemon ADB. Percobaan perangkat pertama gagal di ketukan setelah scanner karena snackbar dan pelepasan kamera native belum selesai; fixture diperbaiki agar menunggu penambahan item dari scanner dan menghapus snackbar sebelum ketukan berikutnya. Seluruh suite kemudian dijalankan ulang hingga lulus, tanpa mengurangi skenario atau pemeriksaan.

APK dan cache kompilasi dibersihkan setelah pengujian: `build/`, `.dart_tool/flutter_build/`, `.dart_tool/hooks_runner/`, serta `android/.gradle/`, total **1.570.116.870 byte**. Keempat direktori diverifikasi sudah tidak ada. Cache SDK/Gradle bersama dan worktree lain tidak dihapus. Hanya sumber tes/runner dan bukti ringkas yang disimpan dalam Git; tidak ada database usaha atau log mentah yang dipublikasikan.
