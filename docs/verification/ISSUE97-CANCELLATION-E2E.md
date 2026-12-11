# Verifikasi pembatalan transaksi Android — issue #97

Pada 11 Desember 2026, dua putaran E2E lulus menggunakan Flutter 3.47.9 dan emulator Android 13 (API 33, x86_64) melalui ADB. Lebar tampilan 360 dp diverifikasi di aplikasi dengan resolusi 720 × 1600 piksel pada densitas 320 dpi. Pengujian memakai implementasi `2aa3e0f345c98da38f2c1da0d724637c9e65880f` dan suite Android pada direktori `integration_test`.

Setelah sinkronisasi dengan `main` di `a04907b`, suite E2E lulus lagi pada commit `3a62fb139e8522d383a4a84dfa9f554f5aebf7c9`. APK berjalan di emulator Android 13 yang sama. Analisis statis dan 38 tes host terfokus juga lulus pada revisi tersebut.

- APK debug memakai paket `com.pujanggapos.pujangga_pos.issue97e2e`. Tes menyuntikkan database di cache paket uji dan memeriksa path efektif lewat `PRAGMA database_list` sebelum memasukkan data sintetis.
- Dari Riwayat, faktur campuran Rp65.000 dapat dibuka. Dialog memperlihatkan nomor faktur, total, dan dampak pembatalan. **Tutup** mempertahankan status selesai, stok barang 8, stok jasa 0, dan omzet Rp65.000.
- Trigger SQLite menolak pembatalan pertama. Detail menampilkan pesan gagal di dekat aksi, faktur tetap selesai, dan perubahan stok serta laporan batal seluruhnya.
- Setelah trigger dilepas, dua ketukan cepat menghasilkan status `voided`, satu entri pengembalian stok barang (8 → 10), stok jasa tetap 0, dan omzet harian menjadi Rp0. Faktur masih ada di Riwayat dengan label **Dibatalkan**, dan kedua baris item tetap tersedia ketika Detail dibuka kembali dan saat SQLite dibaca melalui koneksi terpisah.

## Tangkapan layar Android

Kelima gambar di bawah berasal dari putaran setelah sinkronisasi dengan `main`, diambil dari emulator melalui Flutter Integration Test. Pada 360 × 800 dp, Detail dapat digulir untuk melihat bagian akhir faktur dan aksi struk. Aksi pembatalan, transaksi baru, dan selesai berada di panel tetap.

[Detail selesai](../screenshots/issue-97/01-detail.png) · [Konfirmasi](../screenshots/issue-97/02-konfirmasi.png) · [Gagal](../screenshots/issue-97/03-gagal.png) · [Berhasil](../screenshots/issue-97/04-berhasil.png) · [Riwayat](../screenshots/issue-97/05-riwayat.png)

## Menjalankan ulang

Pilih emulator Android khusus uji dengan ADB. Tetapkan ukuran 720 × 1600 piksel dan densitas 320 dpi sebelum menjalankan test. Gunakan `PUJANGGA_CANCELLATION_E2E=1` saat membuat APK debug untuk `integration_test/transaction_cancellation_test.dart`. Periksa ID paket dengan `aapt dump badging` dan pastikan paket tersebut belum terpasang sebelum menginstal. Jalankan target dengan `flutter test -d <serial> --no-pub --no-uninstall integration_test/transaction_cancellation_test.dart` dan variabel lingkungan yang sama. Ambil PNG melalui `adb exec-out run-as com.pujanggapos.pujangga_pos.issue97e2e cat cache/issue97-screenshots/<frame>.png` sebelum paket uji dihapus.

## Pembersihan

Paket uji, penerusan port ADB, dan emulator sementara dihapus. Direktori build, cache worktree, data emulator, dan berkas Gradle yang dihasilkan di worktree dihapus sebanyak 4.850.324.866 byte berdasarkan ukuran berkas. Bukti yang disimpan adalah lima PNG dengan data sintetis.
