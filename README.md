# Taksi platformasi (MVP)

Kichik hududiy taksi xizmatlari uchun to'liq tizim: yo'lovchi va haydovchi ilovasi (Flutter web/PWA),
admin va operator panellari hamda Node.js + MongoDB backend.

```
taxi-backend/   Node.js, Express, MongoDB (API + admin/operator panellar)
taxi_app/       Flutter web ilova (yo'lovchi va haydovchi)
```

## Imkoniyatlar
- Rollar: yo'lovchi, haydovchi, operator, admin. Haydovchi/operator/admin faqat admin paneldan, maxsus kalit bilan qo'shiladi
- Buyurtma: xaritadan Qayerdan/Qayerga tanlash (OpenStreetMap), masofa (Haversine), narx (so'm/km, admin o'zgartiradi), OSRM marshrut
- Haydovchiga ikki marshrut: yo'lovchigacha (ko'k) va manzilgacha (yashil)
- Haydovchi reytingi, profil (rasm, username, parol), brauzer bildirishnomalari
- Online/offline holat, mashina raqami, barcha haydovchilar ro'yxati
- Admin panel: foydalanuvchilar, statistika, narx, xodim qo'shish, muhim joylar (landmark)
- Operator panel: qo'ng'iroq orqali buyurtma (Leaflet xarita + manzil qidirish), haydovchi biriktirish
- Xavfsizlik: JWT va kalitlar `.env` da, rate limit, helmet, validatsiya; winston log; MongoDB backup skripti

## Backend ishga tushirish
Talab: Node.js 18+, MongoDB 7.
```bash
cd taxi-backend
cp .env.example .env      # JWT_SECRET va ADMIN_TOKEN_KEY ni o'zingiz yozing
npm install
npm start
```
Birinchi adminni yaratish (keyin hammasi admin paneldan, `/admin`):
```bash
curl -X POST http://localhost:3000/api/auth/register-admin \
  -H "Content-Type: application/json" \
  -d '{"name":"Admin","phone":"+998900000001","password":"parol123","role":"admin","adminTokenKey":"ADMIN_TOKEN_KEY_QIYMATI"}'
```
Panellar: `/admin` (admin), `/admin/operator.html` (operator).

Zaxira nusxa: `scripts/backup.sh` (cron: `0 3 * * * /yo'l/backup.sh`).

## Flutter ilovani ishga tushirish
```bash
cd taxi_app
flutter create --platforms web .          # web/ papkasini yaratadi
cp web_overrides/manifest.json web/manifest.json   # PWA sozlamalari
flutter pub get
flutter build web --dart-define=API_BASE_URL=https://SIZNING-DOMEN/api
```
`API_BASE_URL` berilmasa, `lib/api_service.dart` ichidagi standart manzil ishlatiladi.
Backend `taxi_app/build/web` papkasini avtomatik tarqatadi (boshqa joy uchun `.env` da `WEB_BUILD_DIR`).
Bildirishnomalar `dart:html` ishlatadi, shuning uchun ilova faqat **web** uchun.

## Avtomatik web build (GitHub Actions)
`.github/workflows/build-web.yml` har safar `taxi_app/lib` yoki `pubspec.yaml` o'zgarganda Flutter web'ni
quradi va `taxi_app/build/web` ni repo'ga commit qiladi. Render shu commitdan keyin qayta deploy qiladi.
