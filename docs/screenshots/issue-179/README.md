# Bukti E2E ADB — Modal Awal Usaha (#179)

Pengujian menggunakan perangkat fisik Android 13 (API 33, ARM64, 1080 × 2400 piksel) melalui USB. APK debug berasal dari commit aplikasi `44d9f2fe1be5f96cbde26538a72f1d04ed8ed792` dengan SHA-256 `eafee12652ed033bb82d88186e34c41c39bc5865a0bc514e8fd3d94e51fb9a1e`. Paket uji `com.pujanggapos.pujangga_pos.issue103e2e` dipasang baru. Sebelum peluncuran, direktori privat paket hanya berisi `cache` dan `code_cache`. Profil Kedai Kopi dengan mata uang IDR dibuat melalui UI memakai data sintetis.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| Buka dialog dalam mode terang | Label, simbol Rp, placeholder 0, dan kedua tombol terbaca. | [Dialog terang](01-terang-kosong.png) |
| Simpan input kosong lalu ganti tema ke gelap | Dialog tetap terbuka dan galat **Modal awal wajib diisi.** tetap terbaca. | [Galat di mode gelap](02-gelap-galat.png) |
| Ketik 5000000 lalu ganti tema ke terang | Input tetap berisi `5000000` dan UI Automator melaporkan field tetap fokus. | [Sebelum](03-gelap-input.png) · [Sesudah](04-terang-fokus.png) |
| Simpan nominal lalu buka kembali dalam mode gelap | Pengaturan menampilkan Rp5.000.000 dan pesan sukses. Dialog menampilkan nilai awal `5.000.000` dengan simbol Rp. | [Buka ulang](05-gelap-buka-ulang.png) |
| Simpan nol dan mulai ulang aplikasi | Pengaturan menampilkan Rp0 dan pesan sukses. Setelah aplikasi dihentikan dan dibuka kembali, dialog menampilkan nilai tersimpan `0`. | [Nilai setelah mulai ulang](06-gelap-nol-persisten.png) |

Interaksi menggunakan `adb shell input`, perubahan tema menggunakan `adb shell cmd uimode night`, dan keadaan UI diperiksa dengan `uiautomator dump`. Gambar berasal dari `adb exec-out screencap -p` dan dipotong untuk menampilkan area aplikasi.
