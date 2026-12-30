# Desain Fitur Ruangan (Mobile)

Tujuan: tampil **semirip mungkin dengan web di layar kecil**, disesuaikan untuk sentuhan, dan memakai gaya bersama Beranda (`AppColors`, Gilroy, `AppTheme`).
Dokumen ini memperluas `README1.md` tahap 7. Backend **tidak diubah**.

## Sumber acuan (read-only)

Di `..\Projek-Akhir-PBP\frontend\src\pages\public\Ruangan\`:
`Ruangan.jsx`, `DetailRuangan.jsx`, `DenahRuangan.jsx`, `DetailPesanan.jsx`, `TinjauanPesanan.jsx`, `MetodePembayaran.jsx`.
Endpoint, request, response, dan kode error diambil dari:
`backend\routes\ruanganRoutes.js`, `ruanganController.js`, `services\ruanganService.js`, `models\ruanganModel.js`,
`routes\pembayaranRoutes.js`, `controllers\pembayaranController.js`, `services\pembayaranService.js`, `models\pembayaranModel.js`,
`utils\midtrans.js`, `middleware\errorHandler.js`, `server.js`, serta `frontend\src\context\api.js`, `AuthContext.jsx`.

## Gaya bersama (sama dengan Beranda)

- Latar `AppColors.thinPurple`, kartu `AppColors.white` border `AppColors.border` radius `AppTheme.radius` (12).
- Font Gilroy, konten ≤360 dengan padding samping `AppTheme.edgePadding` (16), scrollable.
- Teks judul `AppColors.textHeading` 22/700, subjudul `AppColors.text` 14/500, badge mengikuti `JenisBadge` / `StatusBadge`.
- Tombol utama `FilledButton` (`AppColors.primary`, tinggi 48, radius 12, teks putih 14/600); saat proses nonaktif dan teks berubah.
- Semua aksi yang memicu request atau navigasi berat **dicegah ditekan dua kali** (guard boolean / `isCreating`, lihat Catatan 4).

## Keputusan yang disetujui

1. **Pembayaran mobile: VA dan QRIS saja.** E-wallet (`dana`, `gopay`, `shopeepay`) disembunyikan; tidak memakai `url_launcher`. Daftar metode tetap diambil dari `/pembayaran/metode` lalu difilter hanya `type == 'bank'` atau `type == 'qris'`.
2. **Status ruangan `tidak_tersedia` / `dalam_perbaikan` → tombol "Pesan Sekarang" dinonaktifkan di mobile.** Backend tidak diubah.
3. **401 dengan kode `MIDTRANS_*` bukan sesi habis.** Jangan refresh, retry, atau logout; tampilkan `message` errornya. `ApiService.request` harus memeriksa `code` pada body 401 sebelum memanggil `refreshOnce()`: bila `code` diawali `MIDTRANS_`, lempar `ApiException` langsung (tanpa refresh/retry/logout). Kode terkait: `MIDTRANS_NOT_CONFIGURED`, `MIDTRANS_ENV_MISMATCH`, `MIDTRANS_CHARGE_FAILED`, `MIDTRANS_STATUS_FAILED`, `MIDTRANS_EXPIRE_FAILED`, `MIDTRANS_REFUND_FAILED`.
4. **Anti-double tap** pada tombol "Pesan Sekarang" (Detail), "Pilih Metode Bayar" (Tinjauan), dan "Bayar / Pilih Metode" (Pembayaran): guard `_submitting` + `onPressed == null` saat proses; reset di `finally` atau saat widget dibuang.
5. **Timer dan polling berhenti saat halaman ditutup** (`dispose()` membatalkan `Timer`/`StreamSubscription` dan menandai `mounted`). **Status dicek ulang saat aplikasi dibuka kembali** (saat `MetodePembayaranScreen` di-init / `initState` atau saat `AppLifecycleState.resumed`, panggil `GET /pembayaran/:midtransOrderId/status` bila ada `midtransOrderId` tersimpan, lalu sinkronkan modal status).
6. **Test memakai `http.BaseClient` fake** (pola `test/beranda_screen_test.dart`); **dilarang** memanggil API production.

## 1. Alur halaman

```
Tab Ruangan (MainScreen index 1)
  └─ RuanganScreen           daftar + filter (client-side)
       └─ DetailRuanganScreen  galeri, fasilitas, aturan, tombol "Pesan Sekarang"
            └─ DetailPesananScreen       [1/3] tanggal, jam, denah, ketersediaan, catatan
                 └─ TinjauanPesananScreen [2/3] ringkasan + POST /reservasi
                      └─ MetodePembayaranScreen [3/3] VA/QRIS + timer + status
                           └─ berhasil → tiket aktif / Beranda (refresh)
```

- Guard login: `TinjauanPesananScreen` dan `MetodePembayaranScreen` mengasumsikan sesi aktif (`AuthProvider`); bila `SessionRejectedException`, kembali ke Login.
- State booking yang dibawa antar layar: `room`, `date`, `startTime`, `endTime`, `duration`, `selectedSeat` (`unitCode`), `total`, `bookingId`.
- `bookingId` dibuat sekali di Tinjauan (`POST /reservasi`) dan dipakai ulang di `POST /pembayaran/charge` agar bisa di-restore saat halaman dibuka kembali.

## 2. Susunan tiap layar versi HP

### 2.1 RuanganScreen (`screens/ruangan/ruangan_screen.dart`)
- Header ringkas "Ruangan" + subjudul singkat (tidak memakai hero besar web).
- `SearchBar` / `TextField` pencarian nama, caption, kategori, jenis, deskripsi, fasilitas.
- Chip kategori horizontal (`"Semua"` + `category_name` dari data).
- Filter kapasitas: dua slider / dua input angka 1–30 (`min <= max`, default 1–30).
- Chip fasilitas multi-pilih dari `fasilitas[].name` yang tersedia.
- Tombol `"Reset filter"` bila ada filter aktif.
- Daftar kartu ruangan: gambar pertama dari `photos` (sort `position`; fallback placeholder ikon bila kosong atau gagal dimuat), nama, `jenis_name`, kapasitas `capacity_max orang`, harga `Rp …/jam`, indikator status bila bukan `tersedia`.
- `RefreshIndicator` → `RuanganProvider.load()`; state loading (placeholder abu), error (`message` + `"Coba lagi"`), empty (`"Belum ada ruangan"` / `"Tidak ada ruangan yang cocok"`).
- Ketuk kartu → `DetailRuanganScreen` dengan objek `Ruangan`.

### 2.2 DetailRuanganScreen (`screens/ruangan/detail_ruangan_screen.dart`)
- Galeri foto horizontal/PageView dari `photos` (sort `position`), fallback bila kosong.
- Judul `name`, `JenisBadge(jenisName)`, kapasitas, `StatusBadge` status (`tersedia` / `tidak_tersedia` / `dalam_perbaikan`).
- Harga `formatRupiah(pricePerHour)` + `/jam`.
- Deskripsi (`caption` + `description`), daftar `fasilitas[].name` (chip), daftar `aturan_penggunaan[].aturan`.
- Tombol bawah `"Pesan Sekarang"` → `DetailPesananScreen`. **Nonaktif bila `status != 'tersedia'`** (Catatan 2) + anti-double tap (Catatan 4).

### 2.3 DetailPesananScreen (`screens/ruangan/detail_pesanan_screen.dart`) — langkah 1/3
- Stepper 3 langkah: `["Detail Pesanan", "Tinjauan", "Pilih Metode Bayar"]`.
- Kalender pilih tanggal: mulai hari ini, tanggal lalu dinonaktifkan. Hari ini jam mulai minimal `now.hour + 1`; bila `>= 22` otomatis besok `08:00`–`10:00`.
- Dropdown jam mulai & selesai: `08:00`–`22:00` (15 opsi bulat), `end > start`, durasi ≥1 jam. Mengubah jam mulai ≥ jam selesai → jam selesai maju 1 jam (maks `22:00`).
- `DenahRuanganWidget` (`widgets/denah_ruangan.dart`) memetakan kode unit → koordinat persen:
  - Individual Desk (`jenisId == '1'` / nama mengandung `individual`/`individu`): 43 meja `A1`–`A7`, `B1`–`B4`, `C1`–`C7`, `D1`–`D5`, `E1`–`E5`, `F1`–`F5`, `G1`–`G5` (frame `1240/1265`).
  -Study `SR01–05`, discussion `DR01–06`, meeting `MR01–04`, conference `CR01–02`, workshop `WR01–02` (frame `100/64` + Pintu/Lorong).
  - Warna: tersedia putih/border abu, dipilih hijau (`#DDF7E8` / `#1F7A4D`), terisi merah (`#FDE2E2` / `#B45454`, `disabled`). Bila jenis tidak dikenal: `"Denah untuk jenis ruangan ini belum tersedia."`
- Muat `GET /ruangan/:id/ketersediaan?date=…&startTime=…&endTime=…` setiap tanggal/jam berubah → `occupiedUnitCodes`; pilihan yang masuk daftar terisi otomatis dihapus.
- Muat `GET /ruangan/catatan-reservasi` → `catatan_pembayaran` & `catatan_penggunaan` (fallback lokal sama dengan `DetailPesanan.jsx` bila gagal).
- Ringkasan samping/bawah: `total = pricePerHour × duration`, tombol `"Lanjutkan"` aktif hanya bila ada unit terpilih & durasi valid → `TinjauanPesananScreen`.

### 2.4 TinjauanPesananScreen (`screens/ruangan/tinjauan_pesanan_screen.dart`) — langkah 2/3
- Stepper, kartu ringkas ruangan + tanggal/jam + label `"Nomor meja"` bila individual else `"Kode ruangan"` + kode unit.
- Rincian: `Subtotal` (`pricePerHour × duration`), `Biaya lainnya` (0), `Total Bayar`.
- Tombol `"Pilih Metode Bayar"` (anti-double tap via `bookingCreatingRef`/`_submitting`): panggil `POST /reservasi`, simpan `booking.id`, lanjut `MetodePembayaranScreen`. Error ditampilkan dalam banner (`message` dari backend).

### 2.5 MetodePembayaranScreen (`screens/ruangan/metode_pembayaran_screen.dart`) — langkah 3/3
- Stepper, ringkasan total pembayaran, **timer hitung mundur** dari `expiresAt` (15 menit).
- Daftar metode dari `GET /pembayaran/metode` difilter **hanya bank VA + QRIS** (Catatan 1); tampilan awal 4 kartu bank + tombol `"Lebih banyak"` bila ada QRIS, atau langsung daftar bila singkat.
- Memilih metode → `POST /pembayaran/charge` `{bookingId, channel}` (anti-double tap). Tampilkan:
  - Bank: `"No. Rekening"` = `vaNumber` / `paymentCode` + tombol salin + instruksi mBanking/iBanking/ATM (diadaptasi dari `getInstructions` web).
  - QRIS: `qrUrl` (`Image.network`) atau `qrString` (render QR lokal dengan `qr_flutter` yang sudah ada) + instruksi scan. Tidak ada tombol `"Buka Pembayaran"` (tanpa `url_launcher`).
- Tombol `"Cek Status"` → `GET /pembayaran/:midtransOrderId/status`; polling otomatis tiap **5 detik** selama `paymentStatus == 'menunggu_pembayaran'` (Catatan 5: `Timer` dibatalkan di `dispose()`, dicek ulang saat `initState` / resume).
- Modal status: `berhasil` (tiket aktif → Beranda & refresh), `kadaluwarsa`, `dibatalkan`, `gagal`, `menunggu_pembayaran`, `error`.
- Saat timer habis → `POST /pembayaran/:midtransOrderId/cancel` sekali; bila `data.paymentStatus == 'berhasil'` tampilkan modal paid, else kembali ke tiket/Beranda.
- Penanganan `RESERVATION_TIME_PASSED` (410) → jalankan alur expiry yang sama.

## 3. Endpoint, request, response, kode error

Semua response error berbentuk `{ "message": "...", "code": "..."? }` (`errorHandler.js`); `ApiService.request` sudah menangani Bearer + refresh single-flight, **kecuali** 401 `MIDTRANS_*` (Catatan 3).

| Endpoint | Auth | Request | Response (`data`) | Kode error |
|---|---|---|---|---|
| `GET /api/ruangan` | publik | — | array ruangan (`KOLOM_RUANGAN`) | — |
| `GET /api/ruangan/:id` | publik | — | 1 objek ruangan | 400 `VALIDATION_ERROR`, 404 `NOT_FOUND` |
| `GET /api/ruangan/catatan-reservasi` | Bearer | — | `{catatan_pembayaran:[], catatan_penggunaan:[]}` | 401, `VALIDATION_ERROR` |
| `GET /api/ruangan/:id/ketersediaan` | Bearer | query `date=YYYY-MM-DD`, `startTime=HH:00`, `endTime=HH:00` | `{ruanganId, startAt, endAt, occupiedUnitCodes:[]}` | 400 `VALIDATION_ERROR`, 404 `NOT_FOUND` |
| `GET /api/pembayaran/metode` | Bearer | — | `[{id,name,metodeName,type,paymentType,metodePembayaranId}]` | `MIDTRANS_NOT_CONFIGURED`, `MIDTRANS_ENV_MISMATCH` |
| `POST /api/reservasi` | Bearer | `{ruanganId, date, startTime, endTime, unitCode}` (201) | `{id, bookingCode, ruanganId, nomorUnit, startAt, endAt, ticketStatus, status, issuedAt, createdAt}` | 400 `VALIDATION_ERROR`, 403 `FORBIDDEN`, 404 `NOT_FOUND`, 409 `UNIT_BOOKED`, 410 `RESERVATION_TIME_PASSED` |
| `GET /api/reservasi/:id` | Bearer | — | `{...booking, qrToken, room, paymentStatus, paymentChannel, paymentType, transactionCode, grossAmount, expiresAt, midtransOrderId}` | 400, 403 `FORBIDDEN`, 404 `NOT_FOUND` |
| `POST /api/pembayaran/charge` | Bearer | `{bookingId, channel}` (201) | `{bookingId, transaksiId, transactionCode, midtransOrderId, midtransTransactionId, channel, paymentType, grossAmount, amount, paymentStatus, expiresAt, vaNumber, paymentCode, qrUrl, qrString, deeplink, redirectUrl, actions, room:{id,nama,harga,priceUnit}, unitCode, nomorUnit, ticketActive}` | 400 `VALIDATION_ERROR` / `PAYMENT_METHOD_INACTIVE`, 401 `MIDTRANS_*`, 403 `FORBIDDEN`, 404 `NOT_FOUND`, 409 `UNIT_BOOKED`, 410 `RESERVATION_TIME_PASSED`, 500 `PRICE_INVALID`, 502 `MIDTRANS_CHARGE_FAILED` |
| `GET /api/pembayaran/:midtransOrderId/status` | Bearer | — | `{midtransOrderId, paymentStatus, grossAmount, expiresAt, bookingId, ticketActive}` | 400 `VALIDATION_ERROR`, 403 `FORBIDDEN`, 404 `NOT_FOUND`, 502 `MIDTRANS_STATUS_FAILED` |
| `POST /api/pembayaran/:midtransOrderId/cancel` | Bearer | — | `{cancelled, deleted, midtransOrderId, paymentStatus, bookingId, ticketActive}` | 403 `FORBIDDEN`, 404 `NOT_FOUND`, 502 `MIDTRANS_EXPIRE_FAILED` |

Bentuk objek ruangan (`KOLOM_RUANGAN`):
```
id, name, caption, description, capacity_max, price_per_hour, status,
category_id, category_name, jenis_id, jenis_name, created_at, updated_at,
fasilitas: [{id, name, icon}],
photos:    [{id, url, position}],
aturan_penggunaan: [{id, aturan, jenis_id}]
```
Status ruangan: `tersedia`, `tidak_tersedia`, `dalam_perbaikan`.
Status pembayaran: `menunggu_pembayaran`, `berhasil`, `gagal`, `dibatalkan`, `kadaluwarsa`.
Status tiket: `pending`, `belum_check_in`, `check_in`, `selesai`, `kadaluwarsa`.

## 4. Aturan bisnis

- **Jam & tanggal**: bulat `08:00`–`22:00` (timezone `+07:00`), `endAt > startAt`, durasi ≥1 jam, tidak boleh di masa lalu. Hari ini minimal `now.hour + 1`; bila `>=22` → besok `08:00`–`10:00`.
- **Harga**: `total = round(price_per_hour) × durationHours`; `biayaLainnya = 0`.
- **Ketersediaan**: `occupiedUnitCodes` berasal dari booking dengan `payment_status = 'berhasil'` yang overlap `[startAt, endAt)` (`start_at < end_at` dan `end_at > start_at`). Unit terpilih wajib tidak ada di daftar ini; jika terisi setelah jadwal diubah, pilihan dihapus.
- **Konflik**: booking `pending` tidak memblokir unit. Bila unit sudah dimenangi pengguna lain saat charge, backend mengembalikan `409 UNIT_BOOKED`; pembayaran yang sudah `berhasil` namun konflik akan di-refund otomatis webhook.
- **Status ruangan**: mobile menonaktifkan tombol pesan bila `status != 'tersedia'` (Catatan 2); backend tidak diubah dan tetap menerima request.
- **Batas bayar**: **15 menit** (`EXPIRY_MINUTES`), `expiresAt` disimpan di transaksi dan **dipakai ulang** saat mengganti metode untuk booking yang sama. Habis → `POST /cancel`, lalu ke tiket/Beranda.
- **Sukses bayar**: `paymentStatus = 'berhasil'` → `ticketStatus = 'belum_check_in'`, `qrToken` aktif, `ticketActive = true`; Beranda di-refresh.
- **Anti-double submit & lifecycle**: lihat Catatan 4 dan 5.

## 5. Cara kerja pembayaran di web dan rencana mobile

**Web** (`MetodePembayaran.jsx`, `pembayaranService.js`, `midtrans.js`):
- `GET /pembayaran/metode` memfilter channel aktif dari env + tabel `metode_pembayaran`; tampilan awal 4 bank VA, `"Lebih banyak"` membuka E-Wallet & QRIS.
- `POST /pembayaran/charge` memanggil Midtrans Core `/v2/charge` (VA/QRIS; fallback Snap bila Core 403 `Access denied`; DANA selalu via Snap). Respons diekstrak menjadi `vaNumber`/`paymentCode`, `qrUrl`/`qrString`, `deeplink`/`redirectUrl`, `actions`.
- Timer dihitung dari `expiresAt`; polling `GET /pembayaran/:orderId/status` tiap 5 detik + webhook Midtrans; saat expiry memanggil `POST /cancel`.

**Mobile** (Catatan 1, 3, 4, 5):
- Hanya VA (`bca`, `bri`, `bni`, `mandiri`) dan QRIS; e-wallet disembunyikan; tanpa `url_launcher` / Snap webview.
- Tetap memanggil `GET /pembayaran/metode` lalu filter `type == 'bank' || type == 'qris'`; `POST /charge` dengan `channel` terpilih.
- Instruksi: VA menampilkan nomor + salin + langkah mBanking/iBanking/ATM; QRIS menampilkan `qrUrl` atau merender `qrString` memakai `qr_flutter`. Tombol `"Buka Pembayaran"` tidak ditampilkan.
- 401 dengan kode `MIDTRANS_*` → tampilkan `message`, **tanpa** refresh/retry/logout (Catatan 3).
- Timer + polling 5 detik dihentikan saat halaman ditutup; status dicek ulang saat aplikasi dibuka kembali (Catatan 5).

## 6. Tahapan pengerjaan kecil-kecil

- **7a** Model `Ruangan` (`models/ruangan.dart`), `RuanganProvider` (`providers/ruangan_provider.dart`), `RuanganScreen` + kartu (`screens/ruangan/ruangan_screen.dart`), hubungkan ke `MainScreen` tab 1, tes dengan fake client.
- **7b** `DetailRuanganScreen` (galeri, fasilitas, aturan, tombol pesan nonaktif bila bukan `tersedia`, anti-double tap) + tes.
- **7c** `DenahRuanganWidget` + `DetailPesananScreen` (kalender, jam, denah, `/ketersediaan`, `/catatan-reservasi`, ringkasan harga) + tes.
- **7d** `TinjauanPesananScreen` (ringkasan + `POST /reservasi` + anti-double tap + guard login) + tes.
- **7e** `MetodePembayaranScreen` (VA + QRIS, `POST /charge`, timer, polling, cek status, cancel, 401 `MIDTRANS_*`, lifecycle) + tes.
- **7f** Integrasi akhir: refresh Beranda setelah pembayaran berhasil, `flutter analyze`, `flutter test`.

Setiap tahap: `flutter analyze` + `flutter test` harus lolos sebelum lanjut. Test selalu memakai `http.BaseClient` fake, tidak memanggil API production.

## Laporan perubahan backend

**Tidak ada perubahan backend yang diperlukan.** Seluruh endpoint yang dipakai web tersedia dan bekerja dengan Bearer token mobile; `/ruangan/catatan-reservasi` dan `/ruangan/:id/ketersediaan` memang `authRequired`, sesuai alur booking yang sudah login.

Catatan (bukan perubahan):
1. `findRuanganForBooking` tidak memfilter `status`; mobile menangani sendiri dengan menonaktifkan tombol pesan (Catatan 2).
2. Peta denah saat ini hardcode di frontend web; mobile menduplikasi koordinat dan kode unit yang sama dari `DenahRuangan.jsx`.
3. E-wallet dan fallback Snap menghasilkan `redirectUrl` web; mobile tidak menampilkannya karena ruang lingkup dibatasi VA + QRIS (Catatan 1).
