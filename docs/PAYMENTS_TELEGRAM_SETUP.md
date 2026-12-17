# Hamyon — obuna, to‘lov va Telegram integratsiyasi

## 1. Ishlash modeli

Hamyon ma'lumotlarni lokal SQLite bazasida saqlaydi. Premium huquqi serverda tasdiqlanadi va GET /billing/me orqali ilovaga sinxronlanadi.

- Web checkout: Click Shop API yoki Payme Merchant API.
- Android ilovasi: Google Play Billing.
- iOS ilovasi: Apple In-App Purchase.
- Telegram: foydalanuvchi hisobini bir martalik kod bilan bog‘lash va obuna xabarnomalari.

Google Play yoki App Store orqali tarqatiladigan ilovalarda raqamli funksiyalar obunasi tegishli do‘konning billing qoidalariga muvofiq sotiladi. Click/Payme checkout veb-versiya uchun beriladi; mobil do‘kon ilovalarida mahalliy IAP ishlatiladi.

## 2. Narxlar

Narxlar kodga qotirib yozilmagan. Server muhitida quyidagilarni belgilang:

- HAMYON_PREMIUM_MONTHLY_UZS — 30 kunlik tarif narxi, UZS butun son.
- HAMYON_PREMIUM_YEARLY_UZS — 365 kunlik tarif narxi, UZS butun son.

Production narxini merchant shartnomasi va App Store / Play Console narxlariga moslang.

## 3. Click Shop API

Click merchant kabinetidan CLICK_SERVICE_ID, CLICK_MERCHANT_ID va CLICK_SECRET_KEY oling.

Prepare va Complete callback manzillarini quyidagicha sozlang:

https://YOUR_DOMAIN/billing/click

Server action=0 ni Prepare, action=1 ni Complete sifatida qabul qiladi. Har ikkala bosqichda MD5 sign_string tekshiriladi. Buyurtma faqat Complete muvaffaqiyatli kelganda Premiumga aylantiriladi.

Ixtiyoriy: CLICK_RETURN_URL — to‘lovdan keyin qaytish manzili.

## 4. Payme Merchant API

Payme Business kabinetidan PAYME_MERCHANT_ID va PAYME_KEY qiymatlarini oling.

Callback URL:

https://YOUR_DOMAIN/billing/payme

Endpoint JSON-RPC metodlarini qabul qiladi: CheckPerformTransaction, CreateTransaction, PerformTransaction, CancelTransaction, CheckTransaction va GetStatement. Payme summasi tiyinlarda tekshiriladi (UZS × 100).

## 5. Google Play Billing

Play Console’da ilovani uz.hamyon package name bilan ro‘yxatdan o‘tkazing va auto-renewable subscription mahsulotlarini yarating:

- uz.hamyon.premium.monthly
- uz.hamyon.premium.yearly

Google Cloud’da Android Publisher API’ni yoqing. Service account yarating va unga Play Console’da kerakli ruxsatlarni bering. JSON credentialni server secret sifatida saqlang:

- GOOGLE_PLAY_PACKAGE_NAME=uz.hamyon
- GOOGLE_PLAY_SERVICE_ACCOUNT_JSON
- GOOGLE_PLAY_MONTHLY_PRODUCT_ID
- GOOGLE_PLAY_YEARLY_PRODUCT_ID

Server xarid tokenini Google Play Developer API Subscriptionsv2 orqali tekshiradi. Ilova yuborgan “to‘lov muvaffaqiyatli” degan xabar Premium berish uchun yetarli emas.

## 6. Apple App Store In-App Purchase

App Store Connect’da bundle ID uz.hamyon bilan ilovani yarating va auto-renewable subscription mahsulotlarini qo‘shing:

- uz.hamyon.premium.monthly
- uz.hamyon.premium.yearly

Serverga Apple PKI sahifasidan olingan Apple Root CA sertifikatlarining DER formatdagi baytlarini Base64 ko‘rinishida JSON array sifatida kiriting:

- APPLE_BUNDLE_ID=uz.hamyon
- APPLE_APP_ID — production App Store numeric app ID.
- APPLE_STORE_ENV=sandbox (test) yoki production.
- APPLE_ROOT_CERTIFICATES_BASE64 — Base64 DER sertifikatlar JSON array’i.
- APPLE_MONTHLY_PRODUCT_ID
- APPLE_YEARLY_PRODUCT_ID

Server App Store imzolagan JWS transactionni Apple’ning rasmiy Node.js server kutubxonasi bilan tekshiradi. Bundle ID, product ID, expiry, revocation va hisobga bog‘lash tekshiriladi. App Store Connect’da App Store Server Notifications V2 URL sifatida https://YOUR_DOMAIN/billing/apple/notifications manzilini Sandbox va Production uchun sozlang. Yangilanish, bekor qilish va refund eventlari serverdagi Premium holatini yangilaydi.

## 7. Telegram bot

BotFather orqali bot yarating va serverga quyidagilarni kiriting:

- TELEGRAM_BOT_TOKEN
- TELEGRAM_BOT_USERNAME — @ belgisiz yoki u bilan.
- TELEGRAM_WEBHOOK_SECRET — uzun, tasodifiy maxfiy qiymat.

Webhook’ni HTTPS domeningizga o‘rnating. Token va secret qiymatlarini o‘zingiz kiriting:

https://api.telegram.org/bot<TOKEN>/setWebhook?url=https://YOUR_DOMAIN/telegram/webhook&secret_token=<WEBHOOK_SECRET>

Ilovada Sozlamalar → Hamyon Premium → Telegram botni ulash tugmasi bir martalik, 10 daqiqada tugaydigan kod yaratadi. Foydalanuvchi botda /start orqali hisobini bog‘laydi. Bot tokeni ilovaga yuborilmaydi.

## 8. Server endpointlari

| Method | Endpoint | Vazifa |
|---|---|---|
| GET | /billing/catalog | Tariflar va narx konfiguratsiyasi |
| GET | /billing/me | Serverdagi Premium holati |
| POST | /billing/orders | Click/Payme buyurtmasi |
| POST | /billing/click | Click Prepare/Complete callback |
| POST | /billing/payme | Payme Merchant API |
| GET | /billing/store/account | Store account binding identifikatorlari |
| POST | /billing/store/verify | Google/Apple xaridini serverda tekshirish |\n| POST | /billing/apple/notifications | Apple Server Notifications V2 |\n| POST | /billing/google/rtdn | Google Play RTDN Pub/Sub push |
| POST | /telegram/link | Bir martalik Telegram ulash kodi |
| POST | /telegram/webhook | Telegram webhook |

Foydalanuvchi endpointlari Authorization: Bearer <Hamyon sync key> talab qiladi. Provider callback’lari o‘z imzo yoki maxfiy kalit tekshiruviga ega.

## 9. Ishga tushirish va tekshirish

    cd backend
    npm install
    npm test
    npm start

Production’da billing JSON faylini doimiy diskda saqlang va backup yoqing. Bir nechta server instance yoki yuqori yuklama uchun billing state’ni PostgreSQL tranzaksiyalari va unique constraint’lariga ko‘chirish kerak.

Muhim: testlar provider callback imzolari va tranzaksiya holatlarini tekshiradi. Real to‘lovlar faqat Click/Payme merchant shartnomalari, Play Console/App Store Connect mahsulotlari, server credentiallari va HTTPS webhook’lar sozlangandan keyin ishga tushadi. Maxfiy kalitlarni GitHub’ga yoki mobil ilovaga joylamang.
