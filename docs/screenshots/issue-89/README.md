# Verifikasi Android Beranda · Issue #89

Pada 11 Desember 2026, Beranda diuji melalui ADB dan UI Automator pada emulator Android 13 yang dibuat khusus untuk pengujian. APK debug memakai paket terpisah dan database SQLite sintetis di cache privat paket itu. Lokasi koneksi efektif diperiksa dengan `PRAGMA database_list` sebelum fixture ditulis.

| Kondisi | Bukti |
| --- | --- |
| Layar awal, 360 × 800 dp | [Beranda 360 dp](beranda-360x800.png) |
| Layar awal, 390 × 800 dp | [Beranda 390 dp](beranda-390x800.png) |
| Riwayat transaksi kosong | [Beranda kosong](beranda-kosong.png) |
| Harga modal belum lengkap | [Margin dan laba belum lengkap](beranda-modal-belum-lengkap.png) |
| Kegagalan ringkasan yang disuntikkan sekali | [Muat Ulang](beranda-gagal-muat.png) |
| Daftar transaksi terbaru dan sisa stok | [Stok menipis](beranda-stok-menipis.png) |

- CTA **Buat Transaksi** dan kelima tab terlihat tanpa menggulir pada kedua viewport. Pintasan **Buat Transaksi** dan **Laporan** mengaktifkan tab tujuannya. **Tambah Item**, **Pengeluaran**, **Pengaturan**, riwayat, detail transaksi, dan detail stok membuka layar yang sesuai.
- **Muat Ulang** memulihkan ringkasan setelah kegagalan uji. Checkout tunai Rp125.000 berhasil dari CTA Beranda. Setelah ditarik untuk menyegarkan, Beranda menampilkan 43 transaksi, omzet Rp4.375.000, dan laba Rp885.000. Transaksi baru dapat dibuka kembali dari daftar.
- Pembacaan SQLite setelah aplikasi dihentikan menemukan transaksi baru dan mutasi stok −1, dari 2 menjadi 1. Pemeriksaan integritas lulus dan pemeriksaan foreign key tidak menemukan pelanggaran.
