# Panduan Lengkap Setup & Optimasi VPS Ubuntu 24.04 untuk EA Trading (MT5)

Panduan ini disusun secara **kronologis dari nol hingga siap pakai** untuk VPS berbasis **Ubuntu 24.04 LTS** (acuan spesifikasi: RAM 6 GB, CPU 3 Core, Disk 20 GB). Seluruh perintah sudah dilengkapi komentar (`#`) untuk menjelaskan fungsi setiap sintaks dan *flag* yang digunakan.

> **Catatan Penting Sebelum Memulai:**
> * Ganti `username` dengan nama *user* VPS Anda (misalnya `daegnar`) dan `IP_VPS` dengan alamat IP VPS Anda.
> * **Tahap 1 s/d Tahap 9** dijalankan melalui terminal **SSH di dalam VPS**.
> * **Tahap 10** dijalankan di **PowerShell / aplikasi Remote Desktop (`mstsc`) di komputer Windows Anda**.
> * **Tahap 11 s/d Tahap 13** dijalankan di dalam **Terminal & desktop XFCE pada jendela Remote Desktop (RDP)**.

---

## Tahap 1: Login SSH & Cek Spesifikasi VPS

Jalankan perintah berikut di **PowerShell Windows** Anda untuk terhubung ke VPS:

```bash
ssh-keygen -R IP(**.**.**.**)
# ssh = protokol Secure Shell untuk mengakses terminal server secara terenkripsi
# username@IP_VPS = masuk ke server IP_VPS menggunakan akun username
ssh username@IP_VPS
```

Setelah berhasil masuk ke terminal VPS, periksa spesifikasi awal server:

```bash
# Menampilkan nama user yang sedang login saat ini
whoami

# Menampilkan informasi distribusi dan versi OS Ubuntu secara lengkap (-a = all)
lsb_release -a

# Menampilkan kapasitas RAM dan Swap dalam format yang mudah dibaca manusia (-h = human-readable, GB/MB)
free -h

# Menampilkan sisa ruang penyimpanan Disk pada partisi root (/) dalam format GB/MB (-h)
df -h /

# Menampilkan jumlah core CPU yang tersedia di VPS
nproc
```

---

## Tahap 2: Memaksa Jalur IPv4 untuk APT & Wget

Banyak jaringan VPS mengalami *timeout* atau lambat saat mengunduh paket melalui IPv6. Langkah ini memaksa pengelola paket (`apt`) dan pengunduh file (`wget`) agar selalu memakai IPv4.
```
# echo '...' = mencetak teks konfigurasi paksa IPv4 untuk APT
# | (pipe) = meneruskan teks output echo sebagai input ke perintah berikutnya
# sudo tee <file> = menulis teks ke file sistem milik root (sudo = hak akses admin)

# if ! grep -qE '...' /etc/wgetrc = mengecek apakah baris 'inet4_only = on' BELUM (!) ada di /etc/wgetrc
#   -q = quiet (tidak menampilkan hasil pencarian ke layar)
#   -E = menggunakan Extended Regular Expression (regex)
# sudo tee -a /etc/wgetrc = menambahkan teks ke akhir file tanpa menimpa isi lama (-a = append)
```
```bash

echo 'Acquire::ForceIPv4 "true";' | sudo tee /etc/apt/apt.conf.d/99force-ipv4

if ! grep -qE '^[[:space:]]*inet4_only[[:space:]]*=[[:space:]]*on' /etc/wgetrc; then
    echo 'inet4_only = on' | sudo tee -a /etc/wgetrc
fi
```

---

## Tahap 3: Pembuatan Swap Memory 2 GB & Optimasi `swappiness`

*Swap memory* berfungsi sebagai RAM cadangan di *disk* agar Linux tidak membunuh paksa (*Out-of-Memory Kill*) aplikasi MT5 saat pemakaian RAM melonjak ketika *backtest*. Pengaturan `swappiness=10` mencegah tampilan grafis MT5 dan RDP dipindahkan ke *swap* terlalu dini (penyebab utama *lag* pasca *backtest*).
```
    # fallocate -l 2G = mengalokasikan ruang file kosong sebesar 2 GB secara instan (-l = length/ukuran)

    # chmod 600 = membatasi izin file hanya bisa dibaca & ditulis oleh root (syarat keamanan wajib untuk swap)

    # mkswap = memformat file /swapfile agar dikenali Linux sebagai area memori Swap

    # swapon = mengaktifkan /swapfile agar langsung dipakai sistem saat ini juga

    # Mendaftarkan /swapfile ke /etc/fstab agar otomatis aktif kembali setiap kali VPS di-reboot
    # Format: <lokasi> <mountpoint:none> <tipe:swap> <opsi:sw> <dump:0> <pass:0>

# sysctl -w = mengubah parameter kernel Linux secara langsung saat sistem berjalan (-w = write)
# vm.swappiness=10 = menginstruksikan Linux agar memprioritaskan RAM fisik dan baru memakai Swap saat RAM hampir penuh (default Ubuntu adalah 60)

# Menyimpan pengaturan swappiness secara permanen di folder sysctl.d agar tetap berlaku setelah reboot

# Memastikan Swap 2 GB sudah terbaca aktif di tabel memori
```
```bash
# if [ ! -f /swapfile ] = hanya dijalankan jika file /swapfile belum ada (! -f = file does not exist)
if [ ! -f /swapfile ]; then
    sudo fallocate -l 2G /swapfile

    sudo chmod 600 /swapfile

    sudo mkswap /swapfile

    sudo swapon /swapfile

    echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
fi

sudo sysctl -w vm.swappiness=10

echo 'vm.swappiness = 10' | sudo tee /etc/sysctl.d/99-swappiness.conf

free -h
```

---

## Tahap 4: Update & Upgrade Sistem Operasi Ubuntu

```bash
# apt-get = pengelola paket sistem Ubuntu
# -o Acquire::ForceIPv4=true = opsi (-o) eksplisit untuk memaksa koneksi IPv4 saat mengunduh paket
# update = memperbarui daftar katalog versi paket terbaru dari server repositori Ubuntu
sudo apt-get -o Acquire::ForceIPv4=true update

# upgrade -y = memperbarui seluruh paket dan patch keamanan sistem yang terinstal (-y = jawab 'yes' otomatis)
sudo apt-get -o Acquire::ForceIPv4=true upgrade -y
```

---

## Tahap 5: Instalasi Desktop XFCE4 & Layanan XRDP
```
# Menginstal komponen tampilan desktop dan Remote Desktop:
#   xfce4          = lingkungan desktop (Desktop Environment) ringan untuk VPS
#   xfce4-session  = manajer sesi login untuk menjalankan desktop XFCE4
#   xfce4-terminal = aplikasi terminal grafis bawaan XFCE4
#   xrdp           = server Remote Desktop Protocol agar VPS bisa diakses via mstsc Windows
#   xorgxrdp       = driver layar Xorg khusus XRDP (mencegah layar kosong/gagal render)
#   dbus-x11       = jembatan komunikasi antar-aplikasi grafis pada sesi X11

# adduser xrdp ssl-cert = memasukkan user layanan 'xrdp' ke grup 'ssl-cert'
# Tujuannya agar XRDP memiliki izin membaca file sertifikat enkripsi SSL sistem saat koneksi RDP dibuat
```

```bash

sudo apt-get -o Acquire::ForceIPv4=true install -y xfce4 xfce4-session xfce4-terminal xrdp xorgxrdp dbus-x11

sudo adduser xrdp ssl-cert
```

---

## Tahap 6: Konfigurasi Sesi XFCE4 & Anti-Mental Permanen

Langkah ini mencegah layar biru kosong (*teal screen*) dan mengatasi masalah jendela RDP langsung mental keluar setelah menekan *Enter* ketika *reconnect* pasca putus sinyal (akibat bentrok sesi *D-Bus*).
```
# printf '%s\n' = mencetak string 'exec startxfce4' diikuti baris baru (\n) dengan aman
# > ~/.xsession = membuat/menimpa file konfigurasi sesi desktop pribadi user (~ = folder home user)
# exec startxfce4 = memerintahkan XRDP menjalankan desktop XFCE4 saat user login

# chmod 644 = izin baca+tulis (6) untuk pemilik, dan izin baca (4) untuk grup & sistem

# cp = menyalin file startwm.sh asli sebagai cadangan (.bak) sebelum dimodifikasi

# sudo tee /etc/xrdp/startwm.sh > /dev/null << 'EOF'
#   Menulis ulang skrip pemicu sesi XRDP; '> /dev/null' menyembunyikan duplikat output ke layar
#   << 'EOF' = Here-Document; seluruh teks hingga baris EOF ditulis apa adanya tanpa mengeksekusi variabel lebih dulu

# Memuat variabel lingkungan global (/etc/profile) jika file ada dan bisa dibaca (-r)
```
```bash

printf '%s\n' 'exec startxfce4' > ~/.xsession

chmod 644 ~/.xsession

sudo cp /etc/xrdp/startwm.sh /etc/xrdp/startwm.sh.bak

sudo tee /etc/xrdp/startwm.sh > /dev/null << 'EOF'
#!/bin/sh

if [ -r /etc/profile ]; then
  . /etc/profile
fi

# Memuat variabel lingkungan pribadi user (~/.profile) jika file ada dan bisa dibaca (-r)
if [ -r ~/.profile ]; then
  . ~/.profile
fi

# ANTIDOTE ANTI-MENTAL & LAYAR BIRU:
# unset = menghapus variabel sesi D-Bus dan runtime milik sesi lama/SSH yang menempel
# Tujuannya agar sesi XFCE di XRDP berdiri mandiri dan tidak bentrok saat reconnect
unset DBUS_SESSION_BUS_ADDRESS
unset XDG_RUNTIME_DIR

# exec = mengganti proses skrip ini langsung dengan sesi XFCE4
# dbus-launch --exit-with-session = membuat jalur D-Bus baru khusus sesi RDP ini yang bersih
exec dbus-launch --exit-with-session startxfce4
EOF

# chmod 755 = memberi izin eksekusi (+x) agar file /etc/xrdp/startwm.sh dapat dijalankan oleh layanan XRDP
sudo chmod 755 /etc/xrdp/startwm.sh
```

---

## Tahap 7: Pencegahan Sesi RDP & MT5 Mati saat Ditinggal (*Backtest* / *Live*)

Mengatur manajer sesi XRDP (`sesman.ini`) agar tidak pernah mematikan sesi desktop maupun aplikasi MetaTrader 5 meskipun jendela RDP Anda tutup dan ditinggal berjam-jam atau berhari-hari.

```bash
# sed -Ei 's/pola_lama/pola_baru/' <file> = mengedit isi file konfigurasi langsung di tempat
#   -E = menggunakan regex modern agar '#?' (tanda pagar opsional jika baris masih dikomentari) dikenali
#   -i = in-place (langsung menyimpan perubahan ke file asli)
#   ^  = mencocokkan tepat dari awal baris

# KillDisconnected=false = melarang XRDP membunuh sesi/aplikasi ketika koneksi RDP ditutup (disconnected)
sudo sed -Ei 's/^#?KillDisconnected=.*/KillDisconnected=false/' /etc/xrdp/sesman.ini

# DisconnectedTimeLimit=0 = menonaktifkan batas waktu (0 = tidak terbatas) untuk sesi yang ditinggal disconnect
sudo sed -Ei 's/^#?DisconnectedTimeLimit=.*/DisconnectedTimeLimit=0/' /etc/xrdp/sesman.ini

# IdleTimeLimit=0 = menonaktifkan batas waktu diam (0 = tidak pernah auto-logout meski mouse/keyboard tidak disentuh)
sudo sed -Ei 's/^#?IdleTimeLimit=.*/IdleTimeLimit=0/' /etc/xrdp/sesman.ini
```

---

## Tahap 8: Optimasi RDP & XFCE agar Ringan dan Anti-Lag

Karena VPS tidak memiliki GPU (kartu grafis), seluruh tampilan digambar oleh CPU. Langkah ini mematikan efek visual berat XFCE, meringankan pengiriman warna & buffer XRDP, serta mematikan layanan sistem yang tidak terpakai di VPS trading.

### 8.1. Matikan Efek Bayangan & Transparansi XFCE (*Compositor*)

```bash
# mkdir -p = membuat struktur folder konfigurasi XFCE beserta folder induknya (-p = parents, tidak error jika sudah ada)
mkdir -p ~/.config/xfce4/xfconf/xfce-perchannel-xml

# cat > <file> << 'EOF' = membuat file konfigurasi window manager XFCE (xfwm4.xml)
# Nilai use_compositing = false mematikan efek bayangan jendela & transparansi yang membebani CPU VPS
cat > ~/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
EOF
```

### 8.2. Optimasi Warna, Kecepatan Paket, dan Buffer Gambar XRDP

```bash
# Meningkatkan batas maksimal buffer pengiriman jaringan kernel Linux ke 8 MB (8388608 bytes)
sudo sysctl -w net.core.wmem_max=8388608

# Menyimpan pengaturan buffer kernel secara permanen agar tetap berlaku setelah reboot
echo 'net.core.wmem_max = 8388608' | sudo tee /etc/sysctl.d/99-xrdp.conf

# max_bpp=16 & xserverbpp=16 = menurunkan kedalaman warna ke 16-bit (ukuran data gambar 2x lebih ringan dari 32-bit)
sudo sed -Ei 's/^#?max_bpp=.*/max_bpp=16/' /etc/xrdp/xrdp.ini
sudo sed -Ei 's/^#?xserverbpp=.*/xserverbpp=16/' /etc/xrdp/xrdp.ini

# crypt_level=low = meringankan beban enkripsi internal XRDP (aman karena koneksi sudah terenkripsi penuh oleh SSH Tunnel)
sudo sed -Ei 's/^#?crypt_level=.*/crypt_level=low/' /etc/xrdp/xrdp.ini

# tcp_nodelay=true = menonaktifkan algoritma Nagle agar paket klik mouse & ketikan dikirim instan tanpa antre
sudo sed -Ei 's/^#?tcp_nodelay=.*/tcp_nodelay=true/' /etc/xrdp/xrdp.ini

# tcp_send_buffer_bytes=4194304 = menaikkan buffer pengiriman gambar XRDP ke 4 MB agar tampilan layar tidak patah-patah
sudo sed -Ei 's/^#?tcp_send_buffer_bytes=.*/tcp_send_buffer_bytes=4194304/' /etc/xrdp/xrdp.ini
```

### 8.3. Matikan Layanan & Autostart yang Tidak Berguna di VPS

```bash
# systemctl disable --now = mematikan layanan saat ini (--now) sekaligus mencegahnya menyala lagi saat boot (disable)
#   cups & cups-browsed = layanan printer
#   ModemManager        = layanan modem seluler/USB
#   avahi-daemon        = layanan penemuan perangkat jaringan lokal (.local)
# 2>/dev/null || true = mengabaikan pesan error jika ada salah satu layanan yang memang tidak terinstal
sudo systemctl disable --now cups cups-browsed ModemManager avahi-daemon 2>/dev/null || true

# rm -f = menghapus file autostart desktop (-f = force, tidak error jika file tidak ada)
# Mencegah aplikasi kalender Evolution, applet printer, dan screensaver berjalan otomatis saat login XFCE
sudo rm -f /etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop \
           /etc/xdg/autostart/print-applet.desktop \
           /etc/xdg/autostart/xfce4-screensaver.desktop 2>/dev/null || true
```

---

## Tahap 9: Pengaturan Password RDP, Firewall (UFW), Aktivasi XRDP & Reboot

```bash
# Mengatur kata sandi untuk akun 'username' (digunakan saat login pada layar Xorg Remote Desktop)
# Ganti kata 'username' di bawah ini dengan nama user VPS Anda
sudo passwd username

# Konfigurasi Firewall UFW (Uncomplicated Firewall):
# default deny incoming  = memblokir SEMUA koneksi masuk dari luar secara default demi keamanan
sudo ufw default deny incoming

# default allow outgoing = mengizinkan semua koneksi keluar dari VPS (agar MT5 bisa terhubung ke server broker)
sudo ufw default allow outgoing

# allow 22/tcp = membuka HANYA port 22 (SSH); port RDP 3389 sengaja ditutup dari publik dan hanya lewat SSH Tunnel
sudo ufw allow 22/tcp

# --force enable = mengaktifkan firewall secara langsung tanpa pertanyaan konfirmasi interaktif
sudo ufw --force enable

# status verbose = menampilkan status firewall dan daftar aturan port secara rinci (pastikan: Status: active & 22/tcp ALLOW)
sudo ufw status verbose

# systemctl enable --now xrdp = menyalakan XRDP sekarang (--now) dan otomatis aktif setiap VPS dinyalakan (enable)
sudo systemctl enable --now xrdp

# Memeriksa status layanan XRDP tanpa mode scroll halaman (--no-pager)
sudo systemctl status xrdp --no-pager

# ss -lntp = memeriksa daftar socket jaringan yang aktif:
#   -l = listening (port yang sedang mendengar koneksi)
#   -n = numeric (tampilkan angka port, bukan nama layanan)
#   -t = protokol TCP
#   -p = process (tampilkan nama program pemilik port)
# | grep 3389 = menyaring hasil khusus untuk memastikan XRDP sudah aktif di port 3389
sudo ss -lntp | grep 3389

# Merestart VPS agar pembaruan kernel (Tahap 4), Swap, sysctl, dan seluruh konfigurasi XRDP dimuat bersih sebelum login RDP
sudo reboot
```

---

## Tahap 10: Koneksi Aman via SSH Tunnel & Optimasi Client RDP Windows

Tunggu sekitar 1 menit setelah `sudo reboot` hingga VPS menyala kembali.

### 10.1. Buka Jalur SSH Tunnel (Jalankan di PowerShell Windows Lokal)

```powershell
# ssh -N = membuka jalur tunnel TANPA menjalankan shell/perintah remote (mencegah bentrok sesi SSH dengan desktop XFCE)
# -o ServerAliveInterval=30 = mengirim sinyal detak jantung (keepalive) setiap 30 detik agar koneksi tunnel tidak mudah putus
# -o ServerAliveCountMax=3  = batas maksimal 3 kali sinyal gagal berturut-turut sebelum koneksi dinyatakan terputus
# -L 127.0.0.1:3390:127.0.0.1:3389 = Local Port Forwarding:
#    Meneruskan port 3390 di komputer lokal Anda (127.0.0.1:3390) ke port 3389 XRDP di dalam VPS (127.0.0.1:3389)
# Ganti username dan IP_VPS sesuai akun VPS Anda; biarkan jendela PowerShell ini tetap terbuka (tampilan diam = normal)
ssh -N -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -L 127.0.0.1:3390:127.0.0.1:3389 username@IP_VPS
```

### 10.2. Pengaturan Ringan pada Remote Desktop Connection (`mstsc`) di Windows

1. Buka **Remote Desktop Connection (`mstsc`)** di Windows, lalu klik **Show Options**.
2. Pada kolom **Computer**, ketik: `127.0.0.1:3390`.
3. Buka tab **Display**:
   * **Display configuration:** Turunkan ke **`1280 x 720`** atau **`1366 x 768`** (hindari *Full Screen* resolusi tinggi agar render cepat).
   * **Colors:** Pilih **`High Color (16 bit)`**.
4. Buka tab **Experience**:
   * Ubah kecepatan koneksi ke **`Modem (56 Kbps)`** atau **`Low-speed broadband`**.
   * **Hilangkan semua centang** kecuali **`Persistent bitmap caching`**.
5. Klik **Connect**, pilih session **`Xorg`**, lalu login menggunakan `username` dan *password* dari Tahap 9.

### 10.3. Ubah Wallpaper Polos & Matikan Sleep/Screen Lock XFCE

Setelah masuk ke desktop XFCE di jendela RDP:
1. **Wallpaper Polos:** Klik kanan area kosong desktop -> **Desktop Settings** -> tab **Background** -> ubah **Style** menjadi **`None`** (warna gelap polos) agar kompresi RDP jauh lebih ringan.
2. **Matikan Power Manager & Screen Lock:** Buka **Terminal** di dalam desktop XFCE lalu jalankan:

```bash
# xfconf-query = alat pengubah pengaturan konfigurasi desktop XFCE melalui command line
#   -c = nama channel pengaturan (power-manager / screensaver)
#   -p = path properti yang diubah
#   -n = buat properti baru jika belum ada (--create)
#   -t bool = tipe data boolean (true/false)
#   -s false = atur nilainya menjadi false (mati)

# Mematikan fitur manajemen daya layar (DPMS) agar layar tidak tidur saat ditinggal
xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/dpms-enabled -n -t bool -s false 2>/dev/null || true

# Mematikan screensaver XFCE
xfconf-query -c xfce4-screensaver -p /saver/enabled -n -t bool -s false 2>/dev/null || true

# Mematikan pengunci layar otomatis (Lock Screen) saat VPS ditinggal berjam-jam
xfconf-query -c xfce4-screensaver -p /lock/enabled -n -t bool -s false 2>/dev/null || true
```

---

## Tahap 11: Instalasi MetaTrader 5 via `mt5linux.sh` (di Terminal RDP XFCE)

Jalankan perintah berikut **di dalam Terminal pada layar Remote Desktop XFCE Anda** (bukan di PowerShell SSH):

```bash
# Berpindah ke direktori utama (home) user Anda (~)
cd ~

# wget = mengunduh file dari internet
#   -4 = paksa menggunakan jalur IPv4
#   -O mt5linux.sh = menyimpan hasil unduhan dengan nama file 'mt5linux.sh'
wget -4 -O mt5linux.sh https://download.terminal.free/cdn/web/metaquotes.software.corp/mt5/mt5linux.sh

# chmod +x = memberikan izin eksekusi (+x = executable) agar skrip dapat dijalankan sebagai program
chmod +x mt5linux.sh

# ./mt5linux.sh = menjalankan skrip resmi MetaQuotes dari direktori saat ini (./)
# Skrip ini otomatis memasang Wine, komponen pendukung, dan membuka jendela installer MT5
# Klik 'Install' jika muncul pop-up Wine Mono/Gecko, lalu klik 'Next' sampai instalasi MT5 selesai
./mt5linux.sh
```

Setelah instalasi MetaTrader 5 selesai (tutup dulu aplikasi MT5 sementara agar kita bisa menerapkan optimasi 2D Wine), verifikasi hasil instalasi di Terminal:

```bash
# Menampilkan versi Wine yang berhasil terinstal oleh skrip mt5linux.sh
wine --version

# ls -lh = memeriksa keberadaan dan ukuran file executable utama MetaTrader 5
#   -l = format daftar rinci (izin, pemilik, ukuran, tanggal)
#   -h = tampilkan ukuran file dalam satuan MB/KB (human-readable)
ls -lh "$HOME/.mt5/drive_c/Program Files/MetaTrader 5/terminal64.exe"
```

---

## Tahap 12: Paksa Wine Menggunakan Render 2D (`GDI`) & Buat Skrip Pembuka `start-mt5.sh`

### 12.1. Paksa Mode Render 2D (`GDI`) di Wine & Bersihkan Cache Disk

Secara bawaan, Wine memakai emulasi 3D (*OpenGL / llvmpipe*) yang sangat berat di VPS tanpa GPU. Perintah ini memaksa Wine memakai render 2D murni (`gdi`).

```bash
# export = menetapkan variabel lingkungan agar terbaca oleh perintah wine di bawahnya
# WINEPREFIX="$HOME/.mt5" = mengarahkan perubahan registry tepat ke folder instalasi MT5 (bukan ~/.wine default)
export WINEPREFIX="$HOME/.mt5"

# wine reg add "<Path_Registry>" /v <Nama_Value> /t <Tipe_Data> /d <Nilai> /f
#   /v = nama variabel registry (Value name)
#   /t REG_SZ = tipe data teks/string
#   /d = isi data yang dimasukkan
#   /f = force (langsung timpa tanpa bertanya konfirmasi)

# Memaksa DirectDraw menggunakan renderer 2D GDI
wine reg add "HKCU\Software\Wine\Direct3D" /v DirectDrawRenderer /t REG_SZ /d "gdi" /f

# Memaksa mesin Direct3D Wine memakai mode 2D GDI (mematikan beban emulasi 3D OpenGL/llvmpipe)
wine reg add "HKCU\Software\Wine\Direct3D" /v renderer /t REG_SZ /d "gdi" /f

# Mematikan render ekstensi X11 di sisi klien ('N' = No) untuk mengurangi bottleneck grafis pada layar RDP
wine reg add "HKCU\Software\Wine\X11 Driver" /v ClientSideWithRender /t REG_SZ /d "N" /f

# apt-get clean = menghapus file mentahan (.deb) sisa unduhan instalasi di /var/cache/apt untuk menghemat Disk 20 GB
sudo apt-get clean
```

### 12.2. Buat & Jalankan Skrip Pembuka `~/start-mt5.sh`

```bash
# Membuat file skrip pintasan ~/start-mt5.sh untuk membuka MT5 kapan saja dengan satu perintah
cat > ~/start-mt5.sh <<'EOF'
#!/bin/bash

# Mengarahkan Wine ke folder virtual drive khusus MetaTrader 5
export WINEPREFIX="$HOME/.mt5"

# WINEDEBUG=-all = mematikan seluruh log debug internal Wine agar performa lebih ringan dan tidak membanjiri terminal
export WINEDEBUG=-all

# Menyimpan lokasi lengkap file terminal64.exe ke dalam variabel MT5
MT5="$WINEPREFIX/drive_c/Program Files/MetaTrader 5/terminal64.exe"

# Validasi: jika file terminal64.exe tidak ditemukan (! -f), tampilkan pesan error dan hentikan skrip (exit 1)
if [ ! -f "$MT5" ]; then
    echo "MT5 tidak ditemukan: $MT5"
    exit 1
fi

# exec wine "$MT5" = menjalankan MetaTrader 5 menggunakan Wine dan menggantikan proses shell skrip ini
exec wine "$MT5"
EOF

# Memberikan izin eksekusi (+x) agar file ~/start-mt5.sh dapat dijalankan langsung
chmod +x ~/start-mt5.sh

# Menjalankan MetaTrader 5 dengan konfigurasi render 2D GDI yang sudah aktif
~/start-mt5.sh
```

---

## Tahap 13: Optimasi di Dalam Aplikasi MetaTrader 5 (Render Ringan & Backtest Aman)

Setelah aplikasi MetaTrader 5 terbuka di layar Remote Desktop Anda, lakukan pengaturan berikut untuk menjaga performa tetap ringan dan stabil:

1. **Batasi Jumlah Candle yang Dirender (`Max bars in chart`):**
   * Buka menu **Tools -> Options -> tab Charts**.
   * Ubah **Max bars in chart** dari `Unlimited` / `100000` menjadi **`5000`**.
2. **Sembunyikan Pair yang Tidak Digunakan:**
   * Klik kanan di dalam panel **Market Watch** -> pilih **`Hide All`** (hanya menyisakan pair yang sedang dibuka chart-nya agar layar tidak terus merender puluhan harga *tick* per detik).
3. **Matikan Suara & Berita:**
   * Buka **Tools -> Options -> tab Events** -> hilangkan centang **`Enable audio events`**.
   * Buka **tab Server** -> hilangkan centang **`Enable news`**.
4. **Tutup Panel Tambahan Saat EA Sudah Aktif:**
   * Tekan `Ctrl + M` (sembunyikan *Market Watch*) dan `Ctrl + N` (sembunyikan *Navigator*) setelah EA terpasang.
5. **Sisakan 1 Core CPU Saat Menjalankan *Backtest* (Mencegah Layar Macet/Lag):**
   * Di panel bawah **Strategy Tester**, buka tab **Agents**.
   * Klik tanda **`+`** pada **Local Network Farm**.
   * Klik kanan pada **salah satu *Core* CPU** -> pilih **`Disable`**.
   * Dengan cara ini, *backtest* memakai 2 Core CPU dan 1 Core CPU tetap bebas khusus untuk menjaga tampilan layar RDP tetap responsif.
6. **Cara Benar Meninggalkan VPS Agar EA & *Backtest* Tetap Jalan 24/7:**
   * Saat selesai mengatur EA atau memulai *backtest*, cukup **klik tombol silang (`X`)** pada jendela aplikasi **Remote Desktop Connection** di Windows Anda.
   * **JANGAN** pernah menekan tombol **Log Out** atau **Shut Down** di dalam menu XFCE, karena *Log Out* akan menutup sesi desktop beserta seluruh aplikasi MetaTrader 5 di dalamnya.
