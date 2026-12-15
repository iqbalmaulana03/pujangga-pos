# Verifikasi Beranda melalui ADB

Pengujian berlangsung pada 15 Desember 2026 WIB di emulator Android 13 (API 33, x86_64) dengan Flutter 3.47.9. Layar bawaan emulator berukuran 1080 × 2340 piksel pada 440 dpi. Pengujian posisi gulir menggunakan tinggi 2050 piksel.

- Revisi aplikasi `9e052fcf88f88e1b9bf807c90af42db3c577b635`.
- SHA-256 APK reguler `8e9d272a6576cdc6994e2f94288224574a03ec6cfd85d2ad2a697e5a62da30ef`.
- SHA-256 APK dengan pemicu gagal muat `f60dcc3ee82b7657342055e0ccc85e2de07bb8aa4f2960a1e92fb2145120bc3f`.
- Paket `com.pujanggapos.pujangga_pos.issue103e2e` dipasang pada emulator baru. `run-as` dan pembacaan SQLite mengonfirmasi direktori privat paket uji serta tabel profil, barang, dan transaksi yang masih kosong sebelum fixture sintetis dimasukkan.

| Kondisi Beranda | Terang | Gelap |
| --- | --- | --- |
| Kosong | [PNG](kosong-terang.png) | [PNG](kosong-gelap.png) |
| Terisi setelah transaksi | [PNG](terisi-terang.png) | [PNG](terisi-gelap.png) |
| Ringkasan memuat | [PNG](memuat-terang.png) | [PNG](memuat-gelap.png) |
| Ringkasan gagal | [PNG](gagal-terang.png) | [PNG](gagal-gelap.png) |
| Pulih setelah menekan Muat Ulang | | [PNG](pulih-gelap.png) |

- `adb shell cmd uimode night yes/no` mengganti tema saat Beranda terbuka. Proses aplikasi bertahan pada kondisi kosong dan terisi. Pada APK reguler, batas bagian stok yang sudah digulir tetap `[44,1592][1036,1808]` saat berganti ke mode gelap.
- `adb shell input` dan UI Automator mengonfirmasi pintasan Buat Transaksi, Tambah Item, Laporan, Pengeluaran, Pengaturan, Lihat Semua, serta baris yang membuka detail transaksi dan stok.
- Pembayaran tunai Rp125.000 berhasil dari Beranda. Ringkasan mencatat satu transaksi dengan omzet Rp125.000, margin dan laba bersih Rp75.000, serta stok tersisa dua bungkus. Pembacaan ulang SQLite menemukan faktur `INV-20261215-163516-000771` berstatus `completed`, satu item dengan modal Rp50.000, dan stok akhir 2. `PRAGMA integrity_check` menghasilkan `ok` dan `PRAGMA foreign_key_check` tidak menemukan pelanggaran.
- APK uji kedua menahan pemuatan ringkasan sampai diberi sinyal ADB, lalu menyuntikkan satu kegagalan. Riwayat dan stok tetap terlihat. Setelah tombol Muat Ulang ditekan melalui ADB, log mencatat pembacaan repository SQLite yang asli pada percobaan kedua dan UI menampilkan nominal semula.

Tangkapan layar diambil dengan `adb exec-out screencap -p`, dipangkas untuk membuang bilah sistem, dan diperkecil. Semua data yang terlihat bersifat sintetis. Instalasi ADB pada ponsel ditolak oleh kebijakan perangkat, sehingga bukti pengujian berasal dari emulator.
