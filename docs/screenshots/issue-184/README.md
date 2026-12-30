# Bukti E2E ADB untuk Reset Data Aplikasi (#184)

Pengujian dilakukan pada 30 Desember 2026 di perangkat fisik Android 13 (API 33, ARM64, 1080 × 2400 piksel). APK debug dibangun dengan Flutter 3.47.9 dari commit `f45f398fc6daf1748cf512e4a66e4f541b34e9d7`. SHA-256 APK `8870864a9bd8e728fb6c02d05035da7daa8b1976fdf96f47f0031ca8d06d`.

APK berlabel **Pujangga POS Debug** dan memakai ID paket sementara `com.pujanggapos.pujangga_pos.issue184e2e`. Sebelum dibuka, direktori privat paket uji hanya berisi `cache` dan `code_cache`. Kedua profil usaha dibuat lewat UI dengan data sintetis.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| Ubah tema terang → gelap → terang saat dialog reset terbuka | Kedua peringatan serta tindakan Cadangkan dan Ekspor Dulu, Batal, dan Reset Semua Data tetap terlihat. Proses aplikasi tetap sama. Batal mempertahankan profil uji. | [Terang](01-reset-terang.webp) · [Gelap](02-reset-gelap.webp) |
| Buka jalur Cadangkan dan Ekspor Dulu, lalu tutup menu Bagikan | Panel proteksi mengikuti tema. Setelah menu Bagikan ditutup, konfirmasi masih meminta pengguna memastikan file tersimpan. Batal kembali ke Pengaturan dan tidak ada file di Downloads. | [Panel proteksi](03-cadangkan-gelap.webp) |
| Ubah tema gelap → terang saat konfirmasi ekspor terbuka | Konfirmasi, peringatan penyimpanan eksternal, dan kedua tindakan tetap terlihat dalam proses aplikasi yang sama. | [Gelap](04-konfirmasi-ekspor-gelap.webp) · [Terang](05-konfirmasi-ekspor-terang.webp) |
| Simpan file di Downloads, lalu pilih Sudah, Reset Semua Data | Tujuan berbagi lokal menerima file melalui Android Sharesheet. File 1.581 byte cocok dengan salah satu dari dua cadangan privat dan berisi profil sintetis. Reset menghapus kedua cadangan privat beserta direktori pemulihan yang berisi berkas penanda uji. SHA-256 file di Downloads tetap sama. Setup muncul setelah reset dan setelah aplikasi dibuka ulang. | [Setup dan pesan sukses](06-setup-setelah-reset.webp) |
| Buat profil kedua, lalu pilih Reset Semua Data langsung pada tema gelap | Setup dan pesan sukses kembali muncul. SHA-256 file ekspor di Downloads tetap sama. | UI Automator dan pembacaan SHA-256 melalui ADB |

Input menggunakan `adb shell input`, tema menggunakan `adb shell cmd uimode night`, dan label serta hasil navigasi diperiksa dengan UI Automator. Tangkapan layar dari `adb exec-out screencap -p` dipotong dan diperkecil untuk bukti PR. Tujuan berbagi sementara menyimpan file ke Downloads melalui Android MediaStore. File ekspor diverifikasi langsung di perangkat.

Setelah pengujian, kedua paket uji, file ekspor uji, dan XML UI Automator dihapus dari perangkat. ADB mengonfirmasi paket reguler masih terpasang dan tema kembali ke gelap. Keluaran build, APK, cache worktree, dan alat sementara yang dibuat untuk pengujian dihapus dari laptop, dengan total sekitar 1,35 GiB berkas. Enam tangkapan layar WebP dipertahankan sebagai bukti.
