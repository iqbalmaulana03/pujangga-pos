# Verifikasi Tambah Item dengan ADB

- Revisi aplikasi `8556ef6`, berbasis `main` di `a55aa1b`, dengan APK debug x86_64 dan Flutter 3.47.9.
- Android 13 pada emulator khusus dengan SQLite baru dan data sintetis. Resolusi fisik 720 × 1.600 px pada 320 dpi menghasilkan viewport 360 × 800 dp.
- Interaksi dilakukan dengan `adb shell input`. Tampilan diperiksa dengan `uiautomator dump` dan `adb exec-out screencap`. SQLite diperiksa dari salinan sementara melalui `adb exec-out run-as` setelah aplikasi dihentikan.

| Skenario | Hasil |
| --- | --- |
| [Produk](01-produk.png) | Dibuka dari Katalog dan Beranda dengan stok awal 0 dan Status Aktif menyala. Harga modal, barcode, stok, dan grosir bisa diisi. |
| [Layanan](02-layanan.png) | Label Jasa dan harga grosir tersedia. Biaya kosong tersimpan sebagai `NULL`, sedangkan pilihan tanpa biaya menonaktifkan input dan menyimpan `0`. Layanan tidak membuat mutasi stok. |
| [Validasi](03-validasi.png) | Nama, kategori, dan harga jual yang kosong memunculkan pesan di bawah kolom. Saat IME tampil, tombol simpan tetap dapat ditekan dan pesan harga jual tetap dapat dijangkau dengan menggulir. [Bukti IME](06-validasi-keyboard.png) |
| [Kas tidak cukup](04-kas-tidak-cukup.png) | Stok 24 × Rp50.000 ditolak saat kas Rp800.000. Form mempertahankan isian dan menerima koreksi menjadi 12. Pemeriksaan kedua dengan kas Rp200.000 menolak 24 dan menerima koreksi menjadi 2. |
| [Berhasil](05-berhasil.png) | Katalog memperlihatkan item baru di tab yang sesuai dan menampilkan konfirmasi. Hasil pencarian dibersihkan tanpa membuka kembali IME. Simpan dari Beranda kembali ke Beranda. |
| Penyimpanan | Lima item sintetis tersimpan sekali per item dan dua mutasi stok awal tercatat, masing-masing 12 dan 2. Item Produk tetap tampil setelah restart aplikasi. |
| Pemindai | Tombol membuka layar pemindai dan permintaan izin kamera. Kembali dari pemindai mempertahankan isian dan barcode yang dimasukkan manual tersimpan. Pembacaan optik barcode belum diuji. |

Analisis statis dan sembilan tes widget Tambah Item serta Katalog memverifikasi revisi ini. Tes widget dengan penyimpanan yang ditahan juga memverifikasi bahwa submit ganda hanya memicu satu operasi penyimpanan.

Tangkapan layar berasal dari rangkaian pengujian ADB pada tiga build. Hash APK final `62f29748ae4c70708a6c6673a39e16d8820db65304a066fc6c457cf6439c560d`. Perubahan antara build hanya memengaruhi pengembalian fokus pencarian Katalog. Tangkapan layar berhasil berasal dari build final.
