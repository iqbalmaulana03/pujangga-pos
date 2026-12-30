# Bukti E2E ADB untuk Cadangkan Data (#182)

Pengujian dilakukan pada 30 Desember 2026 memakai perangkat fisik Android 13 (API 33, ARM64, 1080 × 2400 piksel). APK debug dibangun dengan Flutter 3.47.9 dari commit `75ee321342754dfd3ce6dd8d1626072a75812bd2`. SHA-256 APK `ca21291b5bbe9f4d807bf25e3a2c1bb8144c29613094f7c78e603fcd2da0d87f`.

Manifest APK mengonfirmasi paket uji `com.pujanggapos.pujangga_pos.issue103e2e`, terpisah dari paket produksi. Sebelum peluncuran, direktori privat paket hanya berisi `cache` dan `code_cache`. Satu profil usaha sintetis dibuat melalui UI.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| Buka Cadangkan Data pada tema terang dan gelap | Enkripsi terpilih secara default. Kedua kolom sandi, ikon tampil/sembunyi, pesan bantuan, serta tombol Batal dan Buat Cadangan terlihat. | [Terang](01-terang-dengan-sandi.webp) · [Gelap](03-gelap-dengan-sandi.webp) |
| Kirim sandi yang berbeda lalu ubah tema saat panel terbuka | Pesan “Kata sandi tidak sama.” dan fokus pada kolom konfirmasi bertahan saat tema berubah dari terang ke gelap dan kembali ke terang. Kedua tombol tetap dapat dijangkau saat keyboard terbuka. | [Validasi gelap](02-gelap-validasi.webp) |
| Batalkan setelah validasi gagal | Panel tertutup dan daftar berkas privat menunjukkan belum ada ekspor, baik setelah validasi gagal maupun setelah Batal. | Pemeriksaan UI Automator dan `adb shell run-as` |
| Ekspor dengan kata sandi | Android membuka menu Bagikan. Berkas JSON berisi `ciphertext` yang dapat dibaca sebagai Base64 dan tidak memuat tabel atau nama usaha dalam teks biasa. | [Menu Bagikan](04-bagikan-terenkripsi.webp) |
| Pilih Tanpa kata sandi, ubah tema saat terbuka, lalu ekspor | Pilihan dan peringatan bertahan saat beralih dari gelap ke terang, tanpa kolom sandi. Android membuka menu Bagikan dan berkas JSON memuat satu profil usaha sintetis yang cocok dengan data uji. | [Gelap](05-gelap-tanpa-sandi.webp) · [Terang](06-terang-tanpa-sandi.webp) · [Menu Bagikan](07-bagikan-tanpa-sandi.webp) |

Input dilakukan dengan `adb shell input`, tema diubah dengan `adb shell cmd uimode night`, dan status UI diperiksa dengan `uiautomator dump`. Berkas ekspor diperiksa langsung dari direktori privat paket uji tanpa disalin ke laptop. Tangkapan layar diambil dengan `adb exec-out screencap -p`, lalu dipotong dan dikompresi.

Paket uji dan data sintetis dihapus, XML sementara UI Automator dihapus, dan tema Android dikembalikan ke mode gelap sesuai pengaturan awal. APK, keluaran build, dan cache worktree juga dihapus. Bukti WebP disimpan di repositori.
