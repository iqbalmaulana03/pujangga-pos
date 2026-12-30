# Bukti E2E ADB untuk Atur Pajak Default (#181)

Pengujian dilakukan pada 30 Desember 2026 dengan perangkat fisik Android 13 (API 33, ARM64, 1080 × 2400 piksel). APK debug dibangun dengan Flutter 3.47.9 dari commit `196cf7290d70aa91cec15bf337c49493397bec59`. SHA-256 APK adalah `7f98e4f33ae79cfcddd66ad669824299b24b394828fb1a4764a04dbc6f977332`.

Manifest APK mengonfirmasi paket uji `com.pujanggapos.pujangga_pos.issue103e2e`, terpisah dari paket produksi yang sudah terpasang. Sebelum peluncuran, direktori privat paket hanya berisi `cache` dan `code_cache`. Profil usaha, jasa, dan pembayaran tunai yang dipakai dalam pengujian dibuat melalui UI dengan data sintetis.

| Skenario | Hasil | Bukti |
| --- | --- | --- |
| Buka dialog pada tema terang | Nilai awal 0, sufiks %, teks bantuan, dan kedua tombol terlihat. | [Dialog terang](01-terang.webp) |
| Masukkan 101 lalu beralih dari terang ke gelap saat dialog terbuka | UI Automator melaporkan kolom tetap fokus, nilai tetap 101, pesan validasi masih tampil, dan Simpan tetap nonaktif. | [Validasi gelap](02-gelap-validasi.webp) |
| Koreksi menjadi 11,25 lalu kembali ke tema terang saat dialog terbuka | Draf, fokus, dan status Simpan aktif bertahan di kedua tema. | [Draf gelap](03-gelap-draf.webp) · [Draf terang](04-terang-draf.webp) |
| Simpan 11,25, buka ulang, lalu batalkan perubahan ke 25 | Pengaturan tetap menampilkan 11.25%. Setelah aplikasi dihentikan dan diluncurkan ulang, dialog pada tema gelap memuat nilai 11.25. | [Nilai setelah peluncuran ulang](05-gelap-persisten.webp) |
| Selesaikan checkout tunai untuk jasa Rp100.000 | Checkout menampilkan Pajak (11,25%) senilai Rp11.250 dan total Rp111.250. Detail transaksi setelah pembayaran berhasil menampilkan nominal yang sama. | [Checkout](06-checkout.webp) · [Transaksi berhasil](07-transaksi-berhasil.webp) |

Interaksi dilakukan dengan `adb shell input`, perubahan tema dengan `adb shell cmd uimode night`, dan pemeriksaan status UI dengan `uiautomator dump`. Tangkapan layar berasal dari `adb exec-out screencap -p` dan dipotong untuk membuang bilah sistem.

Setelah pengujian, paket dan data sintetis dihapus, berkas sementara UI Automator dihapus, dan tema perangkat diverifikasi kembali pada pengaturan awal. APK, keluaran build, cache worktree, dan berkas bantu sementara juga dihapus.
