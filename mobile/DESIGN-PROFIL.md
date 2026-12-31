# DESIGN-PROFIL.md

## Tujuan
- Menambah fitur **Profil** (gabungan Profil + Pengaturan web) dan **Riwayat Transaksi** pada mobile Flutter.
- Mengikuti pola existing: `ApiService.request(...)` (auto refresh 401), `AuthProvider`, `AppTheme`/`StatusBadge`, screen/provider terpisah, widget test.
- Tidak mengubah backend / repo web (`Projek-Akhir-PBP` read-only).

## Keputusan (sudah ditetapkan)
- **Profil dan Pengaturan digabung** jadi satu di tab Profil. Tidak ada fitur Pengaturan yang hilang.
- **Riwayat Transaksi** dibuka hanya dari tombol **Lihat semua** transaksi di Beranda dan aksi cepat **Riwayat** di Beranda (tidak ada menu Riwayat Transaksi di tab Profil).
- Tabel web Riwayat Transaksi diubah jadi **kartu** dengan filter: **Semua, Tiket, MeeFood**.
- Aksi **Lihat Pesanan** memakai halaman detail yang sudah ada: `DetailTiketScreen` (tiket/booking) dan `DetailPesananMeeFoodScreen` (MeeFood).
- FAQ/Kontak web dibaca sebagai referensi konten Pusat Bantuan; form Kontak web **tanpa backend** (simulasi frontend) sehingga mobile tidak boleh bergantung pada endpoint kirim pesan.

## Referensi Web (read-only)
- `frontend/src/pages/user/Profil.jsx` — lihat/edit profil, upload foto, validasi, `PUT /auth/profile`.
- `frontend/src/pages/user/Pengaturan.jsx` — ubah password, ubah email (OTP 2 langkah), pusat bantuan, logout, hapus akun.
- `frontend/src/pages/user/RiwayatTransaksi.jsx` — ringkasan, filter, tabel, modal detail, `GET /transaksi/saya`.
- `frontend/src/pages/public/Faq.jsx` — konten FAQ statis (10 item) + CTA kontak.
- `frontend/src/pages/public/Kontak.jsx` — info kontak statis + form simulasi (tanpa backend).
- Route: `/user/profil`, `/user/pengaturan`, `/user/riwayat-transaksi`, `/kontak` (`main.jsx`); footer juga menautkan `/faq`.

## Alur

### A. Tab Profil (gabungan Profil + Pengaturan)
1. User buka tab **Profil** (index 4, `MainScreen`).
2. Screen load profil via `GET /auth/me` (atau pakai data `AuthProvider` lalu refresh dari `/auth/me`).
3. Tampilkan header profil (foto/nama/email/telepon/tanggal bergabung) + aksi **Edit Profil**.
4. Edit profil: ubah nama/telepon/foto (kamera/galeri), validasi lokal, submit `PUT /auth/profile` (multipart `name`, `phone`, optional `foto`). Sukses: update state lokal + `AuthProvider`/storage user (`refreshSession`/set user).
5. Section **Keamanan Akun**:
   - **Ubah Password**: modal/sheet form old/new/confirm -> `POST /auth/change-password`. Error field/code ditampilkan inline.
   - **Ubah Email**: step 1 kirim OTP (`POST /auth/request-email-change`) -> step 2 konfirmasi OTP (`POST /auth/confirm-email-change`). Sukses: simpan token/user baru, update email tampil.
   - **Lupa password lama?**: buka alur reset password existing app (jika belum ada, tahap terpisah; lihat Gap).
6. Section **Bantuan**:
   - **Pusat Bantuan**: layar/modal berisi panduan singkat (konten setara modal Pengaturan web) + info kontak (email `supportmeethink@gmail.com`, jam operasional Senin-Jumat 08.00-17.00 WIB, alamat/WA dari Kontak web) + aksi buka email/WA. Konten FAQ dapat ditampilkan sebagai daftar expandable (reuse pola FAQ web) tanpa backend.
7. Section **Tindakan Akun**:
   - **Logout**: konfirmasi -> `ApiService.logoutFromBackend()` + clear session -> kembali ke `LoginScreen` (pakai pola existing `_confirmLogout`/session rejected).
   - **Hapus Akun**: konfirmasi berbahaya (teks/judul jelas akun akan dihapus) -> `DELETE /auth/account` -> clear secure storage + logout lokal -> `LoginScreen`.
8. Riwayat Transaksi **tidak** ditempatkan di tab Profil; aksesnya hanya dari Beranda (**Lihat semua** & aksi cepat **Riwayat**).

### B. Riwayat Transaksi
1. Dibuka hanya dari: Beranda "Lihat semua" dan Beranda aksi cepat "Riwayat".
2. Load `GET /transaksi/saya`.
3. Tampilkan ringkasan (Total, Berhasil, Menunggu Pembayaran) + filter chip/tab **Semua | Tiket | MeeFood** (+ opsional search/status sesuai ruang UI; minimal filter yang diminta wajib).
4. List kartu transaksi (bukan tabel): kode transaksi, jenis badge, tanggal, metode, total, status badge, aksi **Lihat Pesanan**.
5. **Lihat Pesanan**:
   - Jenis `Booking Ruangan` (filter label Tiket): buka `DetailTiketScreen(bookingId: ...)`.
   - Jenis `Mee Food`: buka `DetailPesananMeeFoodScreen(order: ...)`.
6. Karena payload transaksi tidak membawa `bookingId`/objek `MeeFoodOrder` lengkap, lakukan resolve lokal tanpa backend baru:
   - Tiket: ambil detail booking by booking code. Opsi aman tanpa endpoint baru: `GET /reservasi` lalu cocokkan `bookingCode == kodeSumber/kode booking`; jika perlu data penuh panggil `fetchDetail(id)` (sudah ada di `TiketProvider`/flow 9d).
   - MeeFood: `GET /meefood/orders` lalu cocokkan `id/orderCode == kodeSumber/kode pesanan`; hasilnya sudah `MeeFoodOrder` penuh untuk `DetailPesananMeeFoodScreen`. (Endpoint ini dipakai `MeeFoodProvider.loadHistory()` existing; **bukan** `/meefood/pesanan/saya`.)
   - Jika data tidak ditemukan: tampilkan pesan error/snackbar dan beri aksi refresh.

### C. Beranda wiring
- `onRiwayat` aksi cepat dan tombol `Lihat semua` transaksi: navigasi ke `RiwayatTransaksiScreen` (bukan `onComingSoon` / bukan riwayat MeeFood saja).
- Tetap pertahankan perilaku existing lain (MeeFood quick action, tiket utama, dll).

## Susunan Layar / Komponen UI

### 1) `ProfilScreen` (tab Profil, gabungan)
- App/header section: judul "Profil Saya" + subteks.
- Card profil: avatar (foto/url drive / placeholder icon), nama, email read-only, telepon, tanggal bergabung, tombol "Edit Profil".
- Mode edit (inline/form seperti web): field nama, telepon, email read-only + catatan "Email hanya dapat diubah di Pengaturan" (dipindah ke section ubah email), tombol Ganti Foto/Batalkan foto, Simpan/Batal.
- Section "Pengaturan Akun" / groups (fitur Pengaturan tidak hilang):
  - Keamanan Akun: Ubah Password, Ubah Email.
  - Bantuan: Pusat Bantuan.
  - Tindakan Akun: Logout, Hapus Akun.
- Loading/error/retry state.

### 2) Modal/sheet Pengaturan (di dalam flow Profil)
- **Ubah Password**: old/new/confirm, toggle visibility, submit/loading, success/error. Tombol "Lupa password lama?".
- **Ubah Email**: step request (email saat ini + email baru, kirim OTP) dan step confirm (OTP 6 digit, kirim ulang, konfirmasi).
- **Pusat Bantuan**: konten statis bantuan + kontak (mailto/telp/WA link). Tidak ada submit form ke backend.
- **Konfirmasi Logout** / **Konfirmasi Hapus Akun**: dialog konfirmasi (hapus akun bernuansa bahaya, menjelaskan akun/data akses akan dihapus dan tindakan tidak bisa dibatalkan).

### 3) `RiwayatTransaksiScreen`
- Header: "Riwayat Transaksi" + subteks.
- Ringkasan 3 kartu: Total Transaksi, Transaksi Berhasil, Menunggu Pembayaran.
- Filter bar: search kode transaksi (opsional, ada di web) + filter chip/tab **Semua/Tiket/MeeFood** (+ status/metode jika muat; minimal required terpenuhi). Default Semua.
- List kartu (mobile): tiap kartu menampilkan kode, badge jenis, tanggal, metode, total, badge status, tombol/link **Lihat Pesanan**.
- Empty state, loading, error + retry.

### 4) Reuse layar detail existing
- `DetailTiketScreen` (`lib/screens/tiket/detail_tiket_screen.dart`) untuk transaksi Tiket/Booking Ruangan.
- `DetailPesananMeeFoodScreen` (`lib/screens/meefood/detail_pesanan_meefood_screen.dart`) untuk transaksi MeeFood.

## Endpoint & Kode Error

| Fitur | Method/Endpoint | Body/Param | Respons dipakai | Kode/error penting |
|---|---|---|---|---|
| Muat profil | `GET /auth/me` | - | `user{id,name,email,phone,profilePicture/photo_url,joinedAt/created_at,role}` | 401 -> refresh/session rejected (handled `ApiService`) |
| Update profil | `PUT /auth/profile` (multipart) | `name`, `phone`, optional file `foto` | `message`, `user` | 400 `VALIDATION_ERROR` (nama/telepon/foto invalid), 401, 404 `NOT_FOUND`; upload foto gagal -> 500 `UPLOAD_FAILED` |
| Ubah password | `POST /auth/change-password` | `{oldPassword,newPassword,confirmPassword}` | `message` | 400 `VALIDATION_ERROR`, 401 `WRONG_PASSWORD`, 400 `GOOGLE_ACCOUNT` |
| Request ubah email | `POST /auth/request-email-change` | `{newEmail}` | `message` | 400 `VALIDATION_ERROR`, 409 `EMAIL_TAKEN`, 429/limit kirim ulang (jika ada `OTP_*`/rate-limit), 400 `GOOGLE_ACCOUNT` tidak berlaku khusus (cek service), 404 `NOT_FOUND` |
| Konfirmasi ubah email | `POST /auth/confirm-email-change` | `{otp}` | `message`, `email`, `user`, `accessToken` (+ refresh cookie baru) | 400 `INVALID_OTP`, 400 `OTP_EXPIRED`, 400 `OTP_NOT_FOUND`, 409 `EMAIL_TAKEN`, 400 `VALIDATION_ERROR` |
| Logout | `POST /auth/logout` | bearer/cookie | `message` | gagal jaringan diabaikan aman (sudah ada pola), tetap clear session lokal |
| Hapus akun | `DELETE /auth/account` | - | `message` | 404 `NOT_FOUND`, 401; setelah sukses wajib clear session lokal |
| Riwayat transaksi | `GET /transaksi/saya` | - | `data[]` transaksi | 401 handled; error umum tampil retry |
| Resolve detail tiket | `GET /reservasi` (+ opsional `GET /reservasi/:id`) | - / `:id` | booking list/detail | 404/403/401; data tidak cocok -> UI error |
| Resolve detail MeeFood | `GET /meefood/orders` | - | order list (`{data:[...]}`) | 401; data tidak cocok -> UI error. Endpoint existing yang dipakai app (`MeeFoodProvider`); bukan `/meefood/pesanan/saya`. |

### Catatan mapping data transaksi (`GET /transaksi/saya`)
- Field: `id`(kode transaksi), `tanggal`, `jenis` (`Booking Ruangan` | `Mee Food`), `metode`, `status` (`Menunggu Pembayaran`|`Berhasil`|`Kedaluwarsa`|`Gagal`|`Dibatalkan`), `total`, `kodeSumber`, `booking{kode,ruangan,tanggalPenggunaan,mulai,selesai,durasi}`, `pesanan{kode,meja,items[{nama,jumlah,harga}]}`.
- Filter mobile: **Semua** = semua; **Tiket** = `jenis == Booking Ruangan`; **MeeFood** = `jenis == Mee Food`.

## Perilaku Sesi & Keamanan (wajib ditangani mobile)

- **Ganti password (`POST /auth/change-password`)**: backend hanya mengubah password dan mengembalikan `message`; **tidak** mengeluarkan access token baru dan **tidak** merotasi/menghapus refresh cookie. Sesi mobile tetap valid; jangan logout/clear storage setelah sukses.
- **Ganti email konfirmasi (`POST /auth/confirm-email-change`)**: backend memanggil `buatSession()` sehingga mengembalikan `accessToken` baru dan menyetel refresh cookie baru. Mobile **wajib** menyimpan access token baru + refresh token dari `Set-Cookie` (jika ada) + update user di secure storage/state; kalau tidak, sesi bisa tidak sinkron.
- **Hapus akun (`DELETE /auth/account`)**: backend menghapus akun dan menghapus refresh cookie. Mobile wajib: tampilkan konfirmasi jelas/berbahaya sebelum request; setelah sukses (atau setelah sesi dianggap sudah berakhir karena akun terhapus) **bersihkan secure storage** (`access/refresh/user`) dan arahkan ke Login.
- **401 `WRONG_PASSWORD` pada ganti password**: ini error kredensial input, bukan sesi expired. `ApiService.request()` saat ini me-refresh/logout pada 401; implementasi Profil **tidak boleh** memicu refresh/logout untuk kasus ini. Tangani dengan guard khusus (mis. jangan treat 401 dengan code `WRONG_PASSWORD` sebagai session-expired) dan tampilkan error inline.
- **Hapus akun / aksi sensitif lain yang dibalas 401**: jangan auto-refresh/logout kecuali memang sesi benar-benar invalid. Untuk aksi yang butuh kredensial lokal (jika nanti ditambah), perlakukan 401 kredensial-salah sebagai error form, bukan session rejection. Default aman: endpoint akun/profil yang mengembalikan 401 dengan code auth-input (`WRONG_PASSWORD`) tidak boleh membersihkan sesi.
- **Logout**: tetap best-effort ke backend lalu clear secure storage lokal.

## Upload Foto Profil (mobile)

- **Picker**: package `image_picker` (kamera/galeri). Implementasi UI tahap 2; kontrak service disiapkan tahap 1.
- **Validasi lokal sebelum upload**: hanya image; ukuran file asli maks **5 MB** (selaras backend). Format input yang diterima: JPG/JPEG, PNG, WEBP, GIF, AVIF, TIFF/HEIC sesuai dukungan picker/device; payload akhir yang dikirim diperkecil dan dinormalisasi.
- **Kompresi/resize sebelum dikirim**: package `image` (pure Dart) untuk decode/resize/encode. Target: sisi terpanjang maks **1024 px**, kualitas JPEG **82** (atau WEBP jika dipilih), kirim sebagai file `foto` dengan nama/tipe yang sesuai (`image/jpeg`/`image/webp`). Jika hasil masih > 5 MB, turunkan kualitas/ukuran sampai lolos batas.
- **Transport**: multipart `PUT /auth/profile` field `name`, `phone`, file `foto` (opsional). Jangan kirim JSON untuk request yang berisi file.
- **Catatan**: backend menyimpan sebagai WebP; mobile tetap boleh mengirim JPEG/WEBP hasil kompresi.

## Komponen yang Dipakai Ulang
- `ApiService.request/logoutFromBackend/refresh` (`lib/services/api_service.dart`) untuk semua endpoint auth/transaksi.
- `AuthProvider` (`lib/providers/auth_provider.dart`) untuk session/user/logout; perlu kemampuan refresh user profil setelah edit/email.
- `MainScreen` (`lib/screens/main_screen.dart`) untuk tab Profil, navigasi ke Riwayat, dan wiring Beranda callback.
- `BerandaScreen` (`lib/screens/beranda/beranda_screen.dart`) + `AksiCepat`/`KartuTransaksi` untuk entry "Lihat semua"/Riwayat.
- `StatusBadge` + pola badge/warna (`lib/screens/beranda/widgets/*`, `AppTheme`) untuk status transaksi/tiket.
- `DetailTiketScreen` (`lib/screens/tiket/detail_tiket_screen.dart`) untuk "Lihat Pesanan" tiket.
- `DetailPesananMeeFoodScreen` (`lib/screens/meefood/detail_pesanan_meefood_screen.dart`) untuk "Lihat Pesanan" MeeFood.
- Provider/pola list loading-error-retry existing (`TiketProvider`/`MeeFoodProvider` style) untuk Riwayat Transaksi.
- Util format tanggal/rupiah (`lib/utils/format.dart`).

## Gap / Catatan (tanpa perubahan backend)
- **Tidak ada endpoint backend baru yang dibutuhkan** untuk fitur inti.
- "Lihat Pesanan" dari Riwayat Transaksi butuh resolve ID/objek karena `/transaksi/saya` tidak memberi `bookingId` dan tidak memberi object `MeeFoodOrder` lengkap; solusinya lookup ke endpoint list existing (`/reservasi`, `/meefood/orders`).
- Form Kontak web hanya simulasi frontend (tanpa endpoint kirim pesan). Mobile menampilkan info kontak/aksi mailto-WA, bukan submit ke backend.
- Ubah password punya aksi "Lupa password lama?" di web menuju `/verifikasi-email?mode=reset`. Mobile saat ini belum punya flow reset-password UI; perlu tahap kecil UI-only yang memakai endpoint auth reset yang sudah ada (`/auth/request-password-reset`, `/auth/verify-reset-otp`, `/auth/reset-password`) atau menampilkan fallback aman sementara. Ini bukan perubahan backend.
- Upload foto butuh request multipart + kompresi di mobile (`ApiService` saat ini JSON-only) — perubahan kode mobile saja.

## Tahapan Kecil

### Tahap 1 — Model/service dasar Profil & Transaksi (tahap ini dikerjakan dulu)
- Tambah model `UserProfile`/mapping profil (`created_at/joinedAt`, `photo_url/profilePicture`) dan model `TransaksiRiwayat`.
- Tambah method API: `getMe`, `updateProfile` (multipart), `changePassword`, `requestEmailChange`, `confirmEmailChange`, `deleteAccount`, `getMyTransaksi`.
- Pastikan normalisasi error code/message konsisten dengan `ApiException`.
- Tangani guard 401 `WRONG_PASSWORD` agar tidak refresh/logout sesi. Tangani penyimpanan token/user baru setelah `confirm-email-change`.
- Test pakai fake client.

### Tahap 2 — Tab Profil + Edit Profil
- Ganti placeholder `_profil()` di `MainScreen` dengan `ProfilScreen`.
- Load `/auth/me`, tampilkan info profil, edit nama/telepon/foto, validasi (nama wajib, telepon wajib/format/9-15 digit, foto image max 5MB), submit multipart.
- Setelah sukses update, refresh data user di `AuthProvider`/storage.

### Tahap 3 — Pengaturan gabung di Profil
- Tambah section Keamanan/Bantuan/Tindakan Akun.
- Implement Ubah Password, Ubah Email (2 step OTP), Logout, Hapus Akun dengan konfirmasi dan handling kode error.
- Pusat Bantuan tampilkan konten bantuan + kontak (FAQ/kontak statis; mailto/WA). Tidak ada form submit backend.

### Tahap 4 — Riwayat Transaksi screen
- Buat provider/screen Riwayat Transaksi: load `/transaksi/saya`, ringkasan, filter Semua/Tiket/MeeFood, kartu list, empty/loading/error.
- Dibuka hanya dari Beranda ("Lihat semua" dan aksi cepat "Riwayat"), bukan dari Profil.

### Tahap 5 — Wiring Beranda + Lihat Pesanan
- Sambungkan Beranda `Lihat semua` dan aksi cepat `Riwayat` ke Riwayat Transaksi.
- Implement "Lihat Pesanan": resolve booking/meefood lalu buka `DetailTiketScreen` / `DetailPesananMeeFoodScreen`.
- Pastikan reload/refresh tidak regresi ke Riwayat MeeFood.

### Tahap 6 — Verifikasi
- Widget tests: profil load/edit validation, ubah password/email error-success, delete/logout flow, riwayat filter kartu, lihat pesanan ke detail tiket/meefood, beranda entry.
- Jalankan `flutter analyze` dan `flutter test` sampai lulus.
