# Hamyon — Android va iOS

Pul hisobi, qarzlar, ombor, vazifalar, taqvim, odatlar va maqsadlar — bitta native ilovada.
Bitta Flutter kodi → Android (APK/AAB) va iOS (IPA).

## Eski «Aqlli Hisobchi»dan nimasi yaxshi

| | Eski (Telegram mini-app) | 2.0 |
|---|---|---|
| Internetsiz | ❌ «Ma'lumotlarni yuklab bo'lmadi» | ✅ Hammasi telefonda (SQLite), internet bo'lsa — fon rejimida sinxron |
| Dizayn | Ikki xil uslub aralash | Yagona tizim, qorong'i va yorug' mavzu |
| Ovoz | Faqat serverda | Telefonning o'zida nutqni aniqlash + o'zbekcha tahlilchi (internetsiz) |
| Eslatma | Server qo'ng'irog'i | Lokal bildirishnoma — internetsiz ham ishlaydi |
| Ombor | Alohida | Sotuv → daromad, nasiya → qarz, kirim → xarajat avtomatik |
| Byudjet | Yo'q | Toifa bo'yicha oylik limit, oshsa ogohlantiradi |
| Qurilmalar | Bitta | Sinxron kaliti bilan bir nechta telefon |

## Talablar

- **Flutter 3.29+** (stable) — https://docs.flutter.dev/get-started/install
- Android uchun: Android Studio (Android SDK) va JDK 17
- iOS uchun: macOS + Xcode (va App Store'ga chiqarish uchun Apple Developer akkaunti)
- Python 3 (sozlash skripti uchun)

## Ishga tushirish

```bash
cd hamyon
python tool/setup.py        # android/ va ios/ papkalarini yaratadi, ruxsatlarni qo'shadi (bir marta)
flutter test                # o'zbekcha tahlilchi va formatlash testlari
flutter run                 # ulangan telefonda ochish
```

## APK yig'ish

```bash
flutter build apk --release --split-per-abi
```

Tayyor fayllar: `build/app/outputs/flutter-apk/`
- `app-arm64-v8a-release.apk` — deyarli barcha zamonaviy telefonlar uchun shu
- `app-armeabi-v7a-release.apk` — eski telefonlar

Bitta umumiy APK kerak bo'lsa: `flutter build apk --release` (hajmi kattaroq).

### Play Market uchun imzolash

Hozir release ham debug kaliti bilan imzolanadi (sinash uchun yetarli). Play Market uchun:

1. `keytool -genkey -v -keystore ~/hamyon.jks -keyalg RSA -keysize 2048 -validity 10000 -alias hamyon`
2. Rasmiy qo'llanma bo'yicha `android/key.properties` va `signingConfigs` ni qo'shing:
   https://docs.flutter.dev/deployment/android#sign-the-app
3. `flutter build appbundle` → `.aab` faylni Play Console'ga yuklang.

## iOS

```bash
open ios/Runner.xcworkspace   # Signing & Capabilities → Team tanlang
flutter build ipa
```

## GitHub orqali avtomatik APK

`.github/workflows/build.yml` tayyor: loyihani GitHub'ga `main` ga push qilsangiz, Actions APK'ni yig'adi
(Actions → oxirgi ishga tushish → Artifacts → `hamyon-apk`).

## Server (ixtiyoriy): sinxron va chekni AI bilan o'qish

Ilova serversiz to'liq ishlaydi. Server faqat (1) bir nechta qurilma o'rtasida sinxronlash/zaxira va
(2) chek suratini AI bilan o'qish uchun kerak.

```bash
cd backend
npm test
PORT=8080 ANTHROPIC_API_KEY=sk-ant-... node server.js
```

- Bog'liqliksiz Node 18+ (hech narsa o'rnatish shart emas)
- Ma'lumotlar `backend/data/` da har bir foydalanuvchi uchun alohida fayl
- `ANTHROPIC_API_KEY` bo'lmasa — sinxron ishlaydi, chek o'qish o'chiq bo'ladi
- `ANTHROPIC_MODEL` — model nomini almashtirish uchun

Ilovada: **Yana → Sozlamalar → Server manzili** ga `https://sizning-domen.uz` ni kiriting.
Boshqa telefonni ulash: birinchi telefondagi **Sinxron kaliti** ni nusxalab, ikkinchisiga kiriting.

> Productionda serverni HTTPS ortida (nginx/Caddy) ishga tushiring.

## Tuzilma

```
lib/
  main.dart               ilova kirishi, mavzu, lokalizatsiya
  core/                   dizayn tizimi (theme), pul/sana formatlari
  data/                   modellar, SQLite (offline-first, "dirty" bayroqli)
  state/store.dart        yagona holat + sinxron + AI chek
  ai/parser.dart          o'zbekcha matn/ovoz tahlilchisi (internetsiz)
  services/               lokal bildirishnomalar
  screens/                asosiy, moliya, qo'shish, rejalar, qarz, ombor, maqsad, sozlamalar
backend/
  server.js               sinxron (oxirgi yozuv g'olib) + /ai/receipt
  parser.js               tahlilchining JS nusxasi (testlar bilan)
tool/setup.py             platforma sozlamalari
```

## Ovoz bilan nimalarni tushunadi

| Aytasiz | Natija |
|---|---|
| «Taksi 15 ming» | Xarajat · Transport · 15 000 |
| «Tushlik 45 000», «non 8ming», «kofe 25k» | Xarajat, toifa avtomatik |
| «ijara bir yarim million» | 1 500 000 (so'z bilan ham) |
| «Oylik 8 million» | Daromad · Oylik |
| «Akmalga 500 ming berdim» | Qarz: Akmal sizga qarzdor |
| «Sardordan 1 mln qarz oldim» | Qarz: siz Sardorga qarzdorsiz |
| «akmal 200 ming qaytardi» | Akmalning ochiq qarziga to'lov |
| «Ertaga soat 3 da bankka borish» | Vazifa · ertaga 15:00 · eslatma |
| «30 daqiqadan keyin onamga qo'ng'iroq qilish» | Vazifa · 30 daqiqadan keyin |
| «juma kuni 18:30 uchrashuv» | Vazifa · juma 18:30 |

Har doim oldindan to'ldirilgan forma ochiladi — tekshirib, bitta bosish bilan saqlaysiz.

## Cheklovlar

- O'zbek tilida nutqni aniqlash telefondagi Google/Apple xizmatiga bog'liq. Telefonda o'zbek tili bo'lmasa,
  ilova avtomatik rus tiliga o'tadi; har doim matn bilan yozish ham mumkin.
- «Qo'ng'iroq qilib eslatish» (telefoniya) bu versiyada yo'q — o'rniga lokal bildirishnoma ishlatiladi.
- Valyuta kurslari qo'lda kiritiladi (Sozlamalar → Valyuta kurslari).
