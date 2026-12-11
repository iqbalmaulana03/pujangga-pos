# Verifikasi Tambah Transaksi melalui ADB

Pengujian pada 11 Desember 2026 menggunakan emulator Android 13 x86_64 dan Flutter 3.47.9. APK debug dibangun dari commit `e7879126b8b0f01ce0ad702aad0e5b0ea23f0f2a` dengan SHA-256 `585428adf8ae6b4b6716e36f5726bd85fb185bbc08f4a4717eab14a6c609dfa8`. Pemindaian dan panel 720 dp diuji ulang dari commit `e48abbd8e5472d4ac6adf58b6c261ecb9ae66d77` dengan SHA-256 APK `156e66171603b1e36790c24e186c155cbef62137128a26f9b16d870ee256df11`. APK memakai paket QA terpisah. Database SQLite awal kosong dan hanya berisi fixture sintetis setelah disiapkan melalui ADB.

| Skenario | Hasil |
| --- | --- |
| [Pilih item pada 360 dp](01-pilih-item.png) | Filter Jasa, pencarian dengan kode katalog, pemilihan barang dan jasa, serta perhitungan bilah keranjang berhasil. |
| [Keranjang tunai](02-keranjang-tunai.png) dan [bukti transaksi](03-bukti-tunai.png) | Subtotal Rp60.000, diskon item Rp3.000, diskon transaksi Rp7.000, pajak Rp5.000, dan total Rp55.000. Tunai Rp50.000 ditolak dengan kembalian Rp0. Tunai Rp100.000 menghasilkan kembalian Rp45.000. Dua ketukan cepat pada tombol bayar menghasilkan satu faktur. |
| [Keranjang QRIS](04-keranjang-qris.png) dan [bukti QRIS](05-bukti-qris.png) | QRIS, Transfer, E-Wallet, dan Kartu menghasilkan faktur tersimpan tanpa isian tunai. Bagikan Struk membuka pemilih Android dengan nomor faktur dan nominal yang sesuai. Selesai kembali ke Beranda, lalu tab Transaksi membuka keranjang baru. |
| [Pemindaian kamera](06-hasil-pemindaian.png) | Kamera Android membaca kode katalog sintetis dan menambahkan tepat satu Kopi QA. |
| [Panel 720 dp](07-panel-720dp.png) | Katalog dua kolom menampilkan harga tanpa terpotong. Keranjang tetap berdampingan, dengan total dan tombol pembayaran terlihat. |

Setelah proses aplikasi dihentikan dan dibuka kembali, Beranda menunjukkan lima transaksi dengan omzet Rp110.000. Riwayat menampilkan faktur tersimpan. Pembacaan SQLite mengonfirmasi lima faktur dan checkout ID unik, enam baris penjualan, dua mutasi stok barang, serta tidak ada pelanggaran integritas atau foreign key.
