# Garasiku

Mod Fabric untuk Minecraft Java 1.21.11. Kode dan aset original.

## Build (GitHub Actions)
1. Jalankan `bash install.sh` di root repo kosong.
2. Commit semua file (termasuk folder `.github`), lalu push.
3. Buka tab Actions, tunggu "Build Mod" selesai, unduh artifact `garasiku-jar`.
4. Pakai file `garasiku-1.0.0.jar` (bukan yang `-sources`).

## Instalasi
Butuh Java 21, Fabric Loader, dan Fabric API untuk 1.21.11. Taruh jar di folder `mods`.

## Cara main
- Klik kanan permukaan atas blok dengan item Pickup Merah untuk memunculkan.
- Klik kanan kendaraan untuk naik. Orang pertama jadi supir, kedua penumpang.
- R: mesin, H: klakson, L: lampu
- W: gas, S: rem lalu mundur, A/D: belok, Shift: turun
- Isi bensin: klik kanan kendaraan sambil pegang Jeriken Bensin (+25).
- Perbaiki: klik kanan sambil pegang Alat Perbaikan (+25).
- Kendaraan baru punya bensin 25%.
- HP habis: kendaraan hancur dan menjatuhkan itemnya.
- Creative: jongkok + pukul untuk menghapus kendaraan.

## Recipe
| Hasil | Bahan |
|---|---|
| Roda | 4 dried kelp + 1 iron ingot |
| Mesin | 6 iron ingot + redstone + piston + furnace |
| Bodi Truk | 3 glass pane + 5 iron ingot + red dye |
| Jeriken | iron nugget + 3 iron ingot + coal block |
| Alat Perbaikan | 2 iron ingot + redstone + leather |
| Pickup | 4 roda + bodi + mesin |

## Catatan versi 1
- Lampu hanya visual, belum menerangi blok.
- Area klik lebih kecil dari model. Arahkan ke bagian tengah kendaraan.
- Tombol L bawaan juga dipakai Advancements. Jika bentrok, ubah di Options > Controls.
