# Bukti E2E ADB — Pilih Mata Uang (#180)

Pengujian dijalankan melalui USB pada ponsel Android 13 (API 33, ARM64, 1080 × 2400 piksel). APK debug dibangun dari commit `f82ea71f08ea2a54bc61365d6e206755dce1568a` dengan SHA-256 `824a2ea5fdec2b467c946688f0eb17802bf5b3a819e2a993948a0b3497f5204c`. Paket uji `com.pujanggapos.pujangga_pos.pr83e2e` dipasang baru. Direktori privat paket hanya berisi `cache` dan `code_cache` sebelum aplikasi diluncurkan. Profil, item, dan transaksi dibuat melalui UI dengan data sintetis.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| Buka pemilih, lalu ubah tema terang → gelap → terang | Dialog tetap terbuka di proses yang sama. Ketiga label dan simbol, indikator IDR, serta aksi **Batal** terbaca. Tangkapan saat kembali ke tema terang identik dengan tangkapan awal. | [Terang](01-terang-idr.png) · [Gelap](02-gelap-idr.png) |
| Batalkan dialog, lalu simpan SGD | **Batal** mempertahankan IDR. Pemilihan SGD menampilkan pesan sukses. Setelah peluncuran ulang, SGD masih ditandai. | [SGD setelah peluncuran ulang](04-gelap-sgd-tersimpan.png) |
| Selesaikan transaksi uji | Pembayaran QRIS sebesar S$25.00 berhasil dan struk menampilkan denominasi SGD. | [Detail transaksi](05-transaksi-sgd.png) |
| Coba ubah SGD ke USD dalam mode gelap, lalu ke IDR dalam mode terang | Kedua percobaan menampilkan **Mata uang tidak dapat diubah setelah data usaha tercatat.** SGD tetap terpilih dan pesan sukses tidak muncul. Pembacaan SQLite dari paket uji mengonfirmasi `SGD`, simbol `S$`, dan transaksi QRIS berstatus `completed` dengan total `25.0`. | [Penolakan gelap](06-gelap-terkunci.png) · [Penolakan terang](07-terang-terkunci.png) |

Interaksi memakai `adb shell input`, perubahan tema memakai `adb shell cmd uimode night`, dan keadaan UI diperiksa dengan `uiautomator dump`. Tangkapan `adb exec-out screencap -p` dipotong untuk menghilangkan bilah sistem dan diperkecil untuk dokumentasi.
