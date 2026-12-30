# Desain Fitur Tiket (Mobile)

Tujuan: menghadirkan halaman **Tiket** di tab navigasi utama (`MainScreen` indeks `3`) dengan tampilan selaras Beranda (`AppColors`, Gilroy, `AppTheme`, lebar `<= 360px`) serta aturan bisnis, status, QR, dan kontrak API yang sama persis dengan halaman web `TiketSaya.jsx`, `DetailTiket.jsx`, dan `TiketGagal.jsx`.
Dokumen ini melengkapi `README1.md`, `DESIGN-RUANGAN.md`, dan `DESIGN-MEEFOOD.md`. **Backend tidak diubah**.

## Sumber acuan (read-only)

Di `..\Projek-Akhir-PBP\`:
- Frontend web: `frontend\src\pages\user\tiket-saya\TiketSaya.jsx`, `DetailTiket.jsx`, `TiketGagal.jsx`, `frontend\src\pages\public\Ruangan\MetodePembayaran.jsx`, `frontend\src\components\Badges.jsx`.
- Backend: `backend\routes\pembayaranRoutes.js`, `controllers\pembayaranController.js`, `services\pembayaranService.js`, `models\pembayaranModel.js`.

## Keputusan yang disetujui

1. **Tab `Riwayat` hanya menampilkan tiket non-aktif (`Opsi B`)**:
   - **Tab `Aktif`** berisi tiket berstatus `Belum check-in`, `Check-in`, atau `Pending`.
   - **Tab `Riwayat`** berisi tiket non-aktif berstatus **`Selesai`**, **`Kadaluwarsa`**, **`Gagal`**, atau **`Dibatalkan`**.
   - **Chip filter status di `Riwayat`** mengikuti status tersebut saja: `Semua Status`, `Selesai`, `Kadaluwarsa`, `Gagal`, `Dibatalkan` (plus chip `Reset` jika filter/pencarian aktif).
2. **Tiket `Pending` memiliki `"Bayar Sekarang"`, tanpa batal manual**:
   - Mengikuti web (`TiketSaya.jsx` & `DetailTiket.jsx`): tidak ada tombol batal manual di daftar/detail tiket.
   - Pembatalan terjadi otomatis lewat `POST /api/pembayaran/:midtransOrderId/cancel` saat batas waktu 15 menit habis di `MetodePembayaranScreen` (atau dibersihkan backend dengan `410 RESERVATION_TIME_PASSED` bila `startAt <= now`).
3. **QR di `DetailTiketScreen` dapat diperbesar**:
   - Mengetuk kode QR check-in yang valid membuka `showQrSheet` (dari Beranda) agar mudah dipindai kasir.
4. **Lanjut bayar tidak membuat booking baru atau langsung charge**:
   - Membuka `MetodePembayaranScreen` dari `"Bayar Sekarang"` menggunakan `bookingId` yang sudah ada (memuat `GET /api/reservasi/:id`), **tidak** memanggil `POST /api/reservasi`, dan **tidak** langsung memanggil `POST /api/pembayaran/charge` sebelum user memilih metode bayar (VA/QRIS) dan menekan tombol bayar.
5. **Muat ulang setelah kembali dari pembayaran**:
   - Setelah kembali dari `MetodePembayaranScreen`, daftar tiket (`TiketProvider.load()`) dan detail tiket (`fetchDetail`) dimuat ulang agar status terbaru (`Berhasil` -> `Belum check-in`, `Kadaluwarsa`, dll.) langsung tampil.
6. **Perilaku pembayaran Ruangan tidak boleh berubah**:
   - Seluruh alur Ruangan (`RuanganScreen` -> `MetodePembayaranScreen`, tahap 7a–7e) tetap identik.
7. **Verifikasi**:
   - Semua test memakai `http.BaseClient` fake, dilarang memanggil API production; `flutter analyze` dan `flutter test` wajib lolos di setiap tahap.

## Gaya bersama (sama dengan Beranda dan Ruangan)

- Latar `AppColors.thinPurple`, kartu `AppColors.white`, border `AppColors.border`, radius `AppTheme.radius` (`12`).
- Font Gilroy, konten `<= 360px` dengan padding `AppTheme.edgePadding` (`16`), scrollable tanpa overflow.
- Judul `AppColors.textHeading` 22/700, subjudul `AppColors.text` 14/500.
- `StatusBadge` memakai varian `'user-tiket'`:
  - `Belum check-in`, `Check-in`: `AppColors.lightPurple` / putih
  - `Pending`, `Menunggu Pembayaran`: `AppColors.amber50` / `AppColors.amber700`
  - `Selesai`: `AppColors.black5` / `AppColors.black40`
  - `Kadaluwarsa`, `Gagal`: `AppColors.red50` / `AppColors.red600`
  - `Dibatalkan`: `AppColors.black5` / `AppColors.black60`

## 1. Tab Aktif dan Riwayat, serta aturan tiket masuk tab mana

```
Tab Tiket (MainScreen index 3)
  └─ GET /api/reservasi
       ├─ [0 tiket total] -> TiketGagalView ("Tidak ada tiket aktif" + tombol "Reservasi" -> tab Ruangan index 1)
       └─ [>= 1 tiket] -> TabBar ("Aktif" | "Riwayat") + RefreshIndicator
            ├─ Tab "Aktif": status in {'Belum check-in', 'Check-in', 'Pending'} (urut startAt ASC)
            │    ├─ Ketuk kartu -> DetailTiketScreen(bookingId)
            │    └─ Ketuk "Bayar Sekarang" (Pending) -> GET /reservasi/:id -> MetodePembayaranScreen
            │         └─ Kembali -> muat ulang daftar tiket (+ Beranda saat berhasil/kadaluwarsa)
            └─ Tab "Riwayat": status in {'Selesai', 'Kadaluwarsa', 'Gagal', 'Dibatalkan'} (urut API startAt DESC)
                 ├─ Pencarian teks + Chip filter ('Semua Status', 'Selesai', 'Kadaluwarsa', 'Gagal', 'Dibatalkan') + 'Reset'
                 └─ Ketuk kartu -> DetailTiketScreen(bookingId)
```

- **Aturan pembagian tab (Opsi B)**:
  - **Masuk Tab `Aktif`**: hasil `labelStatusTiket(row, now)` adalah `'Belum check-in'`, `'Check-in'`, atau `'Pending'` (`Booking.isActive == true`). Diurutkan dari `startAt` terdekat (ASC), konsisten dengan `BerandaProvider.activeBookings`. Jika Tab `Aktif` kosong sementara Tab `Riwayat` ada isinya, tampilkan kartu empty state `"Kamu belum punya tiket aktif"` (`tiket-gagal.png`) + tombol pintasan ke Ruangan atau tab `Riwayat`.
  - **Masuk Tab `Riwayat`**: seluruh tiket yang `!booking.isActive` — yaitu **`Selesai`**, **`Kadaluwarsa`**, **`Gagal`**, atau **`Dibatalkan`** (tetap dalam urutan terbaru dari API `start_at DESC, id DESC`). Bila user belum punya riwayat sama sekali, atau hasil pencarian/filter kosong, tampilkan empty state (`tiket-kosong.png` + `"Tiket tidak ditemukan"` + `"Reset filter"` bila ada filter).

## 2. Susunan layar daftar, detail, dan tiket gagal versi HP

### 2.1 Daftar Tiket (`screens/tiket/tiket_screen.dart`)
- **Header**: judul `"Tiket"` + subjudul `"Temukan tiket aktifmu di sini dan gunakan untuk check-in saat tiba di meeThink"`.
- **Keadaan khusus 0 tiket**: jika `tickets.isEmpty` saat ready (sama dengan `if (!loading && !error && tickets.length === 0)` di `TiketSaya.jsx`), langsung tampilkan `TiketGagalView`.
- **Keadaan loading / error**: placeholder abu-abu saat loading; kartu pesan error + tombol `"Coba lagi"` saat gagal.
- **Tab `Aktif`**:
  - Kartu per tiket aktif:
    - Baris atas (tappable ke `DetailTiketScreen`): kotak kiri `52x52` berisi `QrImageView` bila `canShowQr` (`Belum check-in` / `Check-in` + `qrToken` ada) atau kotak ikon silang merah (`Icons.close`) bila belum lunas; tengah judul `ruangan`, subjudul `kursi`, tanggal & jam `${mulai} - ${selesai}`; kanan `StatusBadge(status, variant: 'user-tiket')`.
    - Footer khusus status `Pending` (dipisahkan garis tipis): teks `"Bayar sebelum DD Bulan YYYY HH.mm WIB"` jika `expiresAt != null` atau `"Selesaikan pembayaran agar QR check-in tersedia."`, serta tombol `"Bayar Sekarang"` (`FilledButton` ringkas, anti-double tap).
- **Tab `Riwayat`**:
  - `TextField` pencarian (`"Cari tiket, ruangan, atau nomor meja"` mencocokkan `ruangan`, `kursi`, `id`/`bookingCode`).
  - Bar chip horizontal (`Semua Status`, `Selesai`, `Kadaluwarsa`, `Gagal`, `Dibatalkan`, + chip `Reset` jika filter/pencarian aktif).
  - Daftar kartu riwayat (menggantikan tabel `760px` web): nama `ruangan`, `kursi`, `StatusBadge`, kode booking, tanggal + jam pemakaian, dan total harga `formatRupiah(total)`. Ketuk kartu membuka `DetailTiketScreen`.
  - Empty filter / belum ada riwayat: ilustrasi `assets/images/tiket-kosong.png` (`width: 160`) + `"Tiket tidak ditemukan"` (atau `"Belum ada riwayat tiket"` bila belum ada riwayat sama sekali) + tombol `"Reset filter"` saat filter aktif.

### 2.2 Detail Tiket (`screens/tiket/detail_tiket_screen.dart`)
- `Scaffold` dengan `AppBar(title: const Text('Detail Tiket'))`.
- Saat dibuka memuat `GET /api/reservasi/:id` (menampilkan loading/error + `"Coba lagi"` bila gagal).
- Susunan vertikal aman di `360px`:
  1. **Kartu `Kode QR`**:
     - `canShowQr` (`paymentStatus == 'berhasil' && qrToken.isNotEmpty && (status == 'Belum check-in' || status == 'Check-in')`): render `QrImageView(data: qrToken, size: 200)` dibungkus `InkWell` yang membuka `showQrSheet(context, booking)` untuk zoom QR check-in.
     - `tampilQrGagal` (`status == 'Selesai' || status == 'Kadaluwarsa' || status == 'Pending'`): render `assets/images/qr-gagal.png` (`width: 180`, fallback ikon bila aset gagal).
     - Status lain (`Dibatalkan`, `Gagal`) atau belum lunas non-tampilQrGagal: ikon silang merah `Icons.close` + `"QR belum tersedia"`.
     - Keterangan teks di bawah QR sama dengan web `DetailTiket.jsx`.
     - Bila `isPending`: tombol `FilledButton` `"Bayar Sekarang"` (anti-double tap) + catatan `"Pilih metode pembayaran apa pun. Batas waktu pembayaran tetap ... WIB."` (jika `expiresAt != null`).
  2. **Kartu `Informasi Tiket`**: `ID Order` (`midtransOrderId || transactionCode || '-'`), `Kode Booking`, `Status Tiket` (`StatusBadge`), `Tanggal Booking` (`formatTanggal(startAt)`), `Waktu Mulai dan Selesai` (`HH.mm - HH.mm WIB`), `Durasi Penggunaan` (`formatDurasi(startAt, endAt)`), `Tanggal Penerbitan Tiket` (`formatTanggal(issuedAt ?? createdAt)`).
  3. **Kartu `Informasi Ruangan`**: `Jenis Ruangan`, `Nomor Meja`, `Harga per jam` (`formatRupiah(room.harga)`), `Kapasitas` (`${kapasitasMax} Orang` / `-`).
  4. **Kartu `Pembayaran`**: `Subtotal` (`formatRupiah(grossAmount ?? fallbackTotal)`), `Metode Pembayaran` (`labelMetodePembayaran(paymentChannel, paymentType)`), dan baris `Batas Pembayaran` (`DD Bulan YYYY HH.mm WIB`) khusus saat `isPending && expiresAt != null`.

### 2.3 Tiket Gagal (`screens/tiket/widgets/tiket_gagal_view.dart`)
- Adaptasi `TiketGagal.jsx`:
  - Ilustrasi `assets/images/tiket-gagal.png` (`width: 200`).
  - Teks `"Tidak ada tiket aktif"` dan subteks `"Maaf, kamu belum memiliki tiket aktif. Yuk, pesan ruangan dan mulai aktivitasmu bersama meeThink!"`.
  - Tombol `"Reservasi"` → berpindah ke `MainScreen` tab `1` (**Ruangan**). (Pada web tombol `"Reservasi"` belum memiliki handler `onClick`; di mobile disambungkan ke tab Ruangan).

## 3. Endpoint, response, dan kode error

Semua endpoint membutuhkan header `Authorization: Bearer <accessToken>` lewat `ApiService.request` (single-flight refresh pada `401` token habis; `401 MIDTRANS_*` langsung melempar `ApiException` tanpa refresh/retry/logout).

| Endpoint | Auth | Request | Response (`data`) | Kode error |
|---|---|---|---|---|
| `GET /api/reservasi` | Bearer | — | Array `[{id, bookingCode, ruanganId, roomName, jenisName, nomorUnit, startAt, endAt, ticketStatus, status, qrToken, issuedAt, createdAt, paymentStatus, paymentChannel, paymentType, grossAmount, amount, midtransOrderId, transactionCode, expiresAt}]` (`ORDER BY start_at DESC, id DESC`) | `401` |
| `GET /api/reservasi/:id` | Bearer | — | `{id, bookingCode, ruanganId, nomorUnit, startAt, endAt, ticketStatus, status, issuedAt, createdAt, qrToken, room:{...KOLOM_RUANGAN}, paymentStatus, paymentChannel, paymentType, transactionCode, grossAmount, expiresAt, midtransOrderId}` | `400 VALIDATION_ERROR`, `401`, `403 FORBIDDEN`, `404 NOT_FOUND` |
| `GET /api/pembayaran/metode` | Bearer | — | `[{id, name, metodeName, type, paymentType, metodePembayaranId}]` (dipakai saat lanjut bayar) | `401`, `503 MIDTRANS_*` |
| `POST /api/pembayaran/charge` | Bearer | `{bookingId, channel}` (`201`) | `{bookingId, transaksiId, transactionCode, midtransOrderId, channel, paymentType, grossAmount, amount, paymentStatus, expiresAt, vaNumber, paymentCode, qrUrl, qrString, ticketActive}` | `400 VALIDATION_ERROR`/`PAYMENT_METHOD_INACTIVE`, `401 MIDTRANS_*`, `403 FORBIDDEN`, `404 NOT_FOUND`, `409 UNIT_BOOKED`, `410 RESERVATION_TIME_PASSED`, `500 PRICE_INVALID`, `502 MIDTRANS_CHARGE_FAILED` |
| `GET /api/pembayaran/:midtransOrderId/status` | Bearer | — | `{midtransOrderId, paymentStatus, grossAmount, expiresAt, bookingId, ticketActive}` | `400 VALIDATION_ERROR`, `401 MIDTRANS_*`, `403 FORBIDDEN`, `404 NOT_FOUND`, `502 MIDTRANS_STATUS_FAILED` |
| `POST /api/pembayaran/:midtransOrderId/cancel` | Bearer | — | `{cancelled, deleted, midtransOrderId, paymentStatus, bookingId, ticketActive}` | `401`, `403 FORBIDDEN`, `404 NOT_FOUND`, `502 MIDTRANS_EXPIRE_FAILED` |

> `POST /api/admin/bookings/check-in` bersifat `adminOnly` (`403 FORBIDDEN` untuk user) dan hanya dipanggil aplikasi web admin.

## 4. Aturan status, QR, dan check-in

- **Aturan Status (`labelStatusTiket(row, {now})`)**:
  - `sudahLewatPakai = endAt != null && !now.isBefore(endAt)` (`now >= endAt`)
  - `pembayaranHabis = expiresAt != null && !now.isBefore(expiresAt)` (`now >= expiresAt`)
  - Jika `paymentStatus != 'berhasil'`:
    - `'menunggu_pembayaran'` → `pembayaranHabis ? 'Kadaluwarsa' : 'Pending'`
    - `'kadaluwarsa'` → `'Kadaluwarsa'`
    - `'dibatalkan'` → `'Dibatalkan'`
    - `'gagal'` → `'Gagal'`
    - selainnya (`null`/kosong) → `sudahLewatPakai ? 'Kadaluwarsa' : 'Pending'`
  - Jika `paymentStatus == 'berhasil'`:
    - `ticketStatus == 'check_in'` → `sudahLewatPakai ? 'Selesai' : 'Check-in'`
    - `ticketStatus == 'selesai'` → `'Selesai'`
    - `ticketStatus == 'kadaluwarsa'` → `'Kadaluwarsa'`
    - selainnya (`'belum_check_in'`) → `sudahLewatPakai ? 'Kadaluwarsa' : 'Belum check-in'`
- **Aturan QR**:
  - QR check-in **hanya aktif** (`canShowQr`) jika `paymentStatus == 'berhasil'`, `qrToken.isNotEmpty`, dan status `'Belum check-in'` atau `'Check-in'`.
  - Di `DetailTiketScreen`: status `'Selesai'`, `'Kadaluwarsa'`, atau `'Pending'` menampilkan `qr-gagal.png` beserta keterangan status; status `'Dibatalkan'`/`'Gagal'` menampilkan ikon silang `"QR belum tersedia"`.
- **Aturan Check-in (`checkInBooking` backend)**:
  - Dilakukan admin di kasir (scan `qrToken` UUID atau pilih `bookingId` manual).
  - Backend menolak jika belum lunas (`400 PAYMENT_NOT_PAID`), sudah check-in (`409 ALREADY_CHECKED_IN`), atau waktu akhir `end_at` sudah lewat (`410 TICKET_EXPIRED` dan memperbarui `ticket_status = 'kadaluwarsa'`). Mobile tidak menyediakan tombol check-in sendiri.

## 5. Tiket yang belum dibayar: bisa lanjut bayar atau dibatalkan?

- **Lanjut bayar**: **Bisa**, lewat tombol `"Bayar Sekarang"` di kartu Tab `Aktif` atau di `DetailTiketScreen`.
  - Mobile memuat `GET /api/reservasi/:id` untuk mendapatkan detail ruangan, harga, dan info transaksi (`midtransOrderId`, `expiresAt`, `paymentStatus`, `paymentChannel`), lalu membuka `MetodePembayaranScreen` untuk `bookingId` tersebut.
  - **Penting**: membuka `MetodePembayaranScreen` dari tiket **tidak boleh membuat reservasi baru (`POST /reservasi`)** maupun **langsung memanggil `POST /pembayaran/charge`** sebelum user memilih metode bayar dan mengetuk tombol bayar. Timer hitung mundur (`CountdownPembayaran`) langsung tampil jika `expiresAt` sudah ada, dan `MidtransOrderId` tersimpan tetap dipantau statusnya.
  - Saat user memilih channel & mengetuk bayar: jika channel sama dengan transaksi `menunggu_pembayaran` aktif, `POST /pembayaran/charge` bersifat idempoten mengembalikan VA/QR yang sama; jika ganti channel, backend memakai `midtransOrderId` baru (`-A2`) dengan `expiresAt` awal; jika `startAt <= now`, backend menghapus booking lama & mengembalikan `410 RESERVATION_TIME_PASSED` (mobile menjalankan handler expiry).
  - Setelah kembali dari pembayaran, daftar dan detail tiket wajib dimuat ulang.
- **Dibatalkan**: **Tidak ada tombol batalkan manual** untuk user (sama seperti web). Pembatalan hanya berjalan otomatis via `POST /api/pembayaran/:midtransOrderId/cancel` saat timer 15 menit habis di `MetodePembayaranScreen`.

## 6. Komponen yang dipakai ulang dari Beranda dan Ruangan

1. **Dari Beranda & utilitas bersama**:
   - `Booking` (`lib/models/booking.dart`, diperluas field transaksi/jadwal dengan tetap kompatibel dengan `BerandaProvider`).
   - `labelStatusTiket` (`lib/utils/status_tiket.dart`), `StatusBadge` (`lib/widgets/status_badge.dart`), `formatTanggal`/`formatWaktu`/`formatDurasi`/`formatRupiah` (`lib/utils/format.dart`).
   - `showQrSheet` / `QrSheet` (`lib/screens/beranda/widgets/qr_sheet.dart`) untuk popup zoom QR di `DetailTiketScreen`.
   - `assets/images/tiket-gagal.png`.
2. **Dari Ruangan & pembayaran bersama**:
   - `Ruangan` (`lib/models/ruangan.dart`) & `TinjauanPesananResult` (`lib/screens/ruangan/tinjauan_pesanan_screen.dart`).
   - `MetodePembayaranScreen` (`lib/screens/ruangan/metode_pembayaran_screen.dart`) untuk alur lanjut bayar VA/QRIS (tanpa mengubah tampilan maupun perilaku fitur Ruangan).
   - `PaymentCard`, `PaymentSummaryRow`, `PaymentErrorBanner` (`lib/widgets/pembayaran/payment_components.dart`).

## 7. Tahapan pengerjaan yang kecil-kecil

- **9a — Aset, Model, & `TiketProvider`**: salin `tiket-kosong.png` + `qr-gagal.png` & daftarkan di `pubspec.yaml`; perluas `Booking` & tambahkan `TicketDetail` + helper format (`models/booking.dart`); buat `TiketProvider` (`providers/tiket_provider.dart`) dengan pemisahan Tab `Aktif` vs Tab `Riwayat` (`Selesai`, `Kadaluwarsa`, `Gagal`, `Dibatalkan`), filter/search/reset riwayat, dan `fetchDetail(bookingId)` + unit test fake client (`test/tiket_provider_test.dart`).
- **9b — Layar Daftar Tiket (`TiketScreen` & `TiketGagalView`)**: bangun tab `Aktif` | `Riwayat`, empty state `TiketGagalView` ("Reservasi" -> tab Ruangan), kartu aktif (`QR` / banner `Pending` + `"Bayar Sekarang"`), kartu riwayat (`tiket-kosong.png`, pencarian, chip filter `Semua Status`, `Selesai`, `Kadaluwarsa`, `Gagal`, `Dibatalkan` + `Reset`), sambungkan ke `MainScreen` tab `3` + widget test `360px`.
- **9c — Layar Detail Tiket (`DetailTiketScreen`)**: bangun kartu `Kode QR` (`QrImageView` + `showQrSheet` zoom + `qr-gagal.png`), 3 kartu informasi (`Informasi Tiket`, `Informasi Ruangan`, `Pembayaran`), tombol `"Bayar Sekarang"`, state loading/error + retry, sambungkan dari `TiketScreen` + widget test.
- **9d — Lanjut Bayar dari Tiket (`Bayar Sekarang` → `MetodePembayaranScreen`)**: sambungkan `"Bayar Sekarang"` di `TiketScreen` & `DetailTiketScreen` melalui `GET /api/reservasi/:id` -> `MetodePembayaranScreen` tanpa `POST /reservasi` dan tanpa auto-charge sebelum user pilih metode, muat ulang daftar dan detail tiket setelah kembali dari pembayaran, pastikan perilaku pembayaran Ruangan tidak berubah + widget test.
- **9e — Integrasi Akhir**: sinkronkan `TiketProvider` & `BerandaProvider` setelah pembayaran Ruangan/Tiket berhasil/kedaluwarsa, cek ulang seluruh alur end-to-end di `MainScreen`, pastikan `flutter analyze` dan seluruh `flutter test` lolos.

## Laporan perubahan backend

**Tidak ada perubahan backend yang diperlukan** untuk mengimplementasikan fitur Tiket sesuai keputusan yang disetujui.

Catatan celah backend (hanya dokumentasi, tidak perlu diubah):
1. `POST /api/pembayaran/:midtransOrderId/cancel` membutuhkan `:midtransOrderId`, sehingga tidak tersedia pembatalan langsung untuk booking `Pending` yang baru dibuat lewat `POST /api/reservasi` sebelum pernah `POST /pembayaran/charge` (`midtransOrderId == null`). Karena user tidak diberi batal manual, hal ini tidak menghambat.
2. `GET /api/reservasi/:id` tidak menyertakan instruksi VA/QR lama (`payment_payload.instructions`); lanjut bayar memanggil `POST /api/pembayaran/charge` saat user memilih channel dan menekan tombol bayar (backend sudah idempoten untuk channel aktif yang sama).
3. `GET /api/reservasi` tidak menjalankan *lazy-expiry* pada transaksi booking di DB; status `Kadaluwarsa` tetap dihitung secara lokal di client melalui `labelStatusTiket` dari `expiresAt` dan `endAt`.
