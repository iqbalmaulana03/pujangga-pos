# Bukti pengujian Android untuk issue #168

Pengujian ADB lulus pada 27 Desember 2026 pukul 19.25 WIB. Build debug berasal dari perubahan aplikasi pada commit `ab53fb9`, setelah branch disinkronkan dengan `main` (`c0633a1`). Pengujian berjalan di perangkat fisik 2201116TG dengan Android 13 (API 33), Flutter 3.47.9, dan viewport 360 × 640 dp.

| Skenario | Hasil yang diperiksa | Bukti terang | Bukti gelap |
| --- | --- | --- | --- |
| Tren dan metode pembayaran | Grafik memuat omzet Rp10.000 pukul 09.00 dan Rp25.000 pukul 12.00. QRIS tampil dengan Rp25.000 dan 71%, Tunai dengan Rp10.000 dan 29%. Persentase sejajar dengan tepi kanan batang progres. | [Tren terang](trend-light.webp) | [Tren gelap](trend-dark.webp) |
| Perbandingan | Setelah tema sistem diganti saat panel terbuka, periode Harian, posisi gulir, dan candlestick pukul 09.00 tetap sama. Legenda Naik/Turun dan keempat nilai candlestick terlihat. | [Perbandingan terang](comparison-light.webp) | [Perbandingan gelap](comparison-dark.webp) |
| Periode tanpa pembayaran | Periode Kustom berisi satu transaksi bernilai nol. Grafik menampilkan satu label nol dan panel menampilkan pesan kosong. | [Kosong terang](no-payments-light.webp) | [Kosong gelap](no-payments-dark.webp) |

Runner menggunakan `adb shell cmd uimode night` untuk mengganti tema tanpa membuka ulang aplikasi. Flutter memeriksa perubahan brightness sebelum tangkapan diambil lewat `adb exec-out screencap -p`. Pengujian memverifikasi lokasi SQLite sementara melalui `PRAGMA database_list`. Runner kemudian menghapus paket uji dan memverifikasi bahwa ukuran layar, density, dan tema telah dipulihkan.

Perintah reproduksi setelah dependensi Flutter tersedia.

```text
python tools/verify_report_theme_adb.py <serial-adb> <path-flutter> trends
```

Keluaran akhir pada pengujian tersebut.

```text
ADB captured trend-light
ADB captured trend-dark
ADB captured comparison-dark
ADB captured comparison-light
ADB captured no-payments-light
ADB captured no-payments-dark
00:28 +1: All tests passed!
ISSUE168_E2E_PASS: 6 ADB frames and device state restored
```
