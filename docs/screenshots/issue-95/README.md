# Verifikasi Riwayat Transaksi melalui ADB

Pengujian pada 11 Desember 2026 memakai emulator Android 13 x86_64 dengan resolusi 720 × 1.600 px pada 320 dpi (360 × 800 dp). APK debug dibangun dengan Flutter 3.47.9 dari commit `eaa07161adb3b3940092aeb9fef4af534ee7d664`. SHA-256 APK `f66dacac2eaca8a42a94589ebff1d50c279785fbb258bbc34f5c0b1705d31c3f`.

Emulator hanya memuat paket QA. Path SQLite dari log startup cocok dengan direktori privat paket, dan pembacaan sebelum pengujian mengonfirmasi database baru tanpa profil atau transaksi. Profil sintetis dibuat lewat UI, kemudian empat faktur uji dimasukkan ketika aplikasi berhenti. Salinan fixture diperiksa dengan `PRAGMA foreign_key_check` dan pencocokan byte setelah ditulis ke emulator.

| Skenario | Hasil |
| --- | --- |
| [Riwayat kosong](01-kosong.png) | Judul, filter, dan kelima tujuan navigasi terlihat. `Mulai Penjualan Baru` membuka Transaksi, dan pintasan di Transaksi membuka Riwayat kembali. |
| [Daftar transaksi](02-daftar.png) | Faktur terbaru berada di atas dan tampil dalam kelompok tanggal lokal. Baris menunjukkan total, ringkasan item, jam, metode pembayaran, dan jumlah baris item. Nomor faktur panjang membungkus dan tetap terbaca. |
| [Filter tanpa hasil](03-filter-tanpa-hasil.png) | Pencarian nama item kedua, `Hari Ini`, dan `QRIS` menghasilkan satu faktur. Setelah filter diganti ke `Transfer`, layar menampilkan pesan tanpa hasil dengan kontrol tetap tersedia. `7 Hari` mengecualikan faktur delapan hari lalu dan `30 Hari` memasukkannya. |
| [Pembatalan](04-dibatalkan.png) | Pencarian potongan nomor faktur membuka detail yang sesuai. Pencarian dan filter bertahan saat kembali. Pembatalan dari detail menghasilkan satu perubahan status dan satu mutasi pengembalian stok. Label `Dibatalkan` tetap terlihat setelah aplikasi dihentikan dan dibuka ulang. |

Interaksi dijalankan melalui `adb shell input`, label dan posisi dibaca melalui UI Automator, dan gambar diambil melalui `adb exec-out screencap -p`. Nomor faktur dan nama item pada tangkapan layar berasal dari fixture sintetis.
