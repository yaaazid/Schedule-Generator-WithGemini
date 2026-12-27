# Schedule Generator

Tulis tugas seperti bicara, lalu waktunya dicarikan. Satu kode Flutter untuk Android, iOS, dan web.

## Yang bisa dilakukan

- **Tambah tugas dengan satu kalimat**, misalnya `revisi laporan 2 jam penting sebelum jumat`. Lama, jam, tenggat, prioritas, dan kategorinya dibaca sendiri.
- **Susun jadwal** untuk satu hari atau tujuh hari ke depan. Yang mendesak didahulukan, yang butuh fokus ditaruh di jam segar, tugas panjang dipecah, dan selalu ada jeda.
- **Geser dan panjangkan** blok langsung di jadwal. Blok yang tertabrak terdorong sendiri, yang dikunci tetap di tempat. Semuanya bisa dibatalkan.
- **Mode fokus** dengan penghitung waktu untuk satu blok.
- **Gemini, kalau mau.** Tanpa kunci pun jadwalnya tetap bisa disusun.

Harinya digambar sebagai langit: subuh di atas, malam di bawah, dan matahari atau bulan menandai jam sekarang.

## Menjalankan

Butuh Flutter 3.35 ke atas.

```bash
flutter pub get
flutter run
```

Tes:

```bash
flutter test
```

Setiap push ke `main` membangun versi web lewat `.github/workflows/web.yml`. Aktifkan sekali di Settings, Pages, Source: **GitHub Actions**.

## Memakai Gemini

1. Buat kunci di [aistudio.google.com](https://aistudio.google.com).
2. Tempel di Pengaturan.

Aplikasinya memakai alias `gemini-flash-latest`, yang diarahkan Google ke model Flash terbaru. Jawaban AI selalu diperiksa: blok yang bertabrakan, di luar jam kerja, atau terlewat disusun ulang dengan aturan biasa.

Kuncinya disimpan di perangkat tanpa enkripsi dan dikirim langsung ke Google. Jangan menaruh kunci di dalam kode.

## Susunan kode

| Berkas | Isi |
| --- | --- |
| `lib/services/planner.dart` | Penyusun jadwal tanpa internet |
| `lib/services/quick_add.dart` | Pembaca kalimat jadi tugas |
| `lib/services/gemini.dart` | Permintaan ke Gemini dan pemeriksaan jawabannya |
| `lib/services/app_state.dart` | Tugas, jadwal, dan penyimpanan |
| `lib/screens` | Tugas, hari, minggu, dan fokus |
| `lib/widgets` | Langit, kaca, dan lembar isian |

Huruf Figtree memakai lisensi SIL OFL.
