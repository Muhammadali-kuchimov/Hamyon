#!/usr/bin/env python3
"""Hamyon: Play Market + App Store release uchun to'liq sozlash.

Ishga tushirish (loyiha ildizidan):
    pip install pillow
    python tool/release_setup.py

Nima qiladi:
  1. Ikonkalar va Play Market assetlarini yaratadi (assets/icon, store)
  2. pubspec.yaml ga flutter_launcher_icons sozlamasini qo'shadi
  3. android/key.properties asosida release imzolashni ulaydi (Kotlin/Groovy)
  4. iOS Info.plist ga ruxsat matnlarini qo'shadi
  5. .gitignore ni yangilaydi
  6. .github/workflows/build.yml ni yozadi

Skript takror ishga tushirilsa ham ikki marta qo'shmaydi.
"""
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path.cwd()

# ---------------------------------------------------------------- sozlamalar
APP_NAME = "Hamyon"
TAGLINE = "Xarajatlaringiz nazoratda"
ARTIFACT_PREFIX = "hamyon"

COLOR_BG = (16, 120, 90, 255)
COLOR_BG_DARK = (10, 84, 63, 255)
COLOR_BODY = (255, 255, 255, 255)
COLOR_FLAP = (232, 245, 240, 255)
COLOR_BUTTON = (16, 120, 90, 255)
ADAPTIVE_BG_HEX = "#10785A"

IOS_PERMISSIONS = {
    "NSMicrophoneUsageDescription": "Ovozli buyruqlar uchun mikrofon kerak.",
    "NSSpeechRecognitionUsageDescription": "Nutqni matnga aylantirish uchun kerak.",
    "NSCameraUsageDescription": "Chek rasmini olish uchun kamera kerak.",
    "NSPhotoLibraryUsageDescription": "Rasm tanlash uchun galereyaga ruxsat kerak.",
}

SIZE = 1024
ICON_DIR = ROOT / "assets" / "icon"
STORE_DIR = ROOT / "store"


def log(msg):
    print(f"  {msg}")


# ------------------------------------------------------------------ ikonkalar
def draw_wallet(draw, s, offset=(0, 0), body=COLOR_BODY, flap=COLOR_FLAP,
                button=COLOR_BUTTON):
    ox, oy = offset
    k = s / 1024

    def r(x0, y0, x1, y1):
        return [ox + x0 * k, oy + y0 * k, ox + x1 * k, oy + y1 * k]

    draw.rounded_rectangle(r(250, 290, 770, 420), radius=int(50 * k), fill=flap)
    draw.rounded_rectangle(r(200, 350, 824, 750), radius=int(80 * k), fill=body)
    draw.rounded_rectangle(r(560, 480, 860, 620), radius=int(70 * k), fill=flap)
    cx, cy, rad = 640, 550, 28
    draw.ellipse(r(cx - rad, cy - rad, cx + rad, cy + rad), fill=button)


def vertical_gradient(w, h, top, bottom):
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        color = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,)
        for x in range(w):
            px[x, y] = color
    return img


def wallet_layer(size, scale, **colors):
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    inner = int(size * scale)
    tmp = Image.new("RGBA", (inner, inner), (0, 0, 0, 0))
    draw_wallet(ImageDraw.Draw(tmp), inner, **colors)
    layer.paste(tmp, ((size - inner) // 2, (size - inner) // 2), tmp)
    return layer


def load_font(size):
    for path in (
        "C:/Windows/Fonts/arialbd.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
    ):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def make_icons():
    print("[1/6] Ikonkalar")
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    STORE_DIR.mkdir(parents=True, exist_ok=True)

    # Foydalanuvchi o'z rasmini qo'ygan bo'lsa, ustidan yozmaymiz
    if (ICON_DIR / "icon.png").exists() and (ICON_DIR / ".custom").exists():
        log("o'z ikonkangiz topildi (assets/icon/.custom), generatsiya o'tkazib yuborildi")
        full = Image.open(ICON_DIR / "icon.png").convert("RGBA")
    else:
        full = vertical_gradient(SIZE, SIZE, COLOR_BG, COLOR_BG_DARK)
        full.alpha_composite(wallet_layer(SIZE, 1.0))
        full.convert("RGB").save(ICON_DIR / "icon.png")
        wallet_layer(SIZE, 0.66).save(ICON_DIR / "icon_fg.png")
        black = (0, 0, 0, 255)
        wallet_layer(SIZE, 0.66, body=black, flap=black,
                     button=(0, 0, 0, 0)).save(ICON_DIR / "icon_mono.png")
        log("assets/icon/icon.png, icon_fg.png, icon_mono.png")

    full.convert("RGB").resize((512, 512), Image.LANCZOS).save(
        STORE_DIR / "play_icon_512.png", optimize=True)
    log("store/play_icon_512.png")

    fw, fh = 1024, 500
    banner = vertical_gradient(fw, fh, COLOR_BG, COLOR_BG_DARK)
    icon_size = 360
    banner.alpha_composite(wallet_layer(icon_size, 1.0),
                           (90, (fh - icon_size) // 2))
    d = ImageDraw.Draw(banner)
    d.text((500, 170), APP_NAME, font=load_font(96), fill=(255, 255, 255, 255))
    d.text((502, 290), TAGLINE, font=load_font(36), fill=COLOR_FLAP)
    banner.convert("RGB").save(STORE_DIR / "feature_graphic.png", optimize=True)
    log("store/feature_graphic.png")


# ------------------------------------------------------------------ pubspec
def patch_pubspec():
    print("[2/6] pubspec.yaml")
    path = ROOT / "pubspec.yaml"
    if not path.exists():
        log("pubspec.yaml topilmadi, o'tkazib yuborildi")
        return
    text = path.read_text(encoding="utf-8")

    if "flutter_launcher_icons:" in text:
        log("flutter_launcher_icons allaqachon bor")
        return

    # dev_dependencies ga paket qo'shish
    if "flutter_launcher_icons" not in text:
        if re.search(r"^dev_dependencies:\s*$", text, re.M):
            text = re.sub(
                r"^(dev_dependencies:\s*\n)",
                r"\1  flutter_launcher_icons: ^0.14.1\n",
                text, count=1, flags=re.M)
        else:
            text += "\ndev_dependencies:\n  flutter_launcher_icons: ^0.14.1\n"

    text = text.rstrip() + f"""

flutter_launcher_icons:
  android: true
  ios: true
  image_path: "assets/icon/icon.png"
  adaptive_icon_background: "{ADAPTIVE_BG_HEX}"
  adaptive_icon_foreground: "assets/icon/icon_fg.png"
  adaptive_icon_monochrome: "assets/icon/icon_mono.png"
  remove_alpha_ios: true
"""
    path.write_text(text, encoding="utf-8")
    log("flutter_launcher_icons qo'shildi")


# ------------------------------------------------------------ android imzolash
KTS_BLOCK = """
// --- release imzolash (release_setup.py) ---
val keystoreProperties = java.util.Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(java.io.FileInputStream(keystorePropertiesFile))
}
"""

KTS_SIGNING = """    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }
"""

GROOVY_BLOCK = """
// --- release imzolash (release_setup.py) ---
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}
"""

GROOVY_SIGNING = """    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
"""


def patch_gradle():
    print("[3/6] Android release imzolash")
    kts = ROOT / "android" / "app" / "build.gradle.kts"
    groovy = ROOT / "android" / "app" / "build.gradle"
    if kts.exists():
        path, is_kts = kts, True
    elif groovy.exists():
        path, is_kts = groovy, False
    else:
        log("android/app/build.gradle(.kts) topilmadi. Avval `flutter create` kerak")
        return

    text = path.read_text(encoding="utf-8")
    if "release_setup.py" in text:
        log("imzolash allaqachon ulangan")
        return

    block = KTS_BLOCK if is_kts else GROOVY_BLOCK
    signing = KTS_SIGNING if is_kts else GROOVY_SIGNING

    # properties yuklash blokini android { dan oldin qo'yamiz
    m = re.search(r"^android\s*\{", text, re.M)
    if not m:
        log("android { bloki topilmadi, qo'lda sozlash kerak")
        return
    text = text[:m.start()] + block.lstrip("\n") + "\n" + text[m.start():]

    # signingConfigs ni android { ichiga qo'shamiz
    m = re.search(r"^android\s*\{\s*\n", text, re.M)
    text = text[:m.end()] + signing + text[m.end():]

    # release buildType ni release kalitga ulaymiz
    if is_kts:
        text = re.sub(
            r"signingConfig\s*=\s*signingConfigs\.getByName\(\"debug\"\)",
            'signingConfig = if (keystorePropertiesFile.exists()) '
            'signingConfigs.getByName("release") '
            'else signingConfigs.getByName("debug")',
            text)
    else:
        text = re.sub(
            r"signingConfig\s+signingConfigs\.debug",
            "signingConfig keystorePropertiesFile.exists() "
            "? signingConfigs.release : signingConfigs.debug",
            text)

    path.write_text(text, encoding="utf-8")
    log(f"{path.relative_to(ROOT)} yangilandi")
    if "keystorePropertiesFile.exists()" not in text.split("buildTypes")[-1]:
        log("OGOHLANTIRISH: buildTypes.release dagi signingConfig qatorini "
            "qo'lda tekshiring")


# ---------------------------------------------------------------- iOS plist
def patch_info_plist():
    print("[4/6] iOS Info.plist")
    path = ROOT / "ios" / "Runner" / "Info.plist"
    if not path.exists():
        log("ios/Runner/Info.plist topilmadi, o'tkazib yuborildi")
        return
    text = path.read_text(encoding="utf-8")
    added = []
    for key, desc in IOS_PERMISSIONS.items():
        if f"<key>{key}</key>" in text:
            continue
        entry = f"\t<key>{key}</key>\n\t<string>{desc}</string>\n"
        text = text.replace("</dict>\n</plist>", entry + "</dict>\n</plist>")
        added.append(key)
    # ATS: HTTPS bo'lmasa ham ishlashi uchun emas, faqat bayroq qo'shilmaydi
    path.write_text(text, encoding="utf-8")
    log(f"qo'shildi: {', '.join(added) if added else 'hammasi allaqachon bor'}")


# ---------------------------------------------------------------- .gitignore
def patch_gitignore():
    print("[5/6] .gitignore")
    path = ROOT / ".gitignore"
    existing = path.read_text(encoding="utf-8") if path.exists() else ""
    wanted = ["*.jks", "key.properties", "*.p12", "*.p8",
              "*.mobileprovision", "ios/ExportOptions.plist"]
    missing = [w for w in wanted if w not in existing.splitlines()]
    if missing:
        with path.open("a", encoding="utf-8") as f:
            f.write("\n# release sirlar (release_setup.py)\n")
            f.write("\n".join(missing) + "\n")
    log(f"qo'shildi: {', '.join(missing) if missing else 'hammasi allaqachon bor'}")


# ----------------------------------------------------------------- workflow
WORKFLOW = """name: Build

on:
  workflow_dispatch:
  push:
    branches: [main]
    tags: ['v*']
  pull_request:

jobs:
  backend:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with:
          python-version: '3.12'
      - run: |
          if [ -f backend/requirements.txt ]; then
            pip install -r backend/requirements.txt
          fi
      - run: python -m compileall -q backend

  android:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true
      - uses: actions/setup-python@v5
        with:
          python-version: '3.12'
      - run: pip install pillow
      - run: |
          if [ -f tool/setup.py ]; then python3 tool/setup.py; fi
      - run: python3 tool/release_setup.py
      - run: flutter pub get
      - run: dart run flutter_launcher_icons
      - run: flutter analyze
      - run: flutter build apk --release --split-per-abi
      - uses: actions/upload-artifact@v4
        with:
          name: __PREFIX__-apk
          path: build/app/outputs/flutter-apk/*.apk
          if-no-files-found: error

  android-release:
    if: startsWith(github.ref, 'refs/tags/v') || github.event_name == 'workflow_dispatch'
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true
      - uses: actions/setup-python@v5
        with:
          python-version: '3.12'
      - run: pip install pillow
      - run: |
          if [ -f tool/setup.py ]; then python3 tool/setup.py; fi
      - run: python3 tool/release_setup.py
      - run: flutter pub get
      - run: dart run flutter_launcher_icons
      - name: Keystore ni tiklash
        env:
          KEYSTORE_B64: ${{ secrets.KEYSTORE_BASE64 }}
          KS_PASS: ${{ secrets.KEYSTORE_PASSWORD }}
          K_PASS: ${{ secrets.KEY_PASSWORD }}
          K_ALIAS: ${{ secrets.KEY_ALIAS }}
        run: |
          echo "$KEYSTORE_B64" | base64 -d > android/app/upload-keystore.jks
          printf "storePassword=%s\\nkeyPassword=%s\\nkeyAlias=%s\\nstoreFile=upload-keystore.jks\\n" \\
            "$KS_PASS" "$K_PASS" "$K_ALIAS" > android/key.properties
      - run: flutter build appbundle --release --build-number=${{ github.run_number }}
      - uses: actions/upload-artifact@v4
        with:
          name: __PREFIX__-aab
          path: build/app/outputs/bundle/release/app-release.aab
          if-no-files-found: error
      - uses: actions/upload-artifact@v4
        with:
          name: play-store-assets
          path: store/
          if-no-files-found: error

  ios:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true
      - uses: actions/setup-python@v5
        with:
          python-version: '3.12'
      - run: pip3 install pillow
      - run: |
          if [ -f tool/setup.py ]; then python3 tool/setup.py; fi
      - run: python3 tool/release_setup.py
      - run: flutter pub get
      - run: dart run flutter_launcher_icons
      - run: flutter build ios --release --no-codesign
      - run: |
          cd build/ios/iphoneos
          zip -r Runner.app.zip Runner.app
      - uses: actions/upload-artifact@v4
        with:
          name: __PREFIX__-ios-unsigned
          path: build/ios/iphoneos/Runner.app.zip
          if-no-files-found: error

  ios-release:
    if: startsWith(github.ref, 'refs/tags/v') || github.event_name == 'workflow_dispatch'
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true
      - uses: actions/setup-python@v5
        with:
          python-version: '3.12'
      - run: pip3 install pillow
      - run: |
          if [ -f tool/setup.py ]; then python3 tool/setup.py; fi
      - run: python3 tool/release_setup.py
      - run: flutter pub get
      - run: dart run flutter_launcher_icons
      - name: Sertifikat va profilni o'rnatish
        env:
          CERT_P12: ${{ secrets.IOS_CERT_P12_BASE64 }}
          CERT_PASS: ${{ secrets.IOS_CERT_PASSWORD }}
          PROFILE: ${{ secrets.IOS_PROFILE_BASE64 }}
        run: |
          KEYCHAIN=$RUNNER_TEMP/build.keychain
          security create-keychain -p "tmp" $KEYCHAIN
          security set-keychain-settings -lut 21600 $KEYCHAIN
          security unlock-keychain -p "tmp" $KEYCHAIN
          echo "$CERT_P12" | base64 -d > $RUNNER_TEMP/cert.p12
          security import $RUNNER_TEMP/cert.p12 -P "$CERT_PASS" -A -t cert -f pkcs12 -k $KEYCHAIN
          security list-keychain -d user -s $KEYCHAIN
          security set-key-partition-list -S apple-tool:,apple: -s -k "tmp" $KEYCHAIN
          mkdir -p ~/Library/MobileDevice/Provisioning\\ Profiles
          echo "$PROFILE" | base64 -d > ~/Library/MobileDevice/Provisioning\\ Profiles/app.mobileprovision
      - name: ExportOptions.plist yaratish
        run: |
          PROFILE_NAME=$(security cms -D -i ~/Library/MobileDevice/Provisioning\\ Profiles/app.mobileprovision | plutil -extract Name raw -)
          BUNDLE_ID=$(grep -m1 PRODUCT_BUNDLE_IDENTIFIER ios/Runner.xcodeproj/project.pbxproj | sed 's/.*= //;s/;//')
          cat > ios/ExportOptions.plist <<EOF
          <?xml version="1.0" encoding="UTF-8"?>
          <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
          <plist version="1.0">
          <dict>
            <key>method</key><string>app-store</string>
            <key>teamID</key><string>${{ secrets.IOS_TEAM_ID }}</string>
            <key>signingStyle</key><string>manual</string>
            <key>provisioningProfiles</key>
            <dict><key>$BUNDLE_ID</key><string>$PROFILE_NAME</string></dict>
          </dict>
          </plist>
          EOF
      - run: |
          flutter build ipa --release \\
            --build-number=${{ github.run_number }} \\
            --export-options-plist=ios/ExportOptions.plist
      - uses: actions/upload-artifact@v4
        with:
          name: __PREFIX__-ipa
          path: build/ios/ipa/*.ipa
          if-no-files-found: error
      - name: TestFlight ga yuklash
        env:
          KEY_ID: ${{ secrets.APPSTORE_KEY_ID }}
          ISSUER_ID: ${{ secrets.APPSTORE_ISSUER_ID }}
          KEY_B64: ${{ secrets.APPSTORE_KEY_BASE64 }}
        run: |
          mkdir -p ~/.appstoreconnect/private_keys
          echo "$KEY_B64" | base64 -d > ~/.appstoreconnect/private_keys/AuthKey_$KEY_ID.p8
          xcrun altool --upload-app --type ios \\
            --file build/ios/ipa/*.ipa \\
            --apiKey $KEY_ID --apiIssuer $ISSUER_ID
"""


def write_workflow():
    print("[6/6] GitHub Actions workflow")
    path = ROOT / ".github" / "workflows" / "build.yml"
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists():
        backup = path.with_suffix(".yml.bak")
        backup.write_text(path.read_text(encoding="utf-8"), encoding="utf-8")
        log(f"eski fayl zaxiralandi: {backup.name}")
    path.write_text(WORKFLOW.replace("__PREFIX__", ARTIFACT_PREFIX),
                    encoding="utf-8")
    log(".github/workflows/build.yml yozildi")


# --------------------------------------------------------------------- main
def main():
    if not (ROOT / "pubspec.yaml").exists():
        print("Xato: skriptni Flutter loyihasi ildizidan ishga tushiring "
              "(pubspec.yaml shu yerda bo'lishi kerak).")
        sys.exit(1)

    print(f"{APP_NAME}: release sozlash boshlandi\n")
    make_icons()
    patch_pubspec()
    patch_gradle()
    patch_info_plist()
    patch_gitignore()
    write_workflow()

    print("\nTayyor. Keyingi qadamlar:")
    print("  1. GitHub Secrets ni to'ldiring (KEYSTORE_*, IOS_*, APPSTORE_*)")
    print("  2. git add . && git commit -m \"Release sozlash\" && git push")
    print("  3. Release uchun: git tag v1.0.0 && git push origin v1.0.0")
    print("  4. store/ papkasidagi rasmlarni Play Console ga yuklang")


if __name__ == "__main__":
    main()
