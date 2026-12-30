# Meethink Mobile

Aplikasi Flutter untuk **user** Meethink (booking ruangan dan MeeFood). Admin tetap di web.

## Lokasi project

```
C:\Users\wandy\OneDrive\Documents\
├── Projek-Akhir-PBP\          ← web (React + backend). HANYA DIBACA
└── Projek-Akhir-PBP-mobile\   ← project Flutter. README ini di sini
```

Semua file baru dibuat di `Projek-Akhir-PBP-mobile`. Jangan mengubah apa pun di `Projek-Akhir-PBP`.
Jika project Flutter belum ada, jalankan di dalam folder mobile:
`flutter create --project-name meethink_mobile .`

## Baca dulu sebelum menulis kode

Di `..\Projek-Akhir-PBP\`:

| File | Yang dicari |
|---|---|
| `frontend\src\context\api.js` | base URL dan cara request |
| `frontend\src\context\AuthContext.jsx` | alur login, penyimpanan token, refresh |
| `frontend\src\index.css` | warna `primary`, `thin-purple`, dan warna lain |
| `frontend\src\pages\user\Dashboard.jsx` | data dan logika Beranda |
| `frontend\src\components\Badges.jsx` | warna badge status |
| `backend\` (route auth, reservasi, transaksi) | bentuk response |

Jangan menebak endpoint atau nama field. Jika login hanya memakai cookie, **berhenti dan laporkan**, jangan ubah backend.

## Lingkup tahap 1

1. Tema (warna dan font)
2. Login email dan password
3. Kerangka bottom navigation: Beranda, Ruangan, MeeFood, Tiket, Profil
4. Halaman **Beranda** lengkap

Menu lain cukup halaman kosong bertuliskan "Segera hadir".

## Struktur folder

```
assets/
├── fonts/     ← salin Gilroy-*.ttf dari frontend\src\assets\fonts
└── images/    ← salin logo-meethink.png, logo-meethink-white.png, tiket-gagal.png
lib/
├── main.dart
├── theme/app_theme.dart
├── models/            user.dart, booking.dart, transaksi.dart
├── services/          api_config.dart, api_service.dart, auth_service.dart
├── providers/         auth_provider.dart, beranda_provider.dart
├── utils/             format.dart, status_tiket.dart
├── widgets/           status_badge.dart, jenis_badge.dart
└── screens/
    ├── main_screen.dart
    ├── auth/login_screen.dart
    └── beranda/
        ├── beranda_screen.dart
        └── widgets/   tiket_utama.dart, ringkasan.dart, aksi_cepat.dart,
                       kartu_booking.dart, kartu_transaksi.dart, qr_sheet.dart
```

Package: `provider`, `http`, `flutter_secure_storage`, `qr_flutter`.
Tambahkan izin `INTERNET` di `android/app/src/main/AndroidManifest.xml`.
Daftarkan font dan gambar di `pubspec.yaml`.

## Desain

Ide utama: Beranda terasa seperti **dompet tiket**. Hal pertama yang terlihat adalah booking terdekat dan QR untuk check-in.

- Font: Gilroy. Judul 22 bold, subjudul 16 semibold, isi 14 medium.
- Warna: ambil dari `index.css`. Latar putih keabu-abuan, kartu putih.
- Kartu: border tipis, tanpa shadow. Radius 12. Jarak tepi 16.
- Warna `primary` pekat hanya untuk tiket utama dan tombol utama.

```
┌─────────────────────────────┐
│ Selamat pagi, Wandy         │
│ 30 Desember 2026            │
│ ┌─────────────────────────┐ │
│ │ Nama ruangan     [status]│ │  Tiket utama
│ │ Kursi                   │ │  (latar primary)
│ │ - - - - - - - - - - - - │ │  garis sobek tiket
│ │ Tanggal, jam      [ QR ]│ │
│ └─────────────────────────┘ │
│ Total | Aktif | Belum bayar │  satu kartu, 3 kolom
│ (Ruangan) (MeeFood) (Riwayat)│ aksi cepat
│ Booking lainnya             │
│ [ kartu booking ]           │
│ Transaksi terbaru  Lihat semua│
│ [ kartu transaksi ]         │
├─────────────────────────────┤
│ Beranda Ruangan MeeFood Tiket Profil│
└─────────────────────────────┘
```

Aturan tampilan:

- **Tiket utama**: booking aktif dengan jadwal terdekat. Sisanya masuk "Booking lainnya" (sembunyikan jika kosong).
- **QR**: ketuk untuk membuka bottom sheet berisi QR besar dan kode booking. Tampilkan hanya jika status `Belum check-in` atau `Check-in` dan `qrToken` ada.
- **Tiket Pending**: ganti QR dengan teks "Menunggu pembayaran".
- **Transaksi**: kartu, bukan tabel, maksimal 5. Isi: jenis, kode, tanggal, metode, total, status.
- **Aksi cepat**: Ruangan dan MeeFood pindah tab. Riwayat dan "Lihat semua" membuka halaman "Segera hadir".

Keadaan halaman:

- Memuat: placeholder abu-abu.
- Gagal: pesan dan tombol "Coba lagi".
- Tanpa booking aktif: gambar `tiket-gagal.png`, teks "Kamu belum punya tiket aktif", tombol "Pesan ruangan".
- Tanpa transaksi: "Belum ada transaksi."
- Tarik ke bawah untuk memuat ulang.
- Token tidak valid (401): coba refresh jika web melakukannya, jika gagal kembali ke login.

## Data dan logika (samakan dengan web)

- `GET /reservasi` dan `GET /transaksi/saya`, diambil bersamaan. Data ada di field `data`. Cek prefix URL di `api.js`.
- Port `mapBooking`, `mapTransaction`, `labelStatusTiket`, `formatDurasi`, dan sapaan dari `Dashboard.jsx` apa adanya.
- Booking aktif: status `Belum check-in`, `Check-in`, atau `Pending`, diurutkan dari jadwal terdekat.
- "Belum bayar": jumlah transaksi berstatus `Menunggu Pembayaran`.
- Tanggal dari API: `DateTime.tryParse(...)?.toLocal()`.
- Rupiah: `Rp 50.000`. Jam: `09.00`.
- Base URL di `api_config.dart` memakai domain production Vercel. Jika tidak ditemukan di repo web, tanyakan.

## Selesai jika

- `flutter analyze` tanpa error.
- Login berhasil dan tetap login setelah aplikasi dibuka ulang.
- Data Beranda sama dengan dashboard web untuk akun yang sama.
- Tidak ada teks yang terpotong di layar lebar 360.
- Tidak ada password, token, atau secret yang ditulis di kode.
