# Verifikasi status item Katalog melalui ADB

Pengujian dilakukan pada emulator Android 13 x86_64, 720 × 1.600 px pada 320 dpi (360 × 800 dp). APK debug dari revisi `74e558ce2475ef4556dffeeb63fef0c53f75fecd` dibangun dengan Flutter 3.47.9. SHA-256 APK `66bc510b2259df689c3a321875e97e92f3a197a2274ab16fd8e37cdc6790aff1`.

Emulator baru hanya memuat paket debug Pujangga POS. Fixture sintetis dimasukkan setelah direktori privat paket dan path koneksi SQLite diverifikasi. Interaksi memakai `adb shell input`, pembacaan layar memakai UI Automator, dan tangkapan layar memakai `adb exec-out screencap -p`.

| Skenario | Hasil |
| --- | --- |
| [Menu aktif](01-menu-item-aktif.png) dan [konfirmasi](02-konfirmasi.png) | Dialog menyebut nama produk dan dampak pada transaksi baru. Tombol Batal dan ketukan di luar dialog mempertahankan pencarian dan status. |
| [Penonaktifan](03-item-dinonaktifkan.png) | Produk mendapat label Nonaktif pada Semua Status dan keluar dari hasil pada filter Aktif. Layanan juga keluar dari hasil pada filter Aktif setelah dinonaktifkan. Checkout mengecualikan masing-masing item ketika nonaktif. |
| [Menu nonaktif](04-menu-item-nonaktif.png) dan [aktif kembali](05-item-diaktifkan-kembali.png) | Produk dan layanan tersedia lagi di checkout. Tab, pencarian, dan filter Nonaktif dipertahankan, termasuk tampilan tanpa hasil saat item terakhir keluar. |
| [Gagal menonaktifkan](06-gagal-menonaktifkan.png) dan [gagal mengaktifkan kembali](07-gagal-mengaktifkan-kembali.png) | Trigger SQLite pada fixture menolak kedua operasi. Pesan sesuai aksi tampil dan konteks daftar serta status item bertahan. Setelah trigger dilepas, pengaktifan kembali layanan berhasil. |
| Persistensi | Pembacaan ulang SQLite setelah proses aplikasi dihentikan mengonfirmasi enam perubahan status. Ketukan konfirmasi ganda menghasilkan satu penulisan. Dua operasi yang ditolak tidak mengubah isi database. Satu transaksi, dua baris penjualan, satu mutasi stok, serta data kedua item tetap sama kecuali timestamp perubahan status. |

Enam belas tes terfokus dan analisis statis juga lulus, termasuk regresi pesan sukses Tambah Item. Widget test menahan penulisan secara eksplisit untuk memverifikasi penguncian operasi per item.
