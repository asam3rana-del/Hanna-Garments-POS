# Hanna Garments (Flutter) — Hanna Solutions

Ready-made garments ki dukaan ka POS: Android + Windows. Hanna Software Series ki **alag app**:
Android `com.hannasolutions.garments`, Windows data `%APPDATA%\Hanna Solutions\Hanna Garments`,
installer `HannaGarments-Setup.exe` (apna AppId). Series ki baqi apps ke saath ek hi phone / PC par chal sakti hai.
Base: Hanna Footwear. Yahi modules Hanna Business mein bhi "Garments Shop" ke naam se hain.

## Garments modules
- **Garment Articles:** article, brand, Gents / Ladies / Boys / Girls / Baby, qism, rang aur sizes (S-5XL, kamar, collar,
  bachon ke saal / mahine, free size). Har rang x size alag item: apna barcode (`G…`) aur stock.
- **Purchase › By article:** poora chart ek dafa; **Fill by set** (S1 M2 L2 XL1 x set).
- **Size Stock, best sellers, Old Stock & Profit (season sale), Size Exchange (Admin), barcode stickers.**
- Baqi: sale / return, parties (khata), expenses, workers, day book, reports, backup, cloud sync, printer, license.

Item ka `searchTag`: `grm|article|color|size|gender|brand`. Garments ki pehchan (sizes, qismen, alfaz): `lib/models/sized_kind.dart`.
Engine ke naam `Shoe...` jaan boojh kar wahi hain (`lib/models/shoe.dart`, `lib/db/shoe_repository.dart`, `lib/screens/shoe_*.dart`),
taake Footwear / Business ka fix seedha yahan aa sake. Guide: `docs/GARMENTS_GUIDE.md`. Tests: `test/garments_test.dart`.

License (offline, device-bound, Ed25519 + 7 din trial): `docs/LICENSE_GUIDE.md`. Is app ki **apni** key hai (prefix `HGM1`),
Doosri apps ki key / license yahan nahi chalta. Private key `hanna_garments_license_private.key` repo mein kabhi na daalein.

## Design — "Ivory & Maroon" (HD premium)
- Ivory surfaces + maroon accent (light `#7A1F33`, default; dark `#F0D9AE`) aur gold.
- Rang ek jagah: `lib/theme/theme_manager.dart` (`AppPalette` light/dark, `heroTop/heroBottom`, `gold` = gehre surfaces
  ka gold accent, `onAccent`). Component theme: `lib/theme/app_theme.dart`.
- Premium parts: `lib/widgets/shoe_premium.dart` (hero, pills, KPI tiles), `premium_header.dart`, logo + `GarmentMark`
  `hanna_garments_logo.dart`.
- App icon (HD, series ka andaaz: ivory + gold ring + gold H + maroon waistcoat): `app_icon/` (SVG master + Android / iOS PNG)
  aur `windows_assets/app_icon.ico`.

## Folder structure
- `lib/` — app (screens, db, sync, backup, services, models, utils, widgets, theme, license, desktop)
- `test/` — Dart tests (`flutter test`)
- `firebase/` — Firestore rules / indexes (cloud sync) + `rules-tests/`
- `tools/` — `android_fix.sh` (CI: Android native hissa, signing), `license/` (license key generator), `import_zip.sh`,
  `check_root.sh`, `make_legacy_fixtures.py`, privacy / rules deploy scripts
- `docs/` — license, setup, cloud sync, device roles, backup, expiry, app rules
- `web_public/` — privacy policy page
- `.github/workflows/` — `build.yml` (analyze + test, Android APK/AAB, Windows exe; iOS band), `import-zip.yml`, `firebase-rules-test.yml`

`android/`, `ios/`, `windows/` repo mein nahi; CI `flutter create` se banata hai.

## Build (GitHub Actions)
- **Build** workflow: Actions › Build › Run workflow (aur `main` par push). Pehle Analyze + Test, phir Android / iOS / Windows.
- Flutter version `build.yml` ke `FLUTTER_VERSION` mein (abhi 3.47.x).
- Android secrets: `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD` (alias `ahkey`) — inhi se update hoti rehti hai.
- `pubspec.lock` repo mein hai; CI lock check karta hai.

## Windows (PC)
- Artifact: `HannaGarments-Setup.exe` (installer) aur `Hanna-Garments-POS-windows.zip` (portable).
- VC++ runtime bundle, Windows 10/11 64-bit, admin ki zaroorat nahi, ek waqt mein ek hi app (DB mehfooz).
- Data `%APPDATA%\Hanna Solutions\Hanna Garments` — uninstall / update par nahi mitta; naam **kabhi na badlein**.
- PC par: sidebar menu, text size (Ctrl + / −), shortcuts (F1). Bluetooth printer / notifications / background sync nahi.

## Code zip se update
Zip mein ek wrapper folder; repo root par `.zip` daalein to `import-zip.yml` unzip karke files add / overwrite karta hai
(`.github/` ko haath nahi lagata). Phir Build chalayein.

## Checks
`flutter analyze && flutter test`, aur `bash tools/check_root.sh`.
