# KOReader-iOS (v2026.07.1)

iPhone ve iPad (iOS 15+, ARM64) için gerçek **KOReader** portu — **SDL3 (Metal / UIKit)** + **LuaJIT (JIT kapalı / interpreter modu)** + **iOS Native Köprüsü (`IOSBridge`)** + **GitHub Actions otomatik `.ipa` derleme**.

## APK Dosyaları Hakkında (`arm` vs `arm64`)

- `koreader-android-arm-v2026.07.1.apk` ve `koreader-android-arm64-v2026.07.1.apk` içindeki `.so` kütüphaneleri (`libkoreader-monolibtic.so`, `libluajit.so`) Android Linux ELF formatındadır; bu nedenle doğrudan iOS'ta (Mach-O) çalıştırılamaz.
- Ancak her iki APK içindeki `assets/module/koreader.7z` arşivi **platformdan bağımsız `v2026.07.1` Lua arayüzünü (`frontend/`), eklentileri, fontları ve dil dosyalarını** içerir. `scripts/extract-apk-assets.sh` bu içeriği çıkarıp iOS cihaz sürücüsüyle (`ios/lua/`) birleştirir.
- Native C/C++ motorları (MuPDF, crengine, DjVuLibre, FreeType, HarfBuzz, SQLite3, OpenSSL, LuaJIT no-JIT, SDL3) macOS / GitHub Actions üzerinde [`hezi/koreader-base-ios`](https://github.com/hezi/koreader-base-ios) (`make TARGET=ios`) ile iOS ARM64 (`libkoreader-monolibtic.dylib` + `libSDL3.dylib`) olarak derlenir.

## Proje Yapısı

- `project.yml` — XcodeGen proje tanımı (`KOReader.xcodeproj`)
- `ios/Info.plist` — EPUB, PDF, DJVU, FB2, MOBI, AZW3, CBZ, CBR dosya ilişkileri + iOS Dosyalar (Files) uygulaması paylaşımı (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`)
- `ios/src/main.m` — `SDL3` + `LuaJIT` iOS başlatıcısı (`KO_HOME=~/Documents/koreader`, `SDL_FULLSCREEN=1`)
- `ios/src/IOSBridge.h`, `ios/src/IOSBridge.m` — LuaJIT FFI üzerinden çağrılan native UIKit köprüsü:
  - Dynamic Island / Çentik (Safe Area) hesaplama
  - Ekran parlaklığı (`UIScreen.brightness` ↔ KOReader frontlight)
  - Pil durumu ve şarj bilgisi (`UIDevice`)
  - Ekranı açık tutma (`idleTimerDisabled`)
  - Titreşim / Haptic Feedback (`UIImpactFeedbackGenerator`)
  - Native iOS Dosyalar / iCloud kitap içe aktarma (`UIDocumentPickerViewController`)
  - Native paylaşım menüsü (`UIActivityViewController`) ve Apple Sözlük (`UIReferenceLibraryViewController`)
- `ios/lua/ios.lua`, `ios/lua/llapp_main_ios.lua`, `ios/lua/frontend/device/ios/` — KOReader iOS cihaz ve güç yönetimi katmanı
- `scripts/` — `extract-apk-assets.sh`, `build-deps-ios.sh`, `package-ipa.sh`
- `.github/workflows/build-ios.yml` — GitHub Actions macOS runner ile otomatik imzasız `.ipa` derleme

## GitHub Actions ile `.ipa` Derleme (Windows'tan)

1. `KOReader-iOS` klasörünü yeni bir GitHub reposuna gönderin:
   ```bash
   cd KOReader-iOS
   git init
   git add .
   git commit -m "Initial KOReader iOS port"
   git branch -M main
   git remote add origin https://github.com/<KULLANICI_ADIN>/<REPO_ADIN>.git
   git push -u origin main
   ```
2. GitHub reposunda **Actions → Build KOReader iOS IPA → Run workflow** butonuna tıklayın:
   - **`hezi-upstream` (Önerilen):** `hezi/koreader-ios` + `hezi/koreader-base-ios` üzerinden tam iOS derlemesi yapıp `.ipa` üretir.
   - **`custom-xcodegen`:** Bu repodaki `IOSBridge.m` + `device/ios/device.lua` + `v2026.07.1` APK Lua frontend'i ile `.ipa` üretir.
3. Derleme bittiğinde **Artifacts → `KOReader-iOS-IPA`** dosyasını indirin ve içinden `.ipa` dosyasını çıkarın.

## iPhone / iPad'e Kurulum (AltStore / SideStore / Sideloadly)

- **Sideloadly (Windows'tan en kolayı):** iPhone'u USB ile bağlayın, `.ipa` dosyasını Sideloadly'ye sürükleyin, Apple ID'nizle imzalayıp yükleyin.
- **AltStore / SideStore:** `.ipa` dosyasını iPhone'a aktarın → AltStore/SideStore içinden `+` ile yükleyin.
- **Kitap ve Eklenti Ekleme:** iPhone'da **Dosyalar (Files) → iPhone'umda → KOReader** klasörüne doğrudan `.epub`, `.pdf` kitaplarınızı, `koreader/plugins/` içine `.koplugin` eklentilerinizi ve `koreader/patches/` içine Lua yamalarınızı kopyalayabilirsiniz.
