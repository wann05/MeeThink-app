# Desain Autentikasi (Mobile)

Tujuan: tampil **semirip mungkin dengan web di layar kecil**, disesuaikan untuk sentuhan.
Dokumen ini memperluas tahap login di README tahap 1.

## Sumber acuan (read-only)

Di `..\Projek-Akhir-PBP\frontend\src\`:
`pages\auth\*.jsx`, `components\cummon\GoogleLoginButton.jsx`, `context\AuthContext.jsx`, `index.css`.

Teks, validasi, dan penanganan kode error disalin apa adanya dari file JSX.
Endpoint dan bentuk response diambil dari `AuthContext.jsx` dan backend. Jangan menebak.

## Gaya bersama

- Latar putih, font Gilroy, konten di tengah, lebar maks 360, padding samping 24, bisa di-scroll.
- Panel gambar dan slogan **tidak dipakai** (web juga menyembunyikannya di HP).
- Logo `logo-meethink.png`, lebar 130, di tengah, jarak bawah 32.
- Judul 32 bold di tengah. Subjudul 14 medium, hitam 50%.
- Label 14 medium (hitam 70%) di atas input.
- Input: pill, tinggi 48, teks 14, border `#D9D9D9`, fokus `#5A45E0`, error merah.
- Tombol utama: pill penuh, tinggi 48, `#5A45E0`, teks putih. Saat proses: nonaktif dan teks berubah.
- Link: 12 semibold, `#5A45E0`, garis bawah, area sentuh minimal 48.
- Pesan error: 12, merah, di bawah input. Hilang saat input diubah.
- Ikon mata untuk tampil/sembunyi kata sandi.
- Keyboard tidak boleh menutupi tombol. Set tipe keyboard, autofill, dan tombol "next/done".

## Halaman

### 1. Login (`login_screen.dart`)
```
        [logo]
   Selamat Datang!
Masuk dan lanjutkan aktivitasmu
Email          [ Alamat Email        ]
Kata Sandi     [ Kata Sandi        👁 ]
                        Lupa kata sandi
[            Masuk            ]
───────────── Atau ─────────────
[ G  Login dengan Google       ]
Belum punya akun? Daftar
```
- Kode error: `EMAIL_NOT_FOUND`, `WRONG_PASSWORD`, `EMAIL_NOT_VERIFIED` (tampilkan link "Verifikasi email sekarang").
- Tombol saat proses: "Memproses...".
- Akun admin ditolak sesuai rencana auth.

### 2. Register (`register_screen.dart`)
Judul "Selamat Datang!", subjudul "Buat akun dan mulai aktivitasmu".
Field: Nama, Email, Kata Sandi, Konfirmasi Kata Sandi. Tombol "Daftar", pemisah, Google, "Sudah punya akun? Masuk".
Kata sandi minimal 8. `EMAIL_TAKEN` tampil di field email.
Sukses: ke OTP mode register dengan hitung mundur 60 detik.

### 3. Verifikasi (`verifikasi_email_screen.dart`)
Satu layar, parameter `mode`: `register` atau `reset`.
- Judul: "Verifikasi Akunmu" / "Atur Ulang Kata Sandi".
- Langkah email: input dan "Kirim Kode OTP".
- Langkah OTP: 6 kotak (44 x 56, radius 12, angka 22 bold). Pindah otomatis, backspace mundur, bisa paste 6 digit.
- "Kirim ulang dalam N detik", "Ganti email", "Kembali ke halaman masuk".
- Tombol: "Lanjutkan" (reset) atau "Verifikasi Akun" (register).
- Ikuti penanganan `OTP_COOLDOWN`, `OTP_EXPIRED`, `INVALID_OTP`, `OTP_NOT_FOUND`, `EMAIL_VERIFIED`.

### 4. Kata sandi baru (`kata_sandi_baru_screen.dart`)
Judul "Buat Kata Sandi Baru", tampilkan email. Dua field kata sandi, tombol "Simpan Kata Sandi".
Email dan OTP dikirim sebagai argumen halaman. Sukses: pesan hijau, lalu ke Login setelah 2,5 detik.

### 5. Verifikasi berhasil (`verifikasi_sukses_screen.dart`)
Judul, gambar `verification-success.png` (lebar 200), teks sama dengan web, hitung mundur 10 detik,
tombol "Kembali ke halaman utama".
Cek di `AuthContext.jsx`: jika verifikasi sudah membuat sesi, tujuan = Beranda. Jika tidak, Login.

## Google Sign-In (kerjakan paling akhir)

- Tambah package `google_sign_in`, baca dokumentasi versi yang terpasang.
- `serverClientId` = nilai `VITE_GOOGLE_CLIENT_ID` dari web.
- Kirim ID token ke endpoint yang sama dengan web.
- Butuh OAuth client **Android** di Google Cloud Console (package name dan SHA-1). Berikan perintah untuk mengambil SHA-1, biar pemilik project yang mendaftarkan.
- Akun admin tetap ditolak.

## Urutan

1. Login, lalu tes.
2. Register dan OTP.
3. Lupa kata sandi.
4. Google.

`flutter analyze` di tiap langkah. Timer harus dihentikan saat halaman ditutup.
