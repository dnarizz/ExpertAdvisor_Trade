# Panduan Lengkap Setup & Optimasi VPS Ubuntu 24.04 untuk EA Trading (MT5)

Panduan ini disusun secara **kronologis dari nol hingga siap pakai** untuk VPS berbasis **Ubuntu 24.04 LTS**. Seluruh blok kode dibuat **bersih tanpa komentar** agar mudah langsung *copy & run*, sedangkan penjelasan fungsi tiap sintaks diletakkan tepat di bawah masing-masing blok kode.

> **Catatan Penting Sebelum Memulai:**
> * Ganti `username` dengan nama *user* VPS Anda (misalnya `daegnar`) dan `IP_VPS` dengan alamat IP VPS Anda.
> * **Tahap 1 s/d Tahap 9** dijalankan melalui terminal **SSH di dalam VPS**.
> * **Tahap 10** dijalankan di **PowerShell / aplikasi Remote Desktop (`mstsc`) di komputer Windows Anda**.
> * **Tahap 11 s/d Tahap 13** dijalankan di dalam **Terminal & desktop XFCE pada jendela Remote Desktop (RDP)**.

---

## Tahap 1: Login SSH & Cek Spesifikasi VPS

Jalankan perintah berikut di **PowerShell Windows** Anda untuk terhubung ke VPS:

```bash
ssh username@IP_VPS
```

**Penjelasan sintaks:**
* `ssh`: protokol *Secure Shell* untuk mengakses terminal server secara terenkripsi.
* `username@IP_VPS`: masuk ke server dengan alamat `IP_VPS` menggunakan akun `username`.

Setelah masuk ke dalam VPS, periksa spesifikasi awal server:

```bash
whoami
lsb_release -a
free -h
df -h /
nproc
```

**Penjelasan sintaks:**
* `whoami`: menampilkan nama *user* yang sedang aktif login.
* `lsb_release -a`: menampilkan detail distribusi dan versi OS Ubuntu (`-a` = *all*).
* `free -h`: menampilkan kapasitas RAM dan Swap dalam format yang mudah dibaca (`-h` = *human-readable*, GB/MB).
* `df -h /`: menampilkan sisa ruang penyimpanan *disk* pada partisi utama (`/`).
* `nproc`: menampilkan jumlah *core* CPU yang tersedia di VPS.

---

## Tahap 2: Memaksa Jalur IPv4 untuk APT & Wget

```bash
echo 'Acquire::ForceIPv4 "true";' | sudo tee /etc/apt/apt.conf.d/99force-ipv4
if ! grep -qE '^[[:space:]]*inet4_only[[:space:]]*=[[:space:]]*on' /etc/wgetrc; then
    echo 'inet4_only = on' | sudo tee -a /etc/wgetrc
fi
```

**Penjelasan sintaks:**
* `echo '...' | sudo tee <file>`: mencetak teks konfigurasi lalu meneruskannya lewat *pipe* (`|`) untuk ditulis ke file sistem milik *root* (`sudo`). Memaksa `apt` selalu memakai jalur IPv4 agar tidak macet/lambat di IPv6.
* `if ! grep -qE '...' /etc/wgetrc`: memeriksa apakah baris `inet4_only = on` **belum** (`!`) ada di `/etc/wgetrc` (`-q` = senyap tanpa output, `-E` = *Extended Regex*).
* `sudo tee -a /etc/wgetrc`: menambahkan baris baru ke bagian akhir file tanpa menimpa isi lama (`-a` = *append*), memaksa `wget` dan skrip `mt5linux.sh` memakai IPv4.

---

## Tahap 3: Pembuatan Swap Memory 2 GB & Optimasi `swappiness`

```bash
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

**Penjelasan sintaks:**
* `if [ ! -f /swapfile ]`: hanya mengeksekusi pembuatan swap jika file `/swapfile` belum ada (`! -f` = file tidak ditemukan).
* `sudo fallocate -l 2G /swapfile`: mengalokasikan ruang file kosong sebesar 2 GB secara instan (`-l` = *length*/ukuran).
* `sudo chmod 600 /swapfile`: membatasi izin file hanya dapat dibaca dan ditulis oleh *root* (syarat keamanan wajib untuk swap).
* `sudo mkswap /swapfile`: memformat file tersebut agar dikenali Linux sebagai memori Swap.
* `sudo swapon /swapfile`: mengaktifkan Swap secara langsung saat ini juga.
* `echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab`: mendaftarkan Swap ke `/etc/fstab` agar otomatis aktif kembali setiap kali VPS di-*reboot*.
* `sudo sysctl -w vm.swappiness=10`: mengubah parameter *kernel* secara langsung (`-w` = *write*) agar Linux memprioritaskan RAM fisik dan baru memakai Swap saat RAM hampir penuh (mencegah tampilan MT5/RDP *lag* karena masuk ke swap; nilai bawaan Ubuntu adalah 60).
* `echo 'vm.swappiness = 10' | sudo tee /etc/sysctl.d/99-swappiness.conf`: menyimpan nilai `swappiness=10` secara permanen setelah *reboot*.
* `free -h`: memastikan Swap 2 GB sudah terbaca aktif.

---

## Tahap 4: Update & Upgrade Sistem Operasi Ubuntu

```bash
sudo apt-get -o Acquire::ForceIPv4=true update
sudo apt-get -o Acquire::ForceIPv4=true upgrade -y
```

**Penjelasan sintaks:**
* `apt-get`: pengelola paket sistem Ubuntu.
* `-o Acquire::ForceIPv4=true`: opsi eksplisit (`-o`) untuk memastikan proses unduh hanya melalui jalur IPv4.
* `update`: memperbarui daftar katalog paket terbaru dari repositori Ubuntu.
* `upgrade -y`: memperbarui seluruh paket dan *patch* keamanan terinstal secara otomatis (`-y` = jawab *yes* tanpa konfirmasi manual).

---

## Tahap 5: Instalasi Desktop XFCE4 & Layanan XRDP

```bash
sudo apt-get -o Acquire::ForceIPv4=true install -y xfce4 xfce4-session xfce4-terminal xrdp xorgxrdp dbus-x11
sudo adduser xrdp ssl-cert
```

**Penjelasan sintaks:**
* `xfce4`, `xfce4-session`, `xfce4-terminal`: memasang lingkungan desktop XFCE yang ringan, manajer sesi login, dan terminal grafis bawaannya.
* `xrdp` & `xorgxrdp`: memasang server *Remote Desktop Protocol* beserta *display driver* Xorg khusus XRDP agar tidak muncul layar kosong saat diakses dari Windows.
* `dbus-x11`: jembatan komunikasi antar-aplikasi grafis pada sesi X11.
* `sudo adduser xrdp ssl-cert`: memasukkan *user* layanan `xrdp` ke grup `ssl-cert` agar XRDP memiliki izin membaca sertifikat enkripsi SSL sistem.

---

## Tahap 6: Konfigurasi Sesi XFCE4 & Anti-Mental Permanen

```bash
printf '%s\n' 'exec startxfce4' > ~/.xsession
chmod 644 ~/.xsession
sudo cp /etc/xrdp/startwm.sh /etc/xrdp/startwm.sh.bak
sudo tee /etc/xrdp/startwm.sh > /dev/null << 'EOF'
#!/bin/sh
if [ -r /etc/profile ]; then
  . /etc/profile
fi
if [ -r ~/.profile ]; then
  . ~/.profile
fi

unset DBUS_SESSION_BUS_ADDRESS
unset XDG_RUNTIME_DIR

exec dbus-launch --exit-with-session startxfce4
EOF
sudo chmod 755 /etc/xrdp/startwm.sh
```

**Penjelasan sintaks:**
* `printf '%s\n' 'exec startxfce4' > ~/.xsession`: membuat file konfigurasi sesi desktop pribadi (`~` = folder *home* user) agar XRDP menjalankan XFCE4 saat login.
* `chmod 644 ~/.xsession`: memberi izin baca+tulis (`6`) untuk pemilik dan baca (`4`) untuk grup/sistem.
* `sudo cp /etc/xrdp/startwm.sh /etc/xrdp/startwm.sh.bak`: mencadangkan skrip `startwm.sh` asli sebelum diubah.
* `sudo tee /etc/xrdp/startwm.sh > /dev/null << 'EOF' ... EOF`: menulis ulang skrip pemicu sesi XRDP menggunakan *Here-Document* (`<< 'EOF'`), sedangkan `> /dev/null` menyembunyikan duplikasi teks ke layar.
* `if [ -r /etc/profile ]` & `if [ -r ~/.profile ]`: memuat variabel lingkungan global dan *user* jika file dapat dibaca (`-r`).
* `unset DBUS_SESSION_BUS_ADDRESS` & `unset XDG_RUNTIME_DIR`: menghapus jejak variabel sesi *D-Bus* dari sesi SSH/lama agar sesi RDP tidak bentrok (mencegah layar biru/teal kosong dan mencegah RDP mental keluar saat *reconnect* pasca putus sinyal).
* `exec dbus-launch --exit-with-session startxfce4`: memulai sesi XFCE4 dengan jalur *D-Bus* baru yang mandiri.
* `sudo chmod 755 /etc/xrdp/startwm.sh`: memberi izin eksekusi (`+x`) agar skrip dapat dijalankan oleh layanan XRDP.

---

## Tahap 7: Pencegahan Sesi RDP & MT5 Mati saat Ditinggal (*Backtest* / *Live*)

```bash
sudo sed -Ei 's/^#?KillDisconnected=.*/KillDisconnected=false/' /etc/xrdp/sesman.ini
sudo sed -Ei 's/^#?DisconnectedTimeLimit=.*/DisconnectedTimeLimit=0/' /etc/xrdp/sesman.ini
sudo sed -Ei 's/^#?IdleTimeLimit=.*/IdleTimeLimit=0/' /etc/xrdp/sesman.ini
```

**Penjelasan sintaks:**
* `sed -Ei 's/lama/baru/' <file>`: mengedit baris konfigurasi secara langsung di file asli (`-i` = *in-place*, `-E` = *Extended Regex* agar `#?` bisa menangkap baris baik yang masih dikomentari maupun yang sudah aktif).
* `KillDisconnected=false`: melarang XRDP mematikan sesi desktop maupun MT5 ketika jendela RDP Anda tutup (*disconnected*).
* `DisconnectedTimeLimit=0`: menonaktifkan batas waktu (`0` = tanpa batas) untuk sesi yang ditinggal dalam keadaan *disconnected*.
* `IdleTimeLimit=0`: menonaktifkan *auto-logout* ketika mouse/keyboard tidak disentuh dalam waktu lama.

---

## Tahap 8: Optimasi RDP & XFCE agar Ringan dan Anti-Lag

### 8.1. Matikan Efek Bayangan & Transparansi XFCE (*Compositor*)

```bash
mkdir -p ~/.config/xfce4/xfconf/xfce-perchannel-xml
cat > ~/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="use_compositing" type="bool" value="false"/>
  </property>
</channel>
EOF
```

**Penjelasan sintaks:**
* `mkdir -p`: membuat struktur folder konfigurasi XFCE sekaligus folder induknya (`-p` = *parents*, tidak error jika folder sudah ada).
* `cat > ... << 'EOF'`: menulis file konfigurasi `xfwm4.xml` dengan `use_compositing = false` untuk mematikan efek bayangan jendela dan transparansi yang membebani CPU VPS tanpa GPU.

### 8.2. Optimasi Warna, Kecepatan Paket, dan Buffer Gambar XRDP

```bash
sudo sysctl -w net.core.wmem_max=8388608
echo 'net.core.wmem_max = 8388608' | sudo tee /etc/sysctl.d/99-xrdp.conf
sudo sed -Ei 's/^#?max_bpp=.*/max_bpp=16/' /etc/xrdp/xrdp.ini
sudo sed -Ei 's/^#?xserverbpp=.*/xserverbpp=16/' /etc/xrdp/xrdp.ini
sudo sed -Ei 's/^#?crypt_level=.*/crypt_level=low/' /etc/xrdp/xrdp.ini
sudo sed -Ei 's/^#?tcp_nodelay=.*/tcp_nodelay=true/' /etc/xrdp/xrdp.ini
sudo sed -Ei 's/^#?tcp_send_buffer_bytes=.*/tcp_send_buffer_bytes=4194304/' /etc/xrdp/xrdp.ini
```

**Penjelasan sintaks:**
* `net.core.wmem_max=8388608` (dan penyimpanannya di `/etc/sysctl.d/99-xrdp.conf`): menaikkan batas maksimal buffer pengiriman jaringan *kernel* Linux menjadi 8 MB secara permanen.
* `max_bpp=16` & `xserverbpp=16`: menurunkan kedalaman warna layar ke 16-bit agar ukuran data gambar 2x lebih ringan dibanding 32-bit.
* `crypt_level=low`: meringankan beban enkripsi internal XRDP (tetap aman penuh karena seluruh trafik dibungkus enkripsi *SSH Tunnel*).
* `tcp_nodelay=true`: menonaktifkan penundaan paket (*Nagle algorithm*) agar klik mouse dan ketikan terkirim instan.
* `tcp_send_buffer_bytes=4194304`: memperbesar buffer pengiriman gambar XRDP ke 4 MB agar pergerakan layar tidak patah-patah.

### 8.3. Matikan Layanan & Autostart yang Tidak Berguna di VPS

```bash
sudo systemctl disable --now cups cups-browsed ModemManager avahi-daemon 2>/dev/null || true
sudo rm -f /etc/xdg/autostart/org.gnome.Evolution-alarm-notify.desktop \
           /etc/xdg/autostart/print-applet.desktop \
           /etc/xdg/autostart/xfce4-screensaver.desktop 2>/dev/null || true
```

**Penjelasan sintaks:**
* `systemctl disable --now`: mematikan layanan saat ini (`--now`) sekaligus mencegahnya menyala lagi saat *boot* (`disable`) untuk layanan printer (`cups`, `cups-browsed`), modem (`ModemManager`), dan penemuan jaringan lokal (`avahi-daemon`).
* `rm -f`: menghapus file *autostart* kalender Evolution, applet printer, dan *screensaver* (`-f` = *force*).
* `2>/dev/null || true`: menyembunyikan pesan error jika salah satu layanan/file tidak terinstal agar perintah tetap berlanjut mulus.

---

## Tahap 9: Pengaturan Password RDP, Firewall (UFW), Aktivasi XRDP & Reboot

Jalankan perintah pengaturan *password* berikut **terpisah** terlebih dahulu (ganti `username` dengan nama user VPS Anda, lalu ketik *password* baru saat diminta):

```bash
sudo passwd username
```

**Penjelasan sintaks:**
* `sudo passwd username`: mengatur kata sandi untuk akun `username` yang akan digunakan saat login di layar `Xorg` Remote Desktop.

Setelah *password* berhasil dibuat, aktifkan Firewall dan XRDP lalu verifikasi hasilnya:

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 22/tcp
sudo ufw --force enable
sudo ufw status verbose
sudo systemctl enable --now xrdp
sudo systemctl status xrdp --no-pager
sudo ss -lntp | grep 3389
```

**Penjelasan sintaks:**
* `ufw default deny incoming` & `default allow outgoing`: memblokir semua koneksi masuk dari publik secara *default*, tetapi mengizinkan semua koneksi keluar (agar MT5 dapat terhubung ke server broker).
* `ufw allow 22/tcp`: hanya membuka port `22` (SSH); port RDP `3389` tetap tertutup dari internet dan hanya diakses melalui *SSH Tunnel*.
* `ufw --force enable` & `status verbose`: mengaktifkan firewall tanpa konfirmasi interaktif lalu menampilkan rincian aturan (pastikan tampil `Status: active` dan `22/tcp ALLOW`).
* `systemctl enable --now xrdp`: menyalakan layanan XRDP sekarang sekaligus otomatis aktif setiap VPS dinyalakan.
* `systemctl status xrdp --no-pager`: melihat status layanan XRDP secara langsung tanpa mode *scroll* halaman (`--no-pager`).
* `ss -lntp | grep 3389`: menampilkan *socket* jaringan yang sedang *listening* (`-l`), berformat angka port (`-n`), protokol TCP (`-t`), beserta nama prosesnya (`-p`), lalu disaring khusus untuk memastikan XRDP aktif di port `3389`.

Jika verifikasi sudah benar, mulai ulang VPS agar pembaruan *kernel*, Swap, dan konfigurasi XRDP termuat bersih:

```bash
sudo reboot
```

**Penjelasan sintaks:**
* `sudo reboot`: melakukan *restart* VPS secara bersih sebelum mulai masuk ke Remote Desktop.

---

## Tahap 10: Koneksi Aman via SSH Tunnel & Optimasi Client RDP Windows

Tunggu sekitar 1 menit setelah `sudo reboot` hingga VPS menyala kembali.

### 10.1. Buka Jalur SSH Tunnel (Jalankan di PowerShell Windows Lokal)

```powershell
ssh -N -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -L 127.0.0.1:3390:127.0.0.1:3389 username@IP_VPS
```

**Penjelasan sintaks:**
* `-N`: membuka jalur *tunnel* tanpa menjalankan shell terminal *remote* (mencegah bentrok sesi SSH dengan desktop XFCE).
* `-o ServerAliveInterval=30`: mengirim sinyal *keepalive* setiap 30 detik agar koneksi tidak mudah terputus saat diam.
* `-o ServerAliveCountMax=3`: batas maksimal 3 kali sinyal gagal berturut-turut sebelum koneksi dinyatakan putus.
* `-L 127.0.0.1:3390:127.0.0.1:3389`: *Local Port Forwarding* — menghubungkan port `3390` di PC Windows Anda ke port `3389` (XRDP) di dalam VPS. Biarkan jendela PowerShell ini tetap terbuka (tampilan diam adalah kondisi normal).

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
xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/dpms-enabled -n -t bool -s false 2>/dev/null || true
xfconf-query -c xfce4-screensaver -p /saver/enabled -n -t bool -s false 2>/dev/null || true
xfconf-query -c xfce4-screensaver -p /lock/enabled -n -t bool -s false 2>/dev/null || true
```

**Penjelasan sintaks:**
* `xfconf-query`: utilitas untuk mengubah pengaturan desktop XFCE melalui baris perintah.
* `-c <channel>` & `-p <path>`: menentukan kategori pengaturan (*power-manager* / *screensaver*) dan jalur properti yang diubah.
* `-n -t bool -s false`: membuat properti jika belum ada (`-n`), bertipe *boolean* (`-t bool`), dan mengatur nilainya ke `false` (`-s false`) untuk mematikan mode tidur layar (*DPMS*), *screensaver*, dan pengunci layar otomatis (*Lock Screen*).

---

## Tahap 11: Instalasi MetaTrader 5 via `mt5linux.sh` (di Terminal RDP XFCE)

Jalankan perintah berikut **di dalam Terminal pada layar Remote Desktop XFCE Anda**:

```bash
cd ~
wget -4 -O mt5linux.sh https://download.terminal.free/cdn/web/metaquotes.software.corp/mt5/mt5linux.sh
chmod +x mt5linux.sh
./mt5linux.sh
```

**Penjelasan sintaks:**
* `cd ~`: berpindah ke direktori utama (*home*) milik user.
* `wget -4 -O mt5linux.sh <URL>`: mengunduh skrip instalasi resmi MetaQuotes melalui IPv4 (`-4`) dan menyimpannya dengan nama `mt5linux.sh` (`-O`).
* `chmod +x mt5linux.sh`: memberi izin eksekusi (`+x`) agar file skrip bisa dijalankan.
* `./mt5linux.sh`: menjalankan skrip instalasi otomatis (memasang Wine, komponen pendukung, dan membuka installer MT5; klik **Install** jika muncul pop-up *Wine Mono/Gecko*, lalu **Next** hingga selesai).

Setelah instalasi MT5 selesai (tutup dulu aplikasi MT5 sementara sebelum menerapkan optimasi 2D), verifikasi hasil instalasi di Terminal:

```bash
wine --version
ls -lh "$HOME/.mt5/drive_c/Program Files/MetaTrader 5/terminal64.exe"
```

**Penjelasan sintaks:**
* `wine --version`: menampilkan versi Wine yang terinstal oleh skrip `mt5linux.sh`.
* `ls -lh "<path>"`: memastikan file `terminal64.exe` sudah terpasang lengkap dengan detail ukuran filenya (`-l` = format rinci, `-h` = satuan MB/KB).

---

## Tahap 12: Paksa Wine Menggunakan Render 2D (`GDI`) & Buat Skrip Pembuka `start-mt5.sh`

### 12.1. Paksa Mode Render 2D (`GDI`) di Wine & Bersihkan Cache Disk

```bash
export WINEPREFIX="$HOME/.mt5"
wine reg add "HKCU\Software\Wine\Direct3D" /v DirectDrawRenderer /t REG_SZ /d "gdi" /f
wine reg add "HKCU\Software\Wine\Direct3D" /v renderer /t REG_SZ /d "gdi" /f
wine reg add "HKCU\Software\Wine\X11 Driver" /v ClientSideWithRender /t REG_SZ /d "N" /f
sudo apt-get clean
```

**Penjelasan sintaks:**
* `export WINEPREFIX="$HOME/.mt5"`: mengarahkan perintah `wine` tepat ke folder instalasi virtual drive MT5 (`~/.mt5`), bukan folder `~/.wine` bawaan.
* `wine reg add "<Path>" /v <Nama> /t REG_SZ /d "<Nilai>" /f`: menambahkan/mengubah kunci registry Windows di Wine (`/v` = nama *value*, `/t REG_SZ` = tipe teks/string, `/d` = isi data, `/f` = *force* langsung timpa).
  * `DirectDrawRenderer = gdi` & `renderer = gdi`: memaksa Wine merender MT5 dengan mesin 2D GDI murni dan mematikan emulasi 3D OpenGL (`llvmpipe`) yang berat di VPS tanpa GPU.
  * `ClientSideWithRender = N`: mematikan render ekstensi X11 di sisi klien (`N` = *No*) untuk mencegah *bottleneck* tampilan pada RDP.
* `sudo apt-get clean`: menghapus file mentahan `.deb` sisa unduhan instalasi di `/var/cache/apt` untuk menghemat ruang *disk*.

### 12.2. Buat & Jalankan Skrip Pembuka `~/start-mt5.sh`

```bash
cat > ~/start-mt5.sh <<'EOF'
#!/bin/bash

export WINEPREFIX="$HOME/.mt5"
export WINEDEBUG=-all

MT5="$WINEPREFIX/drive_c/Program Files/MetaTrader 5/terminal64.exe"

if [ ! -f "$MT5" ]; then
    echo "MT5 tidak ditemukan: $MT5"
    exit 1
fi

exec wine "$MT5"
EOF
chmod +x ~/start-mt5.sh
~/start-mt5.sh
```

**Penjelasan sintaks:**
* `cat > ~/start-mt5.sh <<'EOF' ... EOF`: membuat skrip pintasan `~/start-mt5.sh` agar MT5 dapat dibuka kapan saja dengan satu perintah.
* `export WINEPREFIX="$HOME/.mt5"`: memilih folder instalasi MT5.
* `export WINEDEBUG=-all`: mematikan seluruh *log debug* internal Wine agar performa lebih ringan dan tidak membanjiri terminal.
* `MT5="..."` & `if [ ! -f "$MT5" ]`: menyimpan lokasi `terminal64.exe` dan mengecek keberadaannya; jika tidak ada, tampilkan pesan error lalu keluar (`exit 1`).
* `exec wine "$MT5"`: menjalankan MetaTrader 5 melalui Wine dan menggantikan proses *shell* skrip secara efisien.
* `chmod +x ~/start-mt5.sh` & `~/start-mt5.sh`: memberi izin eksekusi pada skrip lalu langsung membuka MetaTrader 5.

---

## Tahap 13: Optimasi di Dalam Aplikasi MetaTrader 5 (Render Ringan & Backtest Aman)

Setelah aplikasi MetaTrader 5 terbuka di layar Remote Desktop Anda, lakukan pengaturan berikut:

1. **Batasi Jumlah Candle yang Dirender (`Max bars in chart`):**
   * Buka menu **Tools -> Options -> tab Charts**.
   * Ubah **Max bars in chart** dari `Unlimited` / `100000` menjadi **`5000`**.
2. **Sembunyikan Pair yang Tidak Digunakan:**
   * Klik kanan di dalam panel **Market Watch** -> pilih **`Hide All`** (hanya menyisakan pair yang sedang dibuka chart-nya).
3. **Matikan Suara & Berita:**
   * Buka **Tools -> Options -> tab Events** -> hilangkan centang **`Enable audio events`**.
   * Buka **tab Server** -> hilangkan centang **`Enable news`**.
4. **Tutup Panel Tambahan Saat EA Sudah Aktif:**
   * Tekan `Ctrl + M` (sembunyikan *Market Watch*) dan `Ctrl + N` (sembunyikan *Navigator*) setelah EA terpasang.
5. **Sisakan 1 Core CPU Saat Menjalankan *Backtest* (Mencegah Layar Macet/Lag):**
   * Di panel bawah **Strategy Tester**, buka tab **Agents**.
   * Klik tanda **`+`** pada **Local Network Farm**.
   * Klik kanan pada **salah satu *Core* CPU** -> pilih **`Disable`** agar selalu tersisa 1 *Core* bebas khusus untuk melayani tampilan layar RDP.
6. **Cara Benar Meninggalkan VPS Agar EA & *Backtest* Tetap Jalan 24/7:**
   * Saat selesai mengatur EA atau memulai *backtest*, cukup **klik tombol silang (`X`)** pada jendela aplikasi **Remote Desktop Connection** di Windows Anda.
   * **JANGAN** menekan tombol **Log Out** atau **Shut Down** di dalam menu XFCE, karena *Log Out* akan menutup seluruh aplikasi MetaTrader 5 di dalam sesi tersebut.
