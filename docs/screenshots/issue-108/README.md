# Bukti Android untuk Pulihkan Data #108

Pengujian dilakukan pada 13 Desember 2026 menggunakan emulator baru Android 13 (API 33, x86_64), 720 × 1280 px pada 320 dpi (360 × 640 dp). APK debug dibangun dengan Flutter 3.47.9 dari commit `bcdd1eb2eea5b4697d36aff81426417cd8f718b0` dengan SHA-256 `86d3930517fffc42b1d787de38875a88bf06296d73ad0180dfc2bf5fc46b71e3`. Paket uji `com.pujanggapos.pujangga_pos.pr65e2e` dipasang pada emulator yang belum memiliki paket Pujangga POS. Seluruh profil dan berkas uji bersifat sintetis.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| Pemilih dokumen Android | Cadangan terenkripsi menampilkan nama berkas. Kolom tersembunyi secara default, dapat ditampilkan, lalu disembunyikan kembali. | [Panel kata sandi](01-kata-sandi.png) |
| Kata sandi salah pada 360 dp | Pesan muncul di bawah kolom. Judul, Batal, dan Buka Cadangan terlihat ketika keyboard aktif. Kata sandi benar membuka konfirmasi dari berkas yang sama. | [Kesalahan dan keyboard](02-kata-sandi-salah-keyboard-360.png) · [Konfirmasi](03-konfirmasi.png) |
| Pembatalan | Pembatalan dari panel kata sandi, konfirmasi penimpaan, dan dialog perlindungan cadangan mempertahankan profil awal di SQLite. | [Perlindungan cadangan pemulihan](04-perlindungan-cadangan-pemulihan.png) |
| Pemulihan terenkripsi | Setelah konfirmasi, aplikasi meminta kata sandi terpisah untuk cadangan pemulihan dan menampilkan profil hasil pemulihan di Beranda. Setelah proses dihentikan, SQLite lulus `PRAGMA integrity_check`. Dekripsi AES-GCM terpisah membuktikan cadangan pemulihan berisi profil sebelum penimpaan. | [Beranda setelah pemulihan](05-setelah-pemulihan.png) |
| Cadangan Pemulihan | Setelah aplikasi dimulai ulang, cadangan dari pemulihan pertama muncul di daftar, dapat dibuka dengan kata sandinya, dan menampilkan konfirmasi. Pembatalan mempertahankan profil hasil pemulihan. | — |
| Cadangan JSON lama | Berkas langsung membuka konfirmasi tanpa meminta kata sandi file. Pemulihan menampilkan profil JSON lama di Beranda dan SQLite lulus `PRAGMA integrity_check`. | [Konfirmasi JSON lama](06-konfirmasi-json-lama.png) |

Interaksi memakai `adb shell input` dan UI Automator. PNG diambil melalui `adb exec-out screencap -p`. Pemeriksaan SQLite membaca salinan dari direktori privat paket uji melalui `adb exec-out run-as`. Sembilan pengujian widget Pengaturan lulus pada revisi APK.
