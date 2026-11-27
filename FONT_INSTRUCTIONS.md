# Instruksi Download Font Poppins

Untuk melengkapi font Poppins di aplikasi ini, ikuti langkah berikut:

## Cara 1: Download Manual dari Google Fonts

1. Kunjungi: https://fonts.google.com/specimen/Poppins
2. Klik tombol "Download family"
3. Extract file ZIP yang sudah didownload
4. Copy file-file berikut ke folder `assets/fonts/`:
   - Poppins-Regular.ttf
   - Poppins-Medium.ttf
   - Poppins-SemiBold.ttf
   - Poppins-Bold.ttf
   - Poppins-ExtraBold.ttf

## Cara 2: Download Langsung (PowerShell)

Jalankan command berikut di PowerShell dari root project:

```powershell
# Download Poppins font dari Google Fonts API
$url = "https://fonts.google.com/download?family=Poppins"
$output = "poppins.zip"
Invoke-WebRequest -Uri $url -OutFile $output

# Extract
Expand-Archive -Path $output -DestinationPath "poppins_temp" -Force

# Copy ke assets/fonts
Copy-Item "poppins_temp/static/Poppins-Regular.ttf" "assets/fonts/"
Copy-Item "poppins_temp/static/Poppins-Medium.ttf" "assets/fonts/"
Copy-Item "poppins_temp/static/Poppins-SemiBold.ttf" "assets/fonts/"
Copy-Item "poppins_temp/static/Poppins-Bold.ttf" "assets/fonts/"
Copy-Item "poppins_temp/static/Poppins-ExtraBold.ttf" "assets/fonts/"

# Cleanup
Remove-Item "poppins.zip"
Remove-Item "poppins_temp" -Recurse -Force
```

## Verifikasi

Setelah file font sudah ada di `assets/fonts/`, jalankan:

```
flutter clean
flutter pub get
flutter run
```

## Struktur Folder yang Benar

```
LELESmart/
├── assets/
│   ├── fonts/
│   │   ├── Poppins-Regular.ttf
│   │   ├── Poppins-Medium.ttf
│   │   ├── Poppins-SemiBold.ttf
│   │   ├── Poppins-Bold.ttf
│   │   └── Poppins-ExtraBold.ttf
│   └── images/
│       └── lele_bg.png
└── ...
```
