# Desain Fitur MeeFood (Mobile)

Tujuan: menghadirkan fitur pemesanan makanan dan minuman **MeeFood** di aplikasi mobile yang mengikuti aturan bisnis dan kontrak API web, disesuaikan untuk layar sentuhan (≤360px), serta memakai gaya bersama Beranda dan Ruangan (`AppColors`, Gilroy, `AppTheme`).
Dokumen ini memperluas `README1.md` dan melengkapi `DESIGN-RUANGAN.md`. **Backend tidak diubah** dan belum ada kode fitur MeeFood yang ditulis sebelum tahap implementasi dimulai.

## Sumber acuan (read-only)

Di `..\Projek-Akhir-PBP\`:
- `frontend\src\pages\user\meeFood.jsx` (halaman user utama MeeFood — memakai API langsung, **bukan** `MeeFoodContext.jsx` / `data\meeFood.js` yang dipakai sisi admin)
- `frontend\src\components\Badges.jsx`, `frontend\src\components\admin\meeFood\ui.jsx`, `frontend\src\utils\urlGambar.js`
- `frontend\src\context\api.js`, `frontend\src\context\AuthContext.jsx`
- `backend\routes\menuRoutes.js`, `controllers\menuController.js`, `services\menuService.js`, `models\menuModel.js`
- `backend\routes\pembayaranRoutes.js`, `controllers\pembayaranController.js`, `services\pembayaranService.js`, `models\pembayaranModel.js`
- `backend\routes\gambarRoutes.js`, `controllers\gambarController.js`, `services\gambarService.js`
- `backend\db\trg_pesanan_meefood_guard.sql`, `backend\utils\midtrans.js`, `backend\middleware\errorHandler.js`

> Catatan: `frontend\src\context\MeeFoodContext.jsx` dan `frontend\src\data\meeFood.js` hanya dipakai halaman admin (`KelolaMeeFood.jsx`) dengan `/admin/menu` dan data dummy `INITIAL_ORDERS`. Mobile hanya menggunakan endpoint user (`/menu`, `/reservasi`, `/meefood/orders`, `/pembayaran/:midtransOrderId/status`, `/gambar/:fileId`).

## Gaya bersama (sama dengan Beranda dan Ruangan)

- Latar `AppColors.thinPurple`, kartu `AppColors.white`, border `AppColors.border`, radius `AppTheme.radius` (12).
- Font Gilroy, konten ≤360px dengan padding samping `AppTheme.edgePadding` (16), scrollable tanpa overflow.
- Judul `AppColors.textHeading` 22/700, subjudul `AppColors.text` 14/500, harga menonjol `AppColors.brightPurple` / `AppColors.primary`.
- Tombol utama `FilledButton` (`AppColors.primary`, tinggi 48, radius 12, teks putih 14/600); saat memproses nonaktif (`onPressed == null`) dan teks berubah.
- Badge status pesanan mengikuti varian `order` di `Badges.jsx`:
  - `Menunggu Pembayaran`: `AppColors.amber50` / `AppColors.amber700`
  - `Selesai`: `AppColors.emerald50` / `AppColors.emerald700`
  - `Kadaluwarsa`, `Kedaluwarsa`, `Gagal`, `Dibatalkan`: `AppColors.red50` / `AppColors.red600`
- Semua tombol aksi berat (`"Pesan Sekarang"` di keranjang, `"Cek Status"`, aksi navigasi checkout) dilindungi **anti-double tap** (guard boolean `_submitting` + `onPressed == null`, reset di `finally`).
- Semua test memakai `http.BaseClient` fake (pola `test/beranda_screen_test.dart` dan `test/metode_pembayaran_screen_test.dart`), **dilarang** memanggil API production.

## 1. Alur dari daftar menu, keranjang, sampai pembayaran

```
Tab MeeFood (MainScreen index 2)
  └─ Muat paralel: GET /reservasi (filter tiket aktif & paid), GET /menu, GET /meefood/orders
       ├─ [0 tiket aktif] Empty state ("Kamu belum punya tiket aktif" + tombol "Pesan ruangan" → tab Ruangan)
       └─ [≥ 1 tiket aktif] Auto-pilih tiket aktif terdekat → MeeFoodScreen (daftar menu + ikon Riwayat kanan atas)
            ├─ Ketuk banner tiket (jika >1 tiket aktif) → BottomSheet pilih tiket → ganti tiket (reset keranjang)
            ├─ Ketuk + / - pada kartu menu → perbarui keranjang lokal (qty 1..99)
            ├─ Ketuk ikon Riwayat (kanan atas) → RiwayatMeeFoodScreen
            │    ├─ Ketuk kartu pesanan → DetailPesananMeeFoodScreen
            │    └─ Ketuk aksi Bayar / QR (QRIS masih Menunggu Pembayaran & belum expired) → PembayaranMeeFoodScreen
            └─ Ketuk bar keranjang lengket ("Lihat Keranjang") → KeranjangMeeFoodScreen
                 ├─ Atur qty / hapus item, pilih metode ("QRIS" atau "Bayar di Kasir")
                 └─ Ketuk "Pesan Sekarang" → POST /meefood/orders (sekali kirim, TANPA auto-retry)
                      ├─ [201 QRIS] → bersihkan keranjang → PembayaranMeeFoodScreen (timer 10 menit, QR, debug copy URL QR, polling 5 dtk)
                      │    └─ Pembayaran berhasil / selesai → refresh riwayat & Beranda → kembali ke tab MeeFood
                      ├─ [201 Bayar di Kasir] → bersihkan keranjang → PembayaranMeeFoodScreen mode kasir (kode MF-..., instruksi bayar di kasir)
                      │    └─ Selesai → refresh riwayat & Beranda → kembali ke tab MeeFood
                      └─ [Gagal tidak pasti: timeout / 5xx / charge QRIS gagal]
                           └─ Muat ulang GET /meefood/orders, JANGAN kosongkan keranjang,
                              tampilkan info bahwa pesanan mungkin sudah tercatat & arahkan cek Riwayat sebelum memesan lagi
```

- **Guard login**: seluruh endpoint MeeFood memerlukan Bearer token aktif. Bila `ApiService.request` melempar `SessionRejectedException`, timer/polling dihentikan dan alur dikembalikan ke `LoginScreen` (kecuali `401 MIDTRANS_*`, yang tidak memicu refresh/retry/logout).
- **Tanpa auto-retry checkout**: `POST /meefood/orders` **tidak boleh** diulang otomatis saat timeout maupun error server (`5xx`).
- **Penanganan gagal yang hasilnya tidak pasti / charge QRIS gagal**: jika `POST /meefood/orders` gagal karena timeout, error server (`>= 500`, termasuk `502 MIDTRANS_CHARGE_FAILED`, `503 MIDTRANS_*`), atau `401 MIDTRANS_*`, aplikasi wajib memanggil ulang `GET /meefood/orders`, menampilkan pesan kepada user bahwa pesanan mungkin sudah tercatat dan menyarankan cek halaman **Riwayat** sebelum memesan lagi, serta **tidak mengosongkan keranjang otomatis**.
- **Reset keranjang**: keranjang hanya dikosongkan saat user mengganti tiket aktif atau setelah `POST /meefood/orders` sukses (`201`).

## 2. Susunan layar versi HP

### 2.1 Tab MeeFood — Daftar Menu (`screens/meefood/meefood_screen.dart`)
- **Header**: judul `"MeeFood"` + subjudul singkat di kiri; di kanan atas terdapat **ikon Riwayat Pesanan** (`Icons.receipt_long_outlined`, tooltip `"Riwayat pesanan"`, dengan titik/badge kecil jika ada pesanan `Menunggu Pembayaran`).
- **State loading**: placeholder abu-abu (`_GreyBox`).
- **State error**: kartu pesan error + tombol `"Coba lagi"`.
- **State tanpa tiket aktif (0 tiket memenuhi syarat)**: ilustrasi `tiket-gagal.png` (lebar 160), teks `"Kamu belum punya tiket aktif"`, subteks penjelas bahwa pemesanan MeeFood memerlukan tiket ruangan yang sudah dibayar dan belum berakhir, serta tombol `FilledButton` `"Pesan ruangan"` (berpindah ke `MainScreen` tab index `1`). Catatan: ikon riwayat di kanan atas tetap dapat diakses agar user tetap bisa melihat riwayat pesanan sebelumnya.
- **State siap (≥ 1 tiket aktif)**:
  - **Banner Tiket Aktif Terpilih**: kartu ringkas menampilkan nama ruangan (`ticket.room`), kursi/unit (`ticket.desk`), status (`Check-in` / `Belum check-in`), tanggal; jika ada >1 tiket aktif, tampilkan label `"Ganti"` / chevron yang membuka `showModalBottomSheet` daftar tiket aktif.
  - **Pencarian & Filter Kategori**: `TextField` cari nama menu + chip horizontal `"Semua"`, `"Makanan"`, `"Minuman"` (client-side).
  - **Daftar Menu**: dikelompokkan/ditampilkan dalam daftar kartu atau grid 2 kolom responsif (pastikan tidak overflow pada lebar 360px):
    - Foto menu diambil lewat helper proxy `urlGambarDrive(menu.foto)` (`GET /api/gambar/:fileId`), dengan `errorBuilder` ke URL langsung Drive atau placeholder ikon (`Icons.restaurant` untuk Makanan, `Icons.local_cafe` untuk Minuman).
    - Nama menu (maks 2 baris, ellipsis), badge kategori kecil, harga `formatRupiah(menu.harga)`.
    - Kontrol jumlah: tombol `"Tambah"` saat `qty == 0`, berubah menjadi stepper `- [qty] +` (batas `1..99`) saat `qty > 0`.
  - **Sticky Bottom Cart Bar** (muncul saat keranjang tidak kosong): menampilkan jumlah total item (`"3 item"`), total harga (`formatRupiah(subtotal)`), dan tombol `"Lihat Keranjang"` → `KeranjangMeeFoodScreen`.

### 2.2 Keranjang & Checkout (`screens/meefood/keranjang_meefood_screen.dart`)
- `Scaffold` dengan `AppBar(title: Text('Keranjang MeeFood'))`.
- **Kartu Tujuan Pengantaran**: menampilkan tiket aktif terpilih (nama ruangan & nomor meja/unit).
- **Kartu Daftar Item Keranjang**: daftar item terpilih dengan foto kecil, nama, harga satuan, kontrol `- qty +` (mengurangi hingga 0 menghapus item dari keranjang dengan aman, atau menampilkan state keranjang kosong + tombol `"Kembali ke Menu"`), dan subtotal per item.
- **Kartu Metode Pembayaran**: 2 pilihan kartu radio/selectable sesuai backend:
  1. `QRIS` — `"Scan QRIS menggunakan aplikasi pembayaran"`
  2. `Bayar di Kasir` — `"Lakukan pembayaran langsung di kasir"`
- **Kartu Ringkasan Pembayaran**: `Subtotal`, `Biaya lainnya` (`Rp 0`), `Total Bayar`, banner error backend (jika error tidak pasti — timeout / `5xx` / charge QRIS gagal — tampilkan pesan bahwa pesanan mungkin sudah tercatat + tombol pintasan `"Cek Riwayat"` sebelum memesan lagi, dan pertahankan isi keranjang), serta tombol `FilledButton` `"Pesan Sekarang"` (nonaktif jika keranjang kosong, metode belum dipilih, atau `_submitting == true` dengan teks `"Memproses..."`).
- Menekan `"Pesan Sekarang"` memanggil `POST /api/meefood/orders` **sekali tanpa auto-retry** → jika sukses (`201`), kosongkan keranjang dan navigasi ke `PembayaranMeeFoodScreen`.

### 2.3 Pembayaran MeeFood (`screens/meefood/pembayaran_meefood_screen.dart`)
Dua mode dalam satu layar berdasarkan `order.metodePembayaran`:

**Mode A — QRIS**
- **Kartu Timer (`CountdownPembayaran`)**: menampilkan `"Selesaikan pembayaran sebelum"` + kotak hitung mundur `MM : SS` (atau `HH : MM : SS`) dari `order.expiresAt` server (10 menit).
- **Kartu QRIS**:
  - Menampilkan `order.id` (`MF-...`), nama pemesan, meja, dan total `formatRupiah(order.total)`.
  - Render `qrUrl` via `Image.network` (dengan fallback `QrImageView(qrString)` bila gambar gagal) atau langsung `QrImageView(data: order.qrString)` jika `qrUrl` kosong.
  - **Tombol `"Salin URL QR"` hanya tampil di mode debug** (`showDebugQrCopy ?? kDebugMode`, ketika `qrUrl` tidak kosong). Di mode release tombol ini disembunyikan.
  - **Tidak ada** tombol `"Buka Pembayaran"` (`url_launcher` tidak dipakai).
  - Saat timer habis (`secondsLeft <= 0`) tanpa pembayaran berhasil: ubah tampilan menjadi status kedaluwarsa (`"Pesanan Kadaluwarsa"`, ikon timer habis, ajakan pesan kembali) dan panggil `GET /api/pembayaran/:midtransOrderId/status` / refresh `GET /api/meefood/orders`. **Jangan memanggil `POST /pembayaran/:id/cancel`** (lihat bagian Aturan Bisnis & Backend).
- **Tombol `"Cek Status Pembayaran"`** (anti-double tap) + **Polling otomatis 5 detik** ke `GET /api/pembayaran/:midtransOrderId/status` selama `paymentStatus == 'menunggu_pembayaran'`.
- **Lifecycle (`WidgetsBindingObserver`)**: timer & polling berhenti pada `dispose()` dan saat aplikasi masuk background (`paused`/`hidden`/`inactive`/`detached`), lalu saat `initState()` atau `AppLifecycleState.resumed` langsung memeriksa `GET /api/pembayaran/:midtransOrderId/status` dan menyinkronkan modal status (`berhasil`, `menunggu_pembayaran`, `kadaluwarsa`, `dibatalkan`, `gagal`, `error`).
- Saat modal `"Pembayaran Berhasil"` ditutup (`"Selesai"`): bersihkan keranjang, refresh riwayat MeeFood dan Beranda (tahap 8f), lalu kembali ke root tab MeeFood.

**Mode B — Bayar di Kasir**
- Menampilkan kartu konfirmasi dengan ikon kasir/struk, kode pesanan (`MF-...`), nama pemesan, meja/ruangan, total bayar, `StatusBadge('Menunggu Pembayaran')`, dan instruksi `"Silakan lakukan pembayaran langsung di kasir. Status pesanan akan diperbarui setelah dikonfirmasi kasir."`.
- Tidak memakai timer maupun polling otomatis (karena `expiresAt == null` dan konfirmasi dilakukan manual oleh admin di kasir).
- Tombol `"Lihat Riwayat Pesanan"` dan `"Selesai"`.

### 2.4 Riwayat Pesanan MeeFood (`screens/meefood/riwayat_meefood_screen.dart`)
- Dibuka dari ikon di kanan atas `MeeFoodScreen` via `Navigator.push`.
- `AppBar(title: Text('Riwayat MeeFood'))`.
- `RefreshIndicator` → memanggil ulang `GET /api/meefood/orders`.
- **Filter & Pencarian**:
  - `TextField`: cari berdasarkan kode pesanan (`MF-...`), nama pemesan, atau nomor meja/ruangan.
  - Chip filter status: `"Semua Status"`, `"Menunggu Pembayaran"`, `"Selesai"`, `"Kadaluwarsa"`, `"Gagal"` (ditambah `"Reset"` jika filter aktif).
- **Daftar Kartu Pesanan** (bukan tabel web, aman di lebar 360px):
  - Baris atas: kode pesanan (`MF-...`) + `StatusBadge` status pesanan (`variant: 'order'`).
  - Baris tengah: tanggal pesanan, metode pembayaran (`QRIS` / `Bayar di Kasir`), meja/ruangan.
  - Ringkasan menu: tampilkan maksimal 2 item pertama (`Nasi Goreng (2x)`), jika lebih tampilkan `"+N menu lainnya"`.
  - Baris bawah: total `formatRupiah(order.total)`, tombol `"Detail"` (membuka `DetailPesananMeeFoodScreen`), dan bila pesanan `QRIS` masih `Menunggu Pembayaran` serta belum lewat `expiresAt`, tombol `"Bayar"` / ikon QR untuk membuka kembali `PembayaranMeeFoodScreen`.
- **Empty state**: salin `meefood-kosong.png` dari `..\Projek-Akhir-PBP\frontend\src\assets\img\meefood-kosong.png` ke `mobile\assets\images\meefood-kosong.png` dan daftarkan di `pubspec.yaml` pada tahap 8e; jika belum punya pesanan sama sekali, tampilkan `meefood-kosong.png` + `"Kamu belum punya pesanan"` (fallback ikon jika gambar gagal dimuat); jika hasil filter kosong, tampilkan `"Pesanan tidak ditemukan"` + `"Reset filter"`.

### 2.5 Detail Pesanan MeeFood (`screens/meefood/detail_pesanan_meefood_screen.dart`)
- Menampilkan informasi lengkap satu `MeeFoodOrder` (adaptasi `OrderDetailModal` web ke layar penuh ramah HP):
  - Kode Pesanan (`id`), `StatusBadge`, Kode Transaksi (`transactionCode` / `midtransOrderId`), Nama Pemesan, Nomor Meja/Ruangan, Tanggal Pesanan, Metode Pembayaran, Total Pembayaran.
  - Kartu **Rincian MeeFood**: daftar semua item (`nama`, `jumlah x formatRupiah(harga)`, subtotal item `harga * jumlah`).
  - Tombol bawah (kondisional): jika metode `QRIS` dan masih `Menunggu Pembayaran` dan belum lewat `expiresAt`, tampilkan `FilledButton` `"Lanjutkan Pembayaran"` → `PembayaranMeeFoodScreen`; jika `Bayar di Kasir` masih menunggu pembayaran, tampilkan info pengingat bayar di kasir.

## 3. Endpoint, request, response, dan kode error

Semua endpoint membutuhkan header `Authorization: Bearer <accessToken>` kecuali `/api/gambar/:fileId` (publik). Seluruh error berformat `{ "message": "...", "code"?: "..." }`.

| Endpoint | Auth | Request | Response (`data`) | Kode error |
|---|---|---|---|---|
| `GET /api/menu` | Bearer | — | Array `[{id, name, category, price, photo_url, status}]` (hanya `status = 'tersedia'`) | `401` |
| `GET /api/reservasi` | Bearer | — | Array booking user (dipakai menyaring tiket aktif & terbayar) | `401` |
| `GET /api/meefood/orders` | Bearer | — | Array `[{id, pesananId, transaksiId, transactionCode, midtransOrderId, namaPemesan, email, meja, items:[{nama,jumlah,harga}], total, metodePembayaran, status, paymentStatus, createdAt, expiresAt, qrUrl, qrString, deeplink, redirectUrl, actions}]` | `401` |
| `POST /api/meefood/orders` | Bearer | `{bookingId, metodePembayaran, items:[{menuId, jumlah}]}` (`201`) | `{id, pesananId, bookingId, transaksiId, transactionCode, midtransOrderId, namaPemesan, meja, items:[{menuId,nama,harga,jumlah}], total, metodePembayaran, status, paymentStatus, createdAt, expiresAt, qrUrl, qrString, deeplink, redirectUrl, actions}` | `400 VALIDATION_ERROR` / `PAYMENT_METHOD_INACTIVE` / `TICKET_NOT_ACTIVE` / `PAYMENT_NOT_PAID` / `TICKET_EXPIRED` / `P0001`, `401` (`MIDTRANS_*` jangan refresh/logout), `403 FORBIDDEN`, `404 NOT_FOUND`, `500 PRICE_INVALID`, `502 MIDTRANS_CHARGE_FAILED`, `503 MIDTRANS_NOT_CONFIGURED` / `MIDTRANS_ENV_MISMATCH` |
| `GET /api/pembayaran/:midtransOrderId/status` | Bearer | — | `{midtransOrderId, paymentStatus, grossAmount, expiresAt, bookingId, ticketActive}` (`bookingId` bernilai `null` untuk transaksi MeeFood) | `400 VALIDATION_ERROR`, `401` (`MIDTRANS_*`), `403 FORBIDDEN`, `404 NOT_FOUND`, `502 MIDTRANS_STATUS_FAILED` |
| `GET /api/gambar/:fileId` | publik | — | Binary file gambar (`image/*`) | `404 NOT_FOUND` |

Catatan bentuk data:
- `category` pada `/api/menu` bernilai `'makanan'` atau `'minuman'`; di UI dipetakan ke `'Makanan'` dan `'Minuman'`.
- `metodePembayaran` pada request `POST /api/meefood/orders` diisi `'QRIS'` atau `'Bayar di Kasir'` (backend mengecek `=== 'qris'` atau `.includes('kasir') || === 'cash'`).
- `items` pada `POST /api/meefood/orders` menyertakan `menuId`, sedangkan `items` pada `GET /api/meefood/orders` hanya berisi `{nama, jumlah, harga}` (tanpa `menuId`). Model mobile harus membuat `menuId` opsional.
- `status` dari `GET /api/meefood/orders` bisa mengirim `'Kedaluwarsa'`, sedangkan helper tampilan memakai `'Kadaluwarsa'`. Gunakan `paymentStatus` sebagai sumber utama status (`berhasil` → `'Selesai'`, `menunggu_pembayaran` → `'Menunggu Pembayaran'`, `kadaluwarsa` → `'Kadaluwarsa'`, `dibatalkan` → `'Dibatalkan'`, `gagal` → `'Gagal'`).

## 4. Aturan bisnis

- **Syarat boleh memesan (`isTiketAktifMeeFood`)**:
  - User wajib memiliki minimal satu booking dari `GET /api/reservasi` yang memenuhi:
    1. `ticketStatus` adalah `'check_in'` **atau** `'belum_check_in'` (tiket yang sudah dibayar boleh memesan sebelum jam mulai `startAt`).
    2. `paymentStatus == 'berhasil'`.
    3. Waktu sekarang `< endAt` (tiket belum kedaluwarsa).
  - Aturan ini diverifikasi ulang di backend (`buatPesananMeefoodUser`) dan database trigger (`trg_pesanan_meefood_guard.sql`).
  - Identitas pemesan (`namaPemesan`) dan nomor meja/ruangan (`meja = booking.nomor_unit`) otomatis diambil backend dari profil pengguna & booking terkait — mobile **tidak** perlu mengirim atau meminta input nama/meja secara manual.
- **Stok / Ketersediaan menu**:
  - Tidak ada angka stok numerik; ketersediaan menu hanya status biner `'tersedia'` atau `'habis'`.
  - `GET /api/menu` sudah menyaring hanya menu `'tersedia'`. Saat checkout `POST /api/meefood/orders`, backend mengagregasi qty duplikat per `menuId`, memastikan setiap menu masih berstatus `'tersedia'`, dan membatasi qty integer `1..99` per item.
  - Di mobile, stepper per item dibatasi `1..99`; jika backend mengembalikan `400` `"Menu tidak tersedia: ..."`, tampilkan pesan error dan muat ulang daftar menu (`GET /api/menu`).
- **Harga**:
  - `subtotal = sum(round(harga) * jumlah)`, biaya lainnya `0`.
  - Total resmi dihitung di backend berdasarkan harga terkini pada tabel `menu` (disimpan sebagai `price_snapshot` di `item_pesanan_meefood`).
- **Batas bayar**:
  - **QRIS**: **10 menit** (`MEEFOOD_EXPIRY_MINUTES = 10`), mengikuti `expiresAt` dari respons `POST /api/meefood/orders`. Jika melewati `expiresAt` tanpa pembayaran berhasil, backend menandai transaksi menjadi `'kadaluwarsa'` secara *lazy* saat `GET /api/meefood/orders` atau `GET /api/pembayaran/:midtransOrderId/status`.
  - **Bayar di Kasir**: **tidak ada batas waktu** (`expiresAt = null`), tetap berstatus `'menunggu_pembayaran'` sampai dikonfirmasi manual oleh admin di kasir.
- **Keamanan & error**:
  - `401` dengan `code` diawali `MIDTRANS_` **tidak** memicu refresh token, retry, atau logout (`ApiService.request` sudah menanganinya sejak tahap 7e).
  - `POST /meefood/orders` **tidak pernah diulang otomatis** saat timeout atau error server (`5xx`).
  - Bila hasil `POST /meefood/orders` tidak pasti (timeout, `>= 500`, `MIDTRANS_CHARGE_FAILED`, `MIDTRANS_*`), aplikasi memuat ulang riwayat (`GET /meefood/orders`), memberi tahu user bahwa pesanan mungkin sudah tercatat agar mengecek Riwayat sebelum memesan ulang, dan **tidak** mengosongkan keranjang secara otomatis.

## 5. Riwayat pesanan MeeFood (ikon di kanan atas)

- Di layar tab `MeeFoodScreen`, sudut kanan atas menampilkan tombol ikon Riwayat (`Icons.receipt_long_outlined`).
- Mengetuk ikon tersebut membuka `RiwayatMeeFoodScreen` yang memuat `GET /api/meefood/orders` (bisa diakses walaupun user saat ini tidak punya tiket aktif).
- Fitur di `RiwayatMeeFoodScreen`:
  - Pull-to-refresh untuk menyegarkan status terbaru (termasuk sinkronisasi otomatis pesanan QRIS yang melewati `expiresAt` menjadi `'Kadaluwarsa'`).
  - Pencarian real-time (`id`, `namaPemesan`, `meja`) dan filter chip status (`Semua Status`, `Menunggu Pembayaran`, `Selesai`, `Kadaluwarsa`, `Gagal`) + tombol reset filter.
  - Kartu pesanan ramah layar 360px dengan tombol buka **Detail Pesanan** dan pintasan **Lihat QR / Bayar** khusus pesanan `QRIS` yang masih `Menunggu Pembayaran` dan belum lewat `expiresAt`.

## 6. Bagian pembayaran yang bisa dipakai ulang dari Ruangan

Untuk menghindari duplikasi logika dari `MetodePembayaranScreen` (tahap 7e), komponen berikut diekstrak ke folder bersama (mis. `lib/widgets/pembayaran/` atau `lib/utils/pembayaran_polling.dart`) dan dipakai bersama oleh Ruangan & MeeFood:

1. **Sudah siap dipakai ulang langsung**:
   - `ApiService.request`: sudah menangani Bearer token, single-flight refresh, `SessionRejectedException`, dan bypass refresh/logout untuk `401 MIDTRANS_*`.
   - `formatRupiah`, `formatTanggal`, `qr_flutter` (`QrImageView`).
   - `StatusBadge`: tambahkan varian `'order'` (atau pastikan pemetaan `'Menunggu Pembayaran'`, `'Selesai'`, `'Kadaluwarsa'`, `'Kedaluwarsa'`, `'Gagal'`, `'Dibatalkan'` sesuai `Badges.jsx`).
2. **Diekstrak dari `MetodePembayaranScreen` untuk dipakai ulang di MeeFood**:
   - `CountdownPembayaran`: widget kotak timer (`HH : MM : SS` atau `MM : SS`) berbasis `expiresAt` server dengan `nowProvider` untuk test deterministik dan callback `onExpire`.
   - `QrisPaymentBox`: tampilan kode QR (`Image.network(qrUrl)` fallback `QrImageView(qrString)` fallback placeholder) + tombol **"Salin URL QR"** khusus mode debug (`showDebugQrCopy ?? kDebugMode`).
   - `PaymentStatusOverlay`: modal status seragam (`loading`, `paid`, `pending`, `expired`, `cancelled`, `failed`, `error`, `nomethod`).
   - Helper/controller polling status 5 detik + `WidgetsBindingObserver` (berhenti di `dispose()` & saat background, cek ulang ke `GET /pembayaran/:midtransOrderId/status` saat `initState` / `AppLifecycleState.resumed`).
3. **Yang tetap terpisah antara Ruangan dan MeeFood**:
   - Ruangan: 2 langkah (`POST /reservasi` → `POST /pembayaran/charge`), metode Bank VA + QRIS, batas bayar 15 menit, memanggil `POST /pembayaran/:midtransOrderId/cancel` saat timer habis.
   - MeeFood: 1 langkah (`POST /meefood/orders`), metode `QRIS` + `Bayar di Kasir` (tanpa Bank VA), batas bayar QRIS 10 menit (tanpa batas untuk kasir), **tidak** memanggil `/cancel` saat timer habis.

## 7. Tahapan pengerjaan yang kecil-kecil

- **8a** — Model & Provider MeeFood: `MenuItem`, `MeeFoodTicket`, `MeeFoodOrder`, `MeeFoodOrderItem` (`models/meefood.dart`), helper URL gambar Drive (`urlGambarDrive` di `utils/format.dart` atau `utils/url_gambar.dart`), `MeeFoodProvider` (`providers/meefood_provider.dart`: muat tiket aktif, menu, riwayat, state keranjang `add`/`increase`/`decrease`/`clear`/`resetOnTicketChange`) + unit test dengan `http.BaseClient` fake.
- **8b** — Layar Daftar Menu (`MeeFoodScreen`): header + ikon riwayat kanan atas, banner + pemilih tiket aktif, empty state tanpa tiket aktif (`tiket-gagal.png` + `"Pesan ruangan"`), search & filter kategori (`Semua`, `Makanan`, `Minuman`), kartu menu dengan foto proxy & kontrol qty, sticky bottom cart bar, pasang ke `MainScreen` tab 2 + widget test 360px.
- **8c** — Layar Keranjang & Checkout (`KeranjangMeeFoodScreen`): daftar item keranjang, ubah qty/hapus, pilihan metode (`QRIS` / `Bayar di Kasir`), ringkasan harga, `POST /meefood/orders` (tanpa auto-retry), anti-double tap, reload riwayat + pesan cek Riwayat + pertahankan keranjang saat timeout/`5xx`/charge QRIS gagal, serta penanganan error validasi (`TICKET_EXPIRED`, `Menu tidak tersedia`, dll.) + test dengan fake client.
- **8d** — Ekstraksi Komponen Pembayaran Bersama & `PembayaranMeeFoodScreen`: ekstrak `CountdownPembayaran`, `QrisPaymentBox`, `PaymentStatusOverlay`, serta polling lifecycle dari `MetodePembayaranScreen` **tanpa mengubah tampilan maupun perilaku fitur Ruangan sedikit pun** (pastikan seluruh test Ruangan 7e tetap lolos tanpa perubahan perilaku), lalu bangun `PembayaranMeeFoodScreen` mode QRIS (timer 10 mnt, debug QR copy, polling 5 dtk, lifecycle resume, tanpa `/cancel`) dan mode Bayar di Kasir + test.
- **8e** — Riwayat & Detail Pesanan (`RiwayatMeeFoodScreen` + `DetailPesananMeeFoodScreen`): salin aset `meefood-kosong.png` + daftar di `pubspec.yaml`, sambungkan ikon kanan atas di `MeeFoodScreen`, filter & search riwayat, buka detail rincian item, buka ulang QRIS yang masih `Menunggu Pembayaran` + test.
- **8f** — Integrasi Akhir: refresh Beranda (`BerandaProvider.load()`) dan riwayat MeeFood setelah pesanan/pembayaran MeeFood selesai, cek ulang seluruh alur di `MainScreen`, pastikan `flutter analyze` (`No issues found!`) dan `flutter test` seluruh test suite lolos.

Setiap tahap: `flutter analyze` dan `flutter test` wajib lolos sebelum lanjut ke tahap berikutnya.

## Laporan perubahan backend

**Tidak ada perubahan backend yang diperlukan** untuk fitur MeeFood mobile. Seluruh endpoint user (`/api/menu`, `/api/reservasi`, `/api/meefood/orders`, `/api/pembayaran/:midtransOrderId/status`, `/api/gambar/:fileId`) tersedia dan kompatibel dengan Bearer token mobile.

Catatan perilaku backend (bukan perubahan wajib, cukup ditangani di mobile):
1. `POST /api/pembayaran/:midtransOrderId/cancel` menghapus record berdasarkan `booking_id` untuk reservasi ruangan; MeeFood **tidak** boleh memanggil `/cancel` saat QRIS kedaluwarsa karena backend otomatis menandai kedaluwarsa saat `GET /meefood/orders` atau `GET /pembayaran/:midtransOrderId/status`.
2. Tabel `menu` tidak memiliki kolom angka stok; ketersediaan hanya `'tersedia'` atau `'habis'` (`GET /api/menu` memfilter `'tersedia'`, `POST /api/meefood/orders` memvalidasi ulang dan membatasi `jumlah` `1..99`).
3. `GET /api/meefood/orders` mengembalikan ejaan `status: "Kedaluwarsa"` dan item tanpa `menuId`, sedangkan `GET /api/pembayaran/:midtransOrderId/status` mengembalikan `bookingId: null` untuk transaksi MeeFood.
4. Pada `POST /api/meefood/orders` dengan metode `QRIS`, order dan transaksi sudah di-commit sebelum panggilan `chargeMidtrans`; jika Midtrans gagal (`502`/`503`/`401 MIDTRANS_*`), belum ada endpoint retry charge khusus MeeFood sehingga user perlu membuat pesanan baru.
