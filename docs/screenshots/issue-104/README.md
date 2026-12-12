# Bukti E2E Edit Profil Usaha

Pengujian ulang pada 13 Desember 2026, pukul 01.03–01.06 WIB, memakai emulator AOSP Android 13 (API 33, x86_64) melalui ADB. APK debug dibangun dari commit `ba68dd5682e3162ccc99008ae11b95dedd480657`, setelah desain Pengaturan #103 digabung, dengan SHA-256 `c1450314b124b7e4b5102eb9d3149cbe6e5f06173a610ca394efad47f5d837f9`. Kepadatan 320 dpi menghasilkan ukuran layar 360 × 640 dp (720 × 1280 px) dan 390 × 844 dp (780 × 1688 px).

Emulator baru memakai paket uji `com.pujanggapos.pujangga_pos.issue101e2e`. Log aplikasi dan `adb shell run-as` mengonfirmasi lokasi SQLite di direktori privat paket uji. Pembacaan awal menunjukkan tabel profil dan riwayat modal kosong. Profil, modal, dan logo memakai data sintetis.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| 360 × 640 dp | Nama kosong ditolak saat Simpan ditekan dengan keyboard terbuka. Alamat dapat digulir hingga terlihat, lalu Batal kembali ke Pengaturan. Pembacaan SQLite sesudah Batal menunjukkan profil dan modal awal yang sama. | [Validasi nama](02-validasi-keyboard-360.png) · [Alamat dan bilah aksi](03-alamat-keyboard-360.png) |
| 390 × 844 dp | Jenis usaha kosong ditolak. Setelah jenis diisi, alamat bisa diedit dan Simpan dapat dijalankan dengan keyboard terbuka. Pemilik dan nomor kontak dibiarkan kosong. | [Validasi jenis](04-validasi-keyboard-390.png) · [Edit alamat](05-alamat-keyboard-390.png) |
| Logo lokal dan persistensi | PNG dipilih lewat pemilih file Android. Membatalkan pemilihan berikutnya mempertahankan pratinjau. Simpan memperbarui kartu. Formulir yang dibuka ulang memuat logo dan nilai yang tersimpan. Menghapus logo dari draf lalu memakai tombol kembali Android mempertahankan logo yang tersimpan. | [Formulir dibuka ulang](07-profil-dibuka-ulang-390.png) · [Kartu setelah aplikasi dimulai ulang](06-profil-tersimpan-390.png) |

Pembacaan ulang SQLite setelah proses dihentikan menghasilkan `PRAGMA integrity_check = ok`. Nama, jenis, alamat, dan referensi logo sesuai hasil Simpan. Nama pemilik dan nomor kontak bernilai `NULL`. Modal awal tetap 125000 dan riwayat modal tetap satu entri sebesar 125000. File logo dapat dibaca di penyimpanan privat aplikasi.

Interaksi dilakukan melalui `adb shell input`, label dan posisi diperiksa dengan UI Automator, dan PNG diambil melalui `adb exec-out screencap -p`.
