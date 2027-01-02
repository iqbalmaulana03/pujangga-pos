# Stitch Final Screens

## Pujangga-POS

Dokumen ini menetapkan screen Stitch yang dipakai sebagai kandidat final wireframe MVP Android.

Karena project Stitch saat ini menyimpan screen lama dan screen hasil refinement secara berdampingan, daftar ini dipakai sebagai acuan canonical set untuk implementasi Flutter dan review berikutnya.

Status saat ini:

- `LOCKED FOR IMPLEMENTATION`
- Canonical set di bawah ini yang harus dipakai untuk implementasi Flutter sampai ada keputusan refinement baru yang eksplisit.

Project ID Stitch:

- `3855424189443229582`

Design system utama:

- `Warm Operational Minimalism`
- Asset ID: `3e715e741f7440ba841712065bb137f9`

## 1. Canonical Screen Set

### Komponen Bersama

- [Komponen Bersama — Mode Gelap](https://stitch.withgoogle.com/projects/3773500981900157381?screen=1ae8072162df4f68b59fa7164124d3f6) menjadi acuan warna input, tombol, lencana status, indikator pemuatan, dan snackbar saat Android memakai mode gelap.

### Alur Setup

- `Siapkan Bisnis — Redesign`
  - Screen ID: `45e1bcdc20f64115ba5677d33a6998f6`
  - Fungsi: formulir satu layar untuk menyiapkan profil usaha dan mata uang saat pertama kali membuka aplikasi
  - Terkait issue: `#2`, `#113`
- [Siapkan Bisnis — Mode Gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=65a8a5f95a6141f0ae191e6ec1729040)
  - Fungsi: tampilan gelap formulir satu layar mengikuti tema sistem Android
  - Terkait issue: `#137`, `#138`

### Alur Beranda dan Ringkasan

- `Beranda — Hangat dan Praktis`
  - Screen ID: `a89432a09cf94f4c89b1c540e75abd6b`
  - Fungsi: ringkasan omzet dan laba hari ini, akses transaksi, transaksi terakhir, dan stok menipis
  - Terkait issue: `#6`, `#89`

### Alur Katalog

- `Lihat Katalog`
  - Proyek Stitch: [Pujangga-POS — Eksplorasi Katalog](https://stitch.withgoogle.com/projects/10109413705312535645)
  - Fungsi: daftar produk, layanan, dan kategori dengan pencarian serta filter di layar Android 360 × 800 dp
  - Terkait issue: [#90](https://github.com/iqbalmaulana03/pujangga-pos/issues/90), lanjutan `#3`

| Frame final Lihat Katalog | ID Stitch |
| --- | --- |
| Produk | `3c08edca26184ca2997677dbfdd76a0f` |
| Layanan | `6eab82fb29384e5dbb58940e9f07ed11` |
| Kategori | `e24bd4223f2c47beae2c944c1dfbb964` |
| Filter Status | `227987e42b25447f967aee92bf127729` |
| Katalog Kosong | `234c86e9e3364d039ddbfc546ee4ef7f` |
| Pencarian Tanpa Hasil | `d423fdc6da07402c9c01298d9e1dc1cc` |
| Produk (Mode Gelap) | `5b5b1fce3ff14279a81c2d368ccbce24` |
| Layanan (Mode Gelap) | `f2f8c3b2143d43dd9559aeb92d14db0b` |
| Kategori (Mode Gelap) | `2905d65a22414b64924c42211dcc9945` |
| Filter Status (Mode Gelap) | `6e3811081f9e4cc4b69e8d04ddde6be1` |
| Katalog Kosong (Mode Gelap) | `e8ac953a848d4ad882f5c6f65c8f108f` |
| Pencarian Tanpa Hasil (Mode Gelap) | `e21ce3a00dc344bb8a4885c442427142` |

| Perubahan status item (Mode Gelap, #147) | ID Stitch |
| --- | --- |
| Menu Item Aktif | `31e4da56edf549e4993f2213e217a655` |
| Menu Item Nonaktif | `c02a6098cf0c4efc8a7a81590ea47bad` |
| Konfirmasi | `d084dd758c0844cea306db2be9bfbc6b` |
| Berhasil | `5b774a2ed2c74e9fba931ef9ca42d4ef` |
| Aktif Kembali | `7a7cf9cb97b4431eaf05af3b0993e9e9` |
| Gagal | `d44119e59b144a939717922f3493cf17` |

Gunakan frame Produk sebagai acuan visual bersama, termasuk render 360 × 800 dp untuk frame yang metadata Stitch-nya tercatat sebagai Desktop. Gunakan Geist, margin horizontal 16 dp, serta untuk mode terang gunakan latar `#F7F6F2`, permukaan putih, dan aksen `#2157D5`. Tampilkan tab Produk, Layanan, dan Kategori, daftar satu kolom, serta lima tujuan navigasi bawah. Form Tambah/Edit dan alur Nonaktifkan memakai tampilan yang berlaku untuk masing-masing alur.

- `Tambah Barang (Margin Integration)`
  - Screen ID: `b0e520e7ed2d4d7481c7b29017fa4e57`
  - Fungsi: acuan Edit Item dengan pemisahan produk dan jasa serta input harga modal atau biaya dasar
  - Terkait issue: `#3`

- [Edit Item — Mode Gelap](https://stitch.withgoogle.com/projects/10109413705312535645?screen=58f468e2e29647358418e6019550bdf5)
  - Acuan warna form edit produk dan layanan saat tema Android gelap (#146). Pertahankan tombol kembali dan aksi Simpan Perubahan tanpa navigasi utama.

- `Tambah Item` pada `/catalog/create`
  - Fungsi: tambah Produk atau Layanan, dengan validasi isian, pemeriksaan kas, dan konfirmasi setelah penyimpanan.
  - Acuan: [Stitch Eksplorasi Katalog](https://stitch.withgoogle.com/projects/10109413705312535645) dan [issue #91](https://github.com/iqbalmaulana03/pujangga-pos/issues/91).
  - Form mengikuti aturan navigasi aplikasi dengan app bar kembali dan footer simpan. Navigasi utama terlihat kembali di halaman asal setelah form ditutup.

| Keadaan Tambah Item | ID Stitch |
| --- | --- |
| Produk | `82800b1a3d414b71bc3eaae6dcb05a5c` |
| Layanan | `edc07bd2988f423e908916a651b04f23` |
| Validasi | `335cb46bb2064e72bf3b0dca5785f249` |
| Kas Tidak Cukup | `bf91ecc92c66459094f6d2bc0915fd9b` |
| Berhasil | `d348a4ef79a24582b4ce442b98f93d45` |
| Produk (Mode Gelap) | `4e38fc8c18d2421fb701db06eeeffe83` |
| Layanan (Mode Gelap) | `c478755f748040a2860d87e0f53b74eb` |
| Validasi Produk (Mode Gelap) | `a3af24b4406b4d3181f84498324fbb76` |
| Kas Tidak Cukup (Mode Gelap) | `79ba8caaae8f4df5a6f3e750728cd3b5` |
| Produk Berhasil Disimpan (Mode Gelap) | `2bbc81b1829a4d81896e76d8dbf3d475` |

### Alur Transaksi

- Proyek Stitch: [Pujangga-POS — Prototipe Transaksi](https://stitch.withgoogle.com/projects/10553121625197621191)
- Terkait issue: [#96](https://github.com/iqbalmaulana03/pujangga-pos/issues/96), lanjutan #4
- Palet dan ikon mengikuti Eksplorasi Katalog. Riwayat tetap dapat dibuka dari kepala halaman Transaksi.

| Frame final | ID Stitch |
| --- | --- |
| Transaksi Baru — Pilih Item | `2e0e24008f444c44ab2bb07d40b04851` |
| Transaksi Baru — Keranjang dan Pembayaran | `15273389c39e4bbab887e178d4a526f6` |
| [Transaksi — Ubah Kuantitas — Mode Gelap](https://stitch.withgoogle.com/projects/10553121625197621191?screen=d8e2e9b03de9405789e7a4e0c0bba295) | `d8e2e9b03de9405789e7a4e0c0bba295` |
| [Transaksi Baru — Keranjang dan Pembayaran (Mode Gelap, #153)](https://stitch.withgoogle.com/projects/10553121625197621191?screen=eaff0704889f4e37afcf91d1fbe9d494) | `eaff0704889f4e37afcf91d1fbe9d494` |
| [Transaksi — Pembayaran QRIS (Mode Gelap, #154)](https://stitch.withgoogle.com/projects/10553121625197621191?screen=ea1d1925b5c94624a585ec9a1f6bfb3f) | `ea1d1925b5c94624a585ec9a1f6bfb3f` |
| Transaksi Berhasil — Bukti Transaksi | `69f21e7bc6044a96a7426e86e14026e7` |
| [Transaksi Berhasil — Bukti Transaksi (Mode Gelap, #155)](https://stitch.withgoogle.com/projects/10553121625197621191?screen=2ea8f362df744e4fa3931295d6f77150) | `2ea8f362df744e4fa3931295d6f77150` |
| Transaksi — Diskon Item — Mode Gelap | `0e1ba5f0056b46778239ad4af8da8c32` |

Bottom sheet `Diskon Transaksi (Order)` mengikuti tema sistem Android (#152). Gunakan [Transaksi — Diskon Transaksi — Mode Gelap](https://stitch.withgoogle.com/projects/10553121625197621191?screen=465e7ec3942a40cfb12d008a983b402e) sebagai acuan untuk input nominal, validasi, serta aksi `Batal` dan `Simpan`.

Pada layar sempit, keranjang tampil sebagai panel yang dapat digulir. Tata letak lebar menampilkan kisi dan keranjang berdampingan. Bukti transaksi tampil di cabang Transaksi dengan lima tujuan navigasi utama, serta aksi Transaksi Baru dan Selesai.

- [Transaksi Baru — Pilih Item — Mode Gelap](https://stitch.withgoogle.com/projects/10553121625197621191?screen=23a651091d21447d8988d1f786c60e3f)

### Pemindai bersama

- [Pindai Barcode — Mode Gelap](https://stitch.withgoogle.com/projects/10553121625197621191?screen=7df293c3b0ac4a91962d5e7114b804f0) — `7df293c3b0ac4a91962d5e7114b804f0` (#149)
- Gunakan untuk transaksi, stok, serta form tambah dan edit item. Pertahankan tombol kembali, lampu kilat, ganti kamera, bingkai pemindai, dan instruksi di bagian bawah.

### Alur Stok

- `Manajemen Stok (Refined)`
  - Screen ID: `492ac73ccb0c49a7aa4277b70cef2b67`
  - Fungsi: ringkasan stok, alert stok menipis, dan entry point penyesuaian stok
  - Terkait issue: `#9`

Untuk desain ulang Lihat Stok, gunakan ketiga layar terbaru di [proyek Stitch Stok](https://stitch.withgoogle.com/projects/18019388498942504283). [Issue #98](https://github.com/iqbalmaulana03/pujangga-pos/issues/98)

| Layar | ID Stitch |
| --- | --- |
| Lihat Stok — Daftar Barang | `e2f0e2665f024a20b2ebd674e780fd13` |
| Lihat Stok — Daftar Kosong | `9235da1e42e5474885eb14effd91b0b2` |
| Lihat Stok — Detail & Riwayat | `0147fb2ff3aa481585b2cdf7f994fd3b` |
| Lihat Stok — Detail & Riwayat — Mode Gelap ([#160](https://github.com/iqbalmaulana03/pujangga-pos/issues/160)) | `49bab627647a4c5ea4c8a1896bda878d` |

Tab Stok memakai komponen header Beranda (logo toko, nama usaha, dan tombol Pengaturan) serta navigasi utama. Detail Stok memiliki tombol kembali. Label stok `Tersedia` memakai latar `#E7F5ED` dan teks `#14613E` dari Katalog.

Mode gelap daftar dan filter Stok mengikuti tema sistem Android serta memakai header dan navigasi utama yang sama. [Issue #159](https://github.com/iqbalmaulana03/pujangga-pos/issues/159)

| Layar | ID Stitch |
| --- | --- |
| Lihat Stok — Daftar Barang — Mode Gelap | `a3e19716cdf94aedbda92b8d94587029` |
| Lihat Stok — Daftar Kosong — Mode Gelap | `de54483b43dd4226a8e800674da49333` |

Gunakan dialog `Tambah Stok` setelah pemindaian barcode yang terdaftar di Katalog. [Issue #164](https://github.com/iqbalmaulana03/pujangga-pos/issues/164)

| Layar | ID Stitch |
| --- | --- |
| Stok — Tambah dari Barcode — Mode Gelap | `d88413bd67d741e0a5ebff2b13f71658` |

Gunakan panel bersama `Sesuaikan Stok` untuk pengurangan manual dari Detail Stok. [Issue #100](https://github.com/iqbalmaulana03/pujangga-pos/issues/100)

| Layar | ID Stitch |
| --- | --- |
| Sesuaikan Stok — Kurangi | `066ed730cb45458ba87e8a84e94666fe` |
| Sesuaikan Stok — Jumlah Melebihi Stok | `f26ca194f75143489f7f1cf7c522a36e` |
| Sesuaikan Stok — Kurangi — Mode Gelap (#162) | `4454f5f5bde34feaa3702c912141921e` |
| Sesuaikan Stok — Jumlah Melebihi Stok — Mode Gelap (#162) | `2557b6231e0d406b9e24afcbaac299e4` |
| Sesuaikan Stok — Set Stok Akhir — Mode Gelap (#163) | `4548ee94f2eb4c6a91485fa8b86ce20c` |

### Alur Laporan

- `Laporan — Fokus Transaksi (Ringkas)`
  - Screen ID: `f7a19b1b62bd444c93b8cb8598d854ab`
  - [Proyek Stitch](https://stitch.withgoogle.com/projects/11724726635590005418)
  - Fungsi: ringkasan transaksi dan keuangan berdasarkan periode, dengan rincian laba dan topik yang dapat dibuka
  - Terkait issue: `#102` (meneruskan `#6`)

Gunakan Geist, latar `#F7F6F2`, kartu transaksi `#1D3243`, dan aksen `#003FB0`. Judul dan navigasi utama tetap terlihat saat isi laporan bergulir.

Mode gelap mengikuti tema sistem Android dengan latar `#10161E`, kartu `#19232E`, dan aksen `#9BB9FF`. Acuan issue `#165` mencakup dua keadaan ringkasan.

- [Laporan — Fokus Transaksi (Ringkas) — Mode Gelap](https://stitch.withgoogle.com/projects/11724726635590005418?screen=905a48f9dd9848b29035780359e6fe91)
- [Laporan — Ringkasan Terbuka — Mode Gelap](https://stitch.withgoogle.com/projects/11724726635590005418?screen=f723d54d99c54997a8bba5706370703b)

Pemilih rentang tanggal untuk Laporan dan Pengeluaran mengikuti [Pilih Rentang Tanggal — Mode Gelap](https://stitch.withgoogle.com/projects/11724726635590005418?screen=2f2b974093014371ab10222cfd6f426b) (#166).

Panel **Kinerja Karyawan** pada issue `#171` mengikuti [Laporan — Kinerja Karyawan — Mode Gelap](https://stitch.withgoogle.com/projects/11724726635590005418?screen=bcacc0b50a2d4e72a2ea3076e1de664e). Di kedua tema, tampilkan biaya di bawah jumlah transaksi dan omzet tiap karyawan. Baris **Total** menjumlahkan transaksi dan omzet karyawan yang tampil.

Panel **Rincian laba** (issue `#167`) memakai kartu `#19232E` dengan garis tepi `#6B8095`, judul ringkas 44px warna sekunder `#B4C2D1`, dua baris nominal (pengeluaran berformat negatif warna error `#FFB4C0`), dan tautan teks `Rincian Pengeluaran` warna primer `#9BB9FF`.

- `Laporan — Rincian Laba — Mode Gelap`
  - Screen ID: `acdad6a4af844bdea1cc8fd9ef383550`
  - [Proyek Stitch](https://stitch.withgoogle.com/projects/11724726635590005418?screen=acdad6a4af844bdea1cc8fd9ef383550)
  - Terkait issue: `#167`

Panel grafik dan metode pembayaran pada issue `#168` mengikuti [Laporan — Tren & Pembayaran — Mode Gelap](https://stitch.withgoogle.com/projects/11724726635590005418?screen=0578d1ab871a4f2eb38127bf46f365de).

Untuk issue `#169`, panel Item & Margin mengikuti [Laporan — Item & Margin — Mode Gelap](https://stitch.withgoogle.com/projects/11724726635590005418?screen=3240a6b447b14fda9571692b5bc3edf2).

Ringkasan modal kumulatif, ROI, dan grafik pertumbuhan kapital pada issue `#170` mengikuti [Laporan — Modal Usaha — Mode Gelap](https://stitch.withgoogle.com/projects/11724726635590005418?screen=ba9ac583b80744fb8b316c3e7a50f98b).

### Alur Riwayat Transaksi

- `Riwayat Transaksi — Daftar`
  - Screen ID: `9fbbba9dd1ee442caff35a9d9f3a4caa`
  - Fungsi: daftar transaksi terbaru per tanggal lokal, dengan pencarian dan filter di atas daftar
  - Terkait issue: `#95`

- `Riwayat Transaksi — Kosong`
  - Screen ID: `a340c47626bf432cacc3605089d82298`
  - Fungsi: keadaan awal tanpa transaksi dengan aksi `Mulai Penjualan Baru`
  - Terkait issue: `#95`

- `Riwayat Transaksi — Daftar — Mode Gelap`
  - Screen ID: `9621b55b9aac4be3bda34e5e0f7c3484`
  - Terkait issue: `#156`

- `Riwayat Transaksi — Kosong — Mode Gelap`
  - Screen ID: `e5555dc79d0841c68037e0b7964d096a`
  - Terkait issue: `#156`

Keempat frame Riwayat tersebut ada di [proyek prototipe Transaksi](https://stitch.withgoogle.com/projects/10553121625197621191). Gunakan palet Katalog, tipografi Geist, ikon garis, dan lima tujuan navigasi utama dengan Transaksi aktif.

#### Detail dan Pembatalan Transaksi

Gunakan empat frame [prototipe Transaksi](https://stitch.withgoogle.com/projects/10553121625197621191) untuk alur dari Riwayat Transaksi pada [issue #97](https://github.com/iqbalmaulana03/pujangga-pos/issues/97). Palet, tipografi, dan ikon mengikuti [Katalog Eksplorasi](https://stitch.withgoogle.com/projects/10109413705312535645).

| Frame | ID Stitch | Fungsi |
| --- | --- | --- |
| Batalkan Transaksi — Detail | `9d6f96a173504680a3fe4dc43728a5b6` | Faktur selesai dengan aksi pembatalan |
| Batalkan Transaksi — Konfirmasi | `cc49d165e63e4d33bbd2e450b48b1e08` | Dialog dengan nomor faktur, total, dan dampak pembatalan |
| Batalkan Transaksi — Berhasil | `05844d2971a04a2299bfee746bbe94ca` | Faktur asli dengan status Dibatalkan dan Total Awal |
| Batalkan Transaksi — Gagal | `77d96e321d634adabe55239b7b386c9f` | Pesan gagal di atas aksi yang membuka kembali dialog |
| [Detail (Mode Gelap)](https://stitch.withgoogle.com/projects/10553121625197621191?screen=fbd092e3b2254bbb8e8a976a8ee0c67c) | `fbd092e3b2254bbb8e8a976a8ee0c67c` | Faktur selesai dan aksi pembatalan (#157) |
| [Konfirmasi (Mode Gelap)](https://stitch.withgoogle.com/projects/10553121625197621191?screen=bfb7ed91a5734dcc95422e1e1fd70461) | `bfb7ed91a5734dcc95422e1e1fd70461` | Nomor faktur, total, dampak, dan konfirmasi pembatalan (#158) |
| [Berhasil (Mode Gelap)](https://stitch.withgoogle.com/projects/10553121625197621191?screen=32d8bfc32dca48bbab4f1b6a425b6271) | `32d8bfc32dca48bbab4f1b6a425b6271` | Faktur dibatalkan dengan Total Awal (#157) |
| [Gagal (Mode Gelap)](https://stitch.withgoogle.com/projects/10553121625197621191?screen=4f8d7d7be50d45b79dc04d2a0bd97ab0) | `4f8d7d7be50d45b79dc04d2a0bd97ab0` | Pesan gagal di atas aksi untuk mencoba kembali (#158) |

### Alur Pengeluaran Operasional

- Desain ulang Pengeluaran (#247) memakai pasangan frame berikut untuk alur daftar, tambah, rincian, edit, dan hapus.

| Keadaan | Mode terang | Mode gelap |
| --- | --- | --- |
| Daftar | [Referensi Flutter](https://stitch.withgoogle.com/projects/3855424189443229582?screen=db13f88377d2478a8e0e0bcfb3362a30) dan [Desain Ulang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=1d97602e15b740b08eed8294a2621471) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=b01bec5e99254ce99903b3b154eb236b) |
| Periode kosong | [Frame terang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=dd80bfb83f774597886a697bd7cee50e) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=7736fddc5de1490e8fd42f16dffe49d8) |
| Tambah manual | [Frame terang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=df89c4cb22d440b8aa5ee2c9aab93035) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=1baf1cd3361a422c879baeb1ee8ef93f) |
| Tambah gaji bulanan | [Frame terang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=2f8393e97ecf4f4a80441a7f294e2e5f) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=4b644b1680c9429891d209c664a7f135) |
| Rincian manual | [Frame terang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=74fa48157ab64cdda4261951bd8660e3) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=76616706ba254b629c7cd4a8a503191b) |
| Rincian gaji bulanan | [Frame terang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=a6728c7765c9493a93f32c589a68ab35) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=e9d3cc539de94cc7adfa3ba83de10c4e) |
| Edit dan validasi | [Frame terang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=8022cc94c6184701baf8a475912dd60d) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=6c85e608af4b4f86a778fbbe258a4fcf) |
| Konfirmasi hapus | [Frame terang](https://stitch.withgoogle.com/projects/3855424189443229582?screen=d13e0ff5435a42a4ba79cb87517c95a3) | [Frame gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=9ce4c6452e384f01a43cb9cc8227828d) |

Kedua frame daftar terang memakai tata letak yang sama dengan contoh data berbeda. Pengeluaran mengikuti palet masing-masing tema dan tipografi Geist dari Stitch. Mode gelap memakai filter aktif `#263C63`, permukaan hanya baca `#303B48`, serta peredup hitam 60% pada konfirmasi hapus. Rincian komisi tertaut memakai pola hanya baca dari rincian gaji, dengan transaksi penjualan sebagai sumber. Form memakai kategori dan mata uang aktif yang didukung Flutter.

Frame sebelumnya merujuk implementasi sebelum #247.

- `Tambah Pengeluaran`
  - Screen ID: `ba07a54505bf424ba01b0adb920cead6`
  - Fungsi: form pencatatan biaya operasional harian
- [Tambah Pengeluaran — Mode Gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=ed9df09cdc17494db63483c653d7f2cd)
  - Screen ID: `ed9df09cdc17494db63483c653d7f2cd`
  - Fungsi: form mengikuti tema sistem Android dengan aksi simpan yang tetap terjangkau saat keyboard terbuka
  - Terkait issue: `#173`
- [Tambah Pengeluaran — Gaji Karyawan — Mode Gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=b0814b7e70674f61aee533470a3eaaf0)
  - Pemilih karyawan bergaji bulanan dan nominal hanya baca yang mengikuti periode pengeluaran
  - Terkait issue: `#174`

### Alur Pengaturan

- [`Pengaturan — Pujangga-POS`](https://stitch.withgoogle.com/projects/17270849819780921036?screen=a756a254619c4dbbb837968bf674b766)
  - Screen ID: `a756a254619c4dbbb837968bf674b766`
  - Fungsi: pengaturan usaha dengan modal awal usaha, preferensi operasional, dan manajemen data lokal tanpa konsep login atau logout
  - Cadangan Pemulihan tetap tersedia melalui Pulihkan Data.
  - Terkait issue: `#7`, `#103`

- [Pengaturan — Pujangga-POS — Mode Gelap](https://stitch.withgoogle.com/projects/17270849819780921036?screen=3859b9395e0042deab186b28added40d)
  - Screen ID: `3859b9395e0042deab186b28added40d`
  - Fungsi: halaman utama Pengaturan mengikuti tema sistem Android, termasuk sakelar preferensi dan kartu reset.
  - Terkait issue: `#177`

- `Edit Profil Usaha — Pujangga-POS`
  - Screen ID: `5d30f6caa2ff4f9eb3ba7181935e3964`
  - Fungsi: formulir layar penuh untuk memperbarui identitas dan logo usaha dari kartu profil di Pengaturan
  - Terkait issue: `#104`
  - [Proyek Stitch](https://stitch.withgoogle.com/projects/17270849819780921036)
  - Acuan #178 mengikuti [Edit Profil Usaha — Mode Gelap](https://stitch.withgoogle.com/projects/17270849819780921036?screen=7890dd8dce3b438d915d535f0b12d7ce) dan [Pemilih dan Pratinjau Logo — Mode Gelap](https://stitch.withgoogle.com/projects/17270849819780921036?screen=617c2119699a4f73bdff69aad05f753d).

- [`Modal Awal Usaha`](https://stitch.withgoogle.com/projects/17270849819780921036?screen=86c349e0d65a45e4af2962f26f707eef)
  - Screen ID: `86c349e0d65a45e4af2962f26f707eef`
  - Fungsi: dialog untuk memperbarui nominal modal awal dari Administrasi Bisnis di Pengaturan dengan mata uang aktif.
  - Terkait issue: `#105`

- [`Modal Awal Usaha — Mode Gelap`](https://stitch.withgoogle.com/projects/17270849819780921036?screen=a5ceae161fc8456ea43b613a6ea91dcd)
  - Screen ID: `a5ceae161fc8456ea43b613a6ea91dcd`
  - Fungsi: dialog modal awal yang mengikuti tema sistem Android saat dibuka dan saat tema berubah.
  - Terkait issue: `#179`

- [`Pilih Mata Uang`](https://stitch.withgoogle.com/projects/17270849819780921036?screen=b1d6b210a2424bc2a1fc46238a3e5c7f)
  - Screen ID: `b1d6b210a2424bc2a1fc46238a3e5c7f`
  - Fungsi: dialog IDR, USD, dan SGD dari Preferensi Operasional dengan pembatasan perubahan mata uang dari #73.
  - Terkait issue: `#106`

- [`Pilih Mata Uang — Mode Gelap`](https://stitch.withgoogle.com/projects/17270849819780921036?screen=026c94d975ce455498f914e3fc0e9235)
  - Screen ID: `026c94d975ce455498f914e3fc0e9235`
  - Fungsi: pemilih mata uang dan peredup mengikuti tema sistem Android, termasuk saat dialog terbuka. Penolakan perubahan mata uang disampaikan lewat pesan di Pengaturan.
  - Terkait issue: `#180`

- [`Tentang Pujangga-POS`](https://stitch.withgoogle.com/projects/17270849819780921036?screen=af2fe7d098e54781828280e61b7e8d89)
  - Screen ID: `af2fe7d098e54781828280e61b7e8d89`
  - Fungsi: dialog dari bagian Tentang Aplikasi yang menampilkan nama, versi aktual, dan hak cipta aplikasi.
  - Terkait issue: `#110`

- [`Tentang Pujangga-POS — Mode Gelap`](https://stitch.withgoogle.com/projects/17270849819780921036?screen=b89dcf2b65384711a3027e7a3ffbfd70)
  - Screen ID: `b89dcf2b65384711a3027e7a3ffbfd70`
  - Fungsi: dialog dan peredup mengikuti tema sistem Android, termasuk saat dialog terbuka.
  - Terkait issue: `#186`

- Pulihkan Data (issue `#108`)
  - [Kata Sandi](https://stitch.withgoogle.com/projects/17270849819780921036?screen=f8d80260d7594bde8a9708bdc37a1859) dan [Kata Sandi Salah](https://stitch.withgoogle.com/projects/17270849819780921036?screen=4365fa09443942c58b0ebca3467f22be) memakai panel bawah untuk berkas terenkripsi.
  - [Konfirmasi](https://stitch.withgoogle.com/projects/17270849819780921036?screen=df27a358e37a4bc1bde7e953cc7545e6) menampilkan ringkasan berkas dan peringatan penimpaan. Aplikasi kemudian meminta kata sandi untuk membuat cadangan pemulihan terenkripsi sebelum data aktif diganti.

- Cadangkan Data (issue `#111`)
  - [Dengan Kata Sandi](https://stitch.withgoogle.com/projects/17270849819780921036?screen=06eaf05e93fc46b2827361fabb5ef2cf) adalah pilihan awal. Panel menampilkan kata sandi dan konfirmasi.
  - [Tanpa Kata Sandi](https://stitch.withgoogle.com/projects/17270849819780921036?screen=ef4988e8470c4d79b9840e0cfe01cafc) menampilkan peringatan bahwa siapa pun yang memiliki file dapat membaca isinya.

### Alur Karyawan

- [Karyawan — Daftar — Mode Gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=727ce48a332d460786204b620d857820)
- [Karyawan — Kosong — Mode Gelap](https://stitch.withgoogle.com/projects/3855424189443229582?screen=0fa3754da84146018912a4f0cf36c177)

Kedua layar menjadi acuan issue `#175` untuk subalur Pengaturan → Karyawan. Daftar tetap menyertakan nominal gaji bulanan agar informasi kompensasi tersedia di kedua tema. Gunakan latar yang sama untuk app bar pada semua keadaan daftar.

## 2. Aturan Navigasi Final

- Bottom navigation final harus konsisten dengan 5 item:
  - `Beranda`
  - `Katalog`
  - `Transaksi`
  - `Stok`
  - `Laporan`
- `Pengaturan` bukan tab utama.
- `Riwayat Transaksi` adalah subflow dari transaksi atau shortcut dari beranda, bukan tab baru.
- Screen form seperti `Tambah Barang` sebaiknya memakai app bar dengan tombol kembali, bukan bottom navigation utama.

## 3. Screen Lama yang Tidak Lagi Jadi Acuan

Screen berikut tidak dipakai sebagai referensi utama jika sudah ada versi refined atau versi berbahasa Indonesia:

- `Business Setup` - `fddc9b922cfe470799df2b00de130cdf`
- `Dashboard` - `83e192048f794f6681c8c7b2d8d8a34d`
- `Catalog` - `a3fa1349fd3947578dd2bdaa195e04e0`
- `Katalog` - `143f9b18db9d4fcca87cf6f9beac08e5`
- `Add/Edit Item` - `6f3d7a788bd547e18b65b2289e70dfb7`
- `New Sale` - `405698dbea0844b3839fa27ef21c54b6`
- `Transaction Success` - `5c9a8866a8a040a9a1e36d615e885234`
- `Stock Management` - `64f118bd35034f1a876230fc784334c7`
- `Reports` - `977f5a77fe2249e29705dcfb608e7b58`
- `Transaction History` - `5640a8e70acf43f78bfe85ac31e32d59`
- `Transaction Detail` - `90f8f1bf8be349a2a1180c11120e0b21`
- `Detail Transaksi` - `4d7d925fe610423880d0eafb586073ba`
- `Settings` - `51a67eb42b894b57962755d0241814f8`
- `Beranda` - `cc1e8b29c9d8417f96196e6a65046720`
- `Beranda (Refined)` - `78fea7bf17994ea1bbcf5ca3de51c0b6`
- `Laporan` - `c24c1bf5bdfc4d04b3434a5e5f444f1b`
- `Laporan (Refined)` - `62e0feb2c1cd431da53b60664d970555`
- `Laporan (Margin Refined)` - `0b87761dc37d4db3a89f40a1fdca0232`
- `Riwayat Transaksi` - `83445c138f0945a8a8c4b20154fa48e7`
- `Riwayat Transaksi (Refined)` - `bc9d71eefe764dabbb279f9f8cadb250`
- `Riwayat Transaksi (Kosong)` - `fe7da2c17da346fd929e40456b61eae1`
- `Tambah Barang` - `c526e0a669c14ecaa3518df5325b2df6`
- `Tambah Barang (Refined)` - `69e916e132b549ed87c38241c2748851`
- `Manajemen Stok` - `65f87a1902b04cde9ad0deb2fbf29e1a`
- `Pengaturan` - `0030e516d208429c827c3a444beea7fe`
- `Pengaturan (Refined)` - `19b70ffb87c84cf2a3878aefa3f825d3`
- `Pengaturan (Refined Local-First)` - `3eadc083cfe94d7a8210c1f1e82e3cfe`
- `Pengaturan (Capital Feature)` - `575d0f627212423f83fa661c29db4395`

## 4. Status Final

Untuk scope MVP saat ini, canonical screen set di atas dianggap final dan siap dipakai sebagai acuan implementasi Flutter.

Artinya:

- tidak ada refinement desain yang masih wajib dikerjakan sebelum implementasi
- `Laporan — Fokus Transaksi (Ringkas)` menjadi acuan Laporan untuk issue `#102`
- refinement tambahan hanya dilakukan jika nanti ada keputusan produk baru, temuan QA, atau kebutuhan implementasi yang benar-benar memaksa perubahan
