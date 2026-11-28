# Google Play'ga joylash — qadam-baqadam

Matnlar: [LISTING.md](LISTING.md). Grafikalar: `store/graphics/`.
Yuklanadigan fayl: `dist/istigfar-<versiya>/Istigfar-<versiya>.aab`
(`./scripts/build_release.sh` yaratadi). Play APK emas, **AAB** qabul qiladi.

## 0. Muhim: yangi shaxsiy akkauntlar uchun test talabi

2023-yil noyabridan keyin ochilgan **shaxsiy** (Personal) developer
akkauntlar ilovani darhol hammaga chiqara olmaydi. Avval **Closed testing**
da kamida **12 ta tester** ilovani **ketma-ket 14 kun** o'rnatilgan holda
saqlashi kerak. Shundan keyingina "Apply for production" tugmasi ochiladi.
Do'stlaringizni aynan shu bosqichga taklif qiling. (Tashkilot akkauntiga
bu talab qo'yilmaydi.)

## 1. Create app (rasmdagi sahifa)

| Maydon | Nima yoziladi |
|---|---|
| App name | `Istig'for — zikr kundaligi` |
| Package name | `uz.sakina.istigfar` → **Check availability** |
| Default language | Uzbek – uz (bo'lmasa English (United States)) |
| App or game | App |
| Free or paid | Free |

Package name keyin **hech qachon o'zgartirilmaydi** va ilovadagi
`applicationId` bilan bir xil bo'lishi shart. Deklaratsiyalarga (Developer
Program Policies, US export laws) belgi qo'yib, **Create app** ni bosing.

## 2. Dashboard → "Set up your app" (App content)

| Bo'lim | Javob |
|---|---|
| **Privacy policy** | https://github.com/LazizbekDev/Istigfar_tracker/blob/main/PRIVACY.md |
| **App access** | All functionality is available without special access |
| **Ads** | No, my app does not contain ads |
| **Content rating** | So'rovnoma: Category — "All other app types". Zo'ravonlik, qo'rqinchli, jinsiy, so'kinish, giyohvand, qimor, foydalanuvchilar o'zaro muloqoti, joylashuvni ulashish, raqamli xaridlar — hammasiga **No**. Natija odatda "Everyone / 3+". |
| **Target audience** | **18 and over** (yoki 13+ dan yuqori guruhlar). Bolalar guruhini tanlamang — aks holda qo'shimcha "Families" talablari qo'shiladi. "Appeals to children?" → No |
| **News app** | No |
| **Data safety** | "Does your app collect or share any of the required user data types?" → **No**. "Is all user data encrypted in transit?" — ma'lumot uzatilmaydi; savol chiqsa, **No data collected** javobiga mos variantni tanlang. "Account creation" → No accounts |
| **Government app** | No |
| **Financial features** | My app doesn't provide any financial features |
| **Health** | My app does not have any health features |
| **Advertising ID** | No (ilova reklama ID ishlatmaydi) |

## 3. Store listing (Grow → Store presence → Main store listing)

- App name, Short description, Full description — `LISTING.md` dan.
- App icon — `store/graphics/icon-512.png`
- Feature graphic — `store/graphics/feature-graphic-1024x500.jpg`
- Phone screenshots — kamida 2 ta (tavsiya 4–6 ta), telefoningizdan oling:
  Bosh sahifa, faol seans, seans yakuni, kalibrlash o'lchovi, taqvim,
  statistika. Shaxsiy izohlaringiz ko'rinmasin.
- Store settings → Category: **Lifestyle**; Contact details: e-pochtangiz
  (majburiy, do'konda ko'rinadi).

## 4. Birinchi reliz — Closed testing

1. **Test and release → Testing → Closed testing → Create track** (yoki
   tayyor "Alpha").
2. **Testers**: Google Group yoki e-pochta ro'yxati yarating, do'stlaringiz
   Gmail manzillarini qo'shing (kamida 12 ta). Feedback URL/e-pochta
   kiriting.
3. **Countries/regions**: Uzbekistan va kerakli boshqa davlatlar.
4. **Create new release**:
   - **Play App Signing** taklif qilinadi — **qabul qiling** ("Use Google-
     generated key"). Shunda sizning `istigfar-release.jks` kalitingiz
     *upload key* bo'lib qoladi; yo'qolsa, Google orqali tiklash mumkin.
   - `Istigfar-<versiya>.aab` ni yuklang.
   - Release name: `1.0.1`, Release notes — `LISTING.md` dan.
5. **Review release → Start rollout to Closed testing**. Ko'rib chiqish
   odatda bir necha soatdan bir necha kungacha.
6. Testerlarga "Join on Android" havolasini yuboring. Ular havola orqali
   qo'shilib, ilovani Play'dan o'rnatadi.

**Eslatma:** APK orqali o'rnatgan do'stlaringiz Play versiyasini o'rnatishdan
oldin eski ilovani o'chirishi kerak (Play ilovani Google kaliti bilan qayta
imzolaydi). Kerak bo'lsa, avval Sozlamalar → Eksport bilan ma'lumotlarini
saqlab, keyin Import qilsin.

## 5. Production

14 kunlik test tugagach: **Dashboard → Apply for production**, test haqidagi
savollarga javob bering, so'ng **Production → Create new release** — xuddi
shu AAB (yoki yangirog'i) bilan.

## Keyingi yangilanishlar

1. `pubspec.yaml` da `version:` ni oshiring: `1.0.2+3` (oxirgi raqam —
   versionCode, har safar avvalgisidan katta bo'lishi shart).
2. `./scripts/build_release.sh`
3. Play Console → kerakli trek → Create new release → yangi `.aab`.

Har yili Google `targetSdk` talabini oshiradi (odatda avgustda). Flutter'ni
yangilab qayta build qilish odatda yetarli.
