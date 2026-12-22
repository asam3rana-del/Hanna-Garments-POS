# Hanna Garments — app icon

Hanna Software Series ka Garments icon (HD, series ka andaaz): ivory radial background (`#FFFDF7 → #D9BF92`),
patli gold ring, gold "H" ke sutoon (metallic gradient, halka saya), beech mein maroon waistcoat. Har series app: apna rang + gold ring + gold H + beech mein product ka nishaan.
Android adaptive foreground mein ring + H 74% par (gol launcher par na kate).

- `hanna_garments_icon.svg` — poora icon (master). `hanna_garments_foreground.svg` — bina background (Android adaptive).
- `android/` — CI (`build.yml` › Set Android app icon) `android/app/src/main/res/` mein copy karta hai; adaptive background `#F3E6CC`.
- `ios/icon_<px>.png` — CI AppIcon.appiconset ki har PNG ko usi size se badalta hai (alpha nahi, background `#F3E6CC`).
- Windows: `../windows_assets/app_icon.ico` (16–256 px).
- App ke andar (About / License / Settings) wahi logo `lib/widgets/hanna_garments_logo.dart` mein CustomPaint se.

Icon badalna ho to SVG badal kar ye PNG/ICO dobara banayein (rsvg-convert + ImageMagick).
