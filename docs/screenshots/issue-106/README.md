# Bukti E2E Pilih Mata Uang

Pengujian pada 13 Desember 2026, pukul 12.32–12.38 WIB, memakai ADB dan emulator Android 13 (API 33, x86_64). Dengan kepadatan 320 dpi, resolusi 720 × 1280 dan 780 × 1688 piksel menghasilkan viewport 360 × 640 dan 390 × 844 dp.

APK debug dibangun dari commit aplikasi `45374be4e93a97e01c3b1b6ad54f823f4194a0d1` dengan SHA-256 `d3b44a8589130afe28257e0e5f5bb355febdd8271b5bb3e5393be1987016e742`. Paket uji `com.pujanggapos.pujangga_pos.issue103e2e` dipasang pada emulator baru. Sebelum aplikasi dibuka, `adb shell run-as` mengonfirmasi direktori privat paket belum berisi basis data. Profil, jasa, dan transaksi dibuat melalui UI dengan data sintetis.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| Dialog dan Batal pada 360 dp | Ketiga nama dan simbol terbaca, IDR ditandai, dan Batal menutup dialog dengan IDR tetap aktif. | [Dialog IDR](01-pilihan-idr-360.png) · [Setelah Batal](02-batal-idr-360.png) |
| Simpan sebelum data usaha tercatat | USD tersimpan dan aplikasi menampilkan pesan sukses. SGD kemudian tersimpan dan ditandai saat dialog dibuka ulang pada 390 dp. Pemilihan SGD yang sudah aktif menutup dialog dan IDR dapat dipilih kembali sebelum membuat jasa. | [USD tersimpan](03-simpan-usd-360.png) · [Dialog SGD](04-pilihan-sgd-390.png) |
| Penolakan setelah transaksi | Setelah transaksi tunai Rp100.000 selesai, upaya memilih USD ditolak. Pesan menjelaskan bahwa data usaha sudah tercatat dan Pengaturan tetap menampilkan IDR. | [Pesan penguncian](05-mata-uang-terkunci-390.png) |
| Denominasi historis | Faktur yang dibuka ulang dari Riwayat dan laporan harian tetap menunjukkan Rp100.000 setelah upaya perubahan. | [Detail historis](06-detail-historis-idr-390.png) · [Laporan](07-laporan-idr-390.png) |

Interaksi dilakukan dengan `adb shell input` dan tangkapan layar diambil dengan `adb exec-out screencap -p`. Setelah aplikasi dihentikan, salinan SQLite dari direktori privat paket menunjukkan pengaturan `IDR` / `Rp`, satu transaksi berstatus `completed` dengan total 100.000, dan `PRAGMA integrity_check` menghasilkan `ok`.
