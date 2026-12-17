# HAMYON — Production implementatsiya rejasi

Audit manbasi: [PRODUCTION_AUDIT.md](./PRODUCTION_AUDIT.md)
Ishchi branch: `feat/production-audit-voice-telegram`

## Release 0 — Buildni tiklash

- [ ] PR #1 diff va dependency o'zgarishlarini ko'rib chiqish.
- [ ] `Subscription.isTrialActive` xatosini minimal, mos keluvchi o'zgarish bilan tuzatish.
- [ ] `pubspec.lock` ni dependency manifest bilan moslashtirish.
- [ ] `flutter pub get`, `flutter analyze`, `flutter test`.
- [ ] Android APK build va backend test.
- [ ] PR ochish; main branchni o'zgartirmaslik.

## Release 1 — Voice Engine

- [ ] `VoiceService` va `VoiceController` ajratish.
- [ ] State machine: idle, requestingPermission, initializing, listening, processing, completed, failed, cancelled.
- [ ] Final transcript kelmaguncha parserga yubormaslik; status callback faqat state yangilasin.
- [ ] Stop, cancel, timeout, retry va duplicate callback guard.
- [ ] Locale ro'yxati va tanlangan locale diagnostikasi.
- [ ] Uzbek locale mavjud bo'lmasa aniq fallback UX; foydalanuvchi locale tanlay olsin.
- [ ] Transcript preview va foydalanuvchi tasdig'i.
- [ ] Unit/widget testlar va Android/iOS real qurilma sinovi.
- [ ] Keyingi bosqichda cloud STT adapterini provider-neutral interface orqali qo'shish.

## Release 2 — Telegram

- [ ] BotFather orqali bot ochish; token faqat server secret store'da.
- [ ] grammY/Telegraf adapteri.
- [ ] Webhook secret validation, HTTPS, rate limit.
- [ ] Bir martalik link code: cryptographically random, qisqa expiry, bir marta ishlatish, hash bilan saqlash.
- [ ] Telegram ID ↔ Hamyon account mapping va unlink/revoke.
- [ ] Text commands, callback confirmation, voice note download/STT.
- [ ] Barcha yozuvlar mavjud Hamyon service/API orqali; databasega botdan to'g'ridan-to'g'ri yozish taqiqlanadi.
- [ ] Har bir moliyaviy yozuv uchun amount/currency/category/description preview va explicit confirmation.
- [ ] Per-user authorization, audit log, replay protection va abuse tests.

## Release 3 — Backend security and persistence

- [ ] CORS origin allowlist.
- [ ] Production HTTPS enforcement; Android release cleartext trafficni o'chirish.
- [ ] Sync credential secure storage va rotation/revoke dizayni.
- [ ] Request schema validation, body limits, rate limits.
- [ ] PostgreSQL schema, migration, transaction va backup/restore.
- [ ] Sync cursor, conflict policy, tombstone retention va clock-skew tests.
- [ ] Data export/delete va audit trail.

## Release 4 — Web + observability

- [ ] Responsive web client.
- [ ] Shared API contract va auth.
- [ ] Finance dashboard, reports, AI chat/voice.
- [ ] Structured logs, error tracking, metrics, health/readiness checks.
- [ ] Admin monitoring; shaxsiy moliyaviy ma'lumotlarni logga yozmaslik.

## Release 5 — Release engineering

- [ ] Flutter analyze/test.
- [ ] Android APK/AAB.
- [ ] iOS macOS runner build/archive.
- [ ] Signing secrets GitHub Actions secrets/environment.
- [ ] Dependency and secret scanning.
- [ ] Staging smoke tests, rollback plan, release notes.
- [ ] Privacy policy, terms, support/contact, store metadata.

## Qabul mezonlari

- Voice testlar: duplicate submission yo'q; final transcriptdan oldin save yo'q; xatolar tushunarli.
- Telegram testlar: unauthorized user data access = 0; expired/reused link code rejected.
- Finance testlar: tasdiqsiz transaction create = 0.
- Sync testlar: parallel updates, duplicate requests, deletion/tombstone va clock skew testlangan.
- Release testlar: analyze, unit tests, backend tests va platform buildlar muvaffaqiyatli.
