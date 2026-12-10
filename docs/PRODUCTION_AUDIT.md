# HAMYON — Production texnik audit

Sana: 2026-12-10
Tekshirilgan branch: `main`
Audit uchun yaratilgan ishchi branch: `feat/production-audit-voice-telegram`

## 1. Audit doirasi va cheklovlar

GitHub repositorydagi mavjud manba fayllari, workflow konfiguratsiyasi, ochiq PR #1 va 2026-12-09 dagi Android Actions build loglari ko'rib chiqildi. Ushbu audit statik kod ko'rigi va GitHub CI dalillariga asoslangan. Haqiqiy Android/iOS qurilmasida mikrofon, STT aniqligi, TTS, tarmoq yuklamasi yoki App Store/Play Store release sinovi bu bosqichda bajarilmadi.

## 2. Tasdiqlangan topilmalar

### P0 — Android release build bloklangan

- `.github/workflows/build.yml` main branchda `flutter test` va `flutter build apk --release --split-per-abi` bajaradi.
- 2026-12-09 dagi GitHub Actions run #12 (run ID: 48343811739) Android compile bosqichida to'xtagan.
- Logdagi aniq xato: `lib/state/store.dart:111` da `subscription.isTrialActive` chaqiriladi, ammo main branchdagi `lib/data/subscription.dart` modelida bu getter yo'q.
- Ochiq Draft PR #1 (`feat/store-release-subscriptions`) ushbu getter va obuna funksiyalarini qo'shadi. Lekin PR faqat bitta getterdan iborat emas: backend obuna tekshiruvi, purchase flow, paywall, Android signing va boshqa o'zgarishlarni ham qamrab oladi.
- Qaror: PR #1 ni avtomatik merge qilmaslik. Diff, dependency lockfile, server receipt verification va testlar alohida tekshirilsin.

### P1 — Voice capture yakunlash holati ishonchsiz

Fayl: `lib/screens/add_sheet.dart`

- `onStatus` ichida `done` yoki `notListening` kelishi bilan mavjud `_words` darhol submit qilinadi.
- `onResult` ichida `finalResult` kelganda ham submit qilinadi.
- Status callback va final result callback tartibi kafolatlanmagan; natijada oxirgi transcript kelishidan oldin qisman matn yuborilishi yoki ikki xil yakunlash yo'li to'qnashishi mumkin.
- `initialize` muvaffaqiyatsiz bo'lsa, foydalanuvchiga faqat umumiy ruxsat xabari ko'rsatiladi; speech service mavjud emasligi, ruxsat rad etilishi va qurilma xatosi ajratilmaydi.
- Locale tanlash `uz` ni, keyin `ru` ni qidiradi. Qurilmada mos locale bo'lmasa, `localeId: null` bilan platformaning standart tiliga qaytadi. Bu o'zbekcha tanishni kafolatlamaydi.
- Ovoz faqat qurilma/platforma STT xizmatiga bog'langan; server STT fallback yoki Telegram voice pipeline mavjud emas.
- Qaror: alohida VoiceController/VoiceService, aniq listening state machine, final-result asosida yakunlash, timeout/cancel/retry, locale diagnostikasi va real qurilma testlari.

### P1 — Backend hozircha kichik hajmli JSON-file storage

Fayl: `backend/server.js`

- Har bir token uchun JSON fayl ishlatiladi va xotirada cache qilinadi.
- Bu sodda deployment uchun qulay, ammo bir nechta process/instance, parallel yozish, backup/restore va katta hajm uchun ishonchli transaction mexanizmi emas.
- Sync endpoint oxirgi yozuv g'olib (LWW) strategiyasidan foydalanadi; konfliktlar, bir xil timestamp va qurilmalararo clock drift alohida test qilinishi kerak.
- Token bearer credential sifatida ishlatiladi. Tokenni saqlash, almashtirish, bekor qilish va account lifecycle alohida boshqarilmaydi.
- Qaror: mavjud API kontraktini saqlagan holda PostgreSQL migratsiya dizayni, schema/version, transaction va migration/rollback rejasi tayyorlash. Migratsiya testlanganidan keyin amalga oshiriladi.

### P1 — CORS va transport xavfsizligi productionga tayyor emas

- `backend/server.js` javoblarida `access-control-allow-origin: *` qo'yilgan.
- `android/app/src/main/AndroidManifest.xml` ichida `android:usesCleartextTraffic="true"` mavjud.
- README serverni HTTPS reverse proxy ortida ishlatishni tavsiya qiladi, ammo bu talab konfiguratsiya bilan majburlanmagan.
- Qaror: aniq web origin allowlist, production HTTPS, lokal development uchun alohida cleartext sozlamasi va release manifest tekshiruvi.

### P1 — Sinxronlash kaliti va account linking

- Mobil ilova `syncKey` ni SharedPreferences orqali saqlaydi va `Authorization: Bearer` sifatida yuboradi.
- Hozirgi modelda Telegram account linking, bir martalik kod, expiry, unlink/revoke va account session modeli yo'q.
- Qaror: mavjud offline-first ishlashni buzmasdan secure storage migratsiyasi va Telegram uchun bir martalik, qisqa muddatli, bir martalik ishlatiladigan link token.

### P2 — CI/CD qamrovi yetarli emas

- Main branch workflow Android APK va backend testlarini ishga tushirishga mo'ljallangan.
- Workflowda `flutter analyze` yo'q.
- Main branch workflowda iOS macOS build/release job yo'q.
- README Codemagic iOS build jarayonini ham tilga oladi; bu alohida pipeline sifatida tekshirilishi kerak.
- Qaror: Flutter analyze/test, backend test, Android APK/AAB va iOS simulator/archive build bosqichlarini alohida workflowlarga ajratish. Signing secrets bo'lmasa, signed release jobni aniq skip qilish.

### P2 — Telegram integratsiyasi mavjud emas

- Ko'rilgan main branch backend va Flutter kodida Telegram bot, webhook, bot token konfiguratsiyasi yoki Telegram identity linking moduli topilmadi.
- Qaror: Telegram botni backendga alohida adapter sifatida qo'shish; bot hech qachon to'g'ridan-to'g'ri databasega yozmasin, faqat authenticated Hamyon API orqali ishlasin.

## 3. Mavjud kuchli tomonlar

- Flutter ilova Android va iOS uchun bitta codebase.
- SQLite asosidagi offline-first model mavjud.
- O'zbekcha lokal parser va Dart/JavaScript parser testlari mavjud.
- Moliyaviy yozuvlar formaga o'tkazilib, foydalanuvchi tekshirgandan keyin saqlanadi.
- iOS Info.plist ichida microphone va speech recognition usage description mavjud.
- Android manifestda RECORD_AUDIO ruxsati mavjud.
- Backend testlarida bearer token bo'lmagan so'rov rad etilishi va tokenlararo ma'lumot izolyatsiyasi tekshiriladi.

## 4. Keyingi tekshiruv talab qiladigan masalalar

- Android runtime permission va OEM speech recognition availability.
- iOS speech permission, supported locales va real device recognition.
- `speech_to_text` package 7.0.0 API behavior on target Flutter stable.
- Parser accuracy: Uzbek colloquial speech, mixed Uzbek/Russian, currency/number ambiguity.
- Sync conflict behavior across two devices with clock skew.
- Backup restore and data migration.
- Anthropic API timeout, retry, model availability, receipt payload validation and spend limits.
- Purchase verification correctness in PR #1.
- Privacy policy, terms, data retention and deletion/export flows.

## 5. Tavsiya etilgan ustuvorlik

1. P0: PR #1 diffni tekshirish va main build xatosini minimal xavfsiz patch bilan tuzatish.
2. P1: Voice lifecycle bugini tuzatish va testlanadigan service qatlamini yaratish.
3. P1: Backend transport/CORS va credential risklarini kamaytirish.
4. P1: Telegram bot + secure account linking.
5. P1: PostgreSQL migratsiya va sync conflict tests.
6. P2: Web kabinet va monitoring.
7. P2: iOS/Android release pipeline va production checklist.

## 6. O'zgartirish siyosati

Ushbu audit commitida runtime kod o'zgartirilmagan. Keyingi implementatsiya har bir kichik bosqich uchun testlar bilan alohida commit qilinadi; `main` ga to'g'ridan-to'g'ri push yoki avtomatik merge qilinmaydi.
