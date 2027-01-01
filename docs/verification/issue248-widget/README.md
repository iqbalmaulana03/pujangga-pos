# Karyawan pada 360 dp

Render widget Flutter menggunakan viewport 360 × 800 dp dan data sintetis yang sama untuk setiap pasangan tema.

| Keadaan | Terang | Gelap |
| --- | --- | --- |
| Daftar | [Terang](list-light.png) | [Gelap](list-dark.png) |
| Daftar kosong | [Terang](empty-light.png) | [Gelap](empty-dark.png) |
| Rincian | [Terang](detail-light.png) | [Gelap](detail-dark.png) |
| Tambah dengan komisi | [Terang](add-commission-light.png) | [Gelap](add-commission-dark.png) |
| Edit dengan gaji | [Terang](edit-salary-light.png) | [Gelap](edit-salary-dark.png) |
| Konfirmasi penonaktifan | [Terang](deactivate-light.png) | [Gelap](deactivate-dark.png) |
| Konfirmasi pengaktifan kembali | [Terang](reactivate-light.png) | [Gelap](reactivate-dark.png) |

Pengujian widget menyimulasikan inset keyboard dan pergantian tema saat form atau panel konfirmasi terbuka. Tata letak diperiksa terhadap frame Stitch dengan warna dari tema Pujangga POS. Verifikasi pada perangkat Android masih tertunda. [Tiket #248](https://github.com/iqbalmaulana03/pujangga-pos/issues/248)
