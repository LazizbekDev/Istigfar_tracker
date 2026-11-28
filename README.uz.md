# Istig'for — seans, kalibrlash va maqsad kuzatuvchisi

[English](README.md) · **O'zbekcha**

Istig'for seanslarini, shaxsiy o'qish sur'atingizni, kundalik muntazamlikni
va maqsad sari yo'lni kuzatish uchun Android ilova (Flutter). Interfeys
to'liq o'zbek tilida (lotin yozuvi). Ilova internetsiz ishlaydi: hisob
ochish, server, reklama va kuzatuv yo'q. Barcha ma'lumotlar faqat
telefoningizda saqlanadi.

## Imkoniyatlar

| Bo'lim | Nima qiladi |
|---|---|
| **Seanslar** (Bosh sahifa) | "Boshlash" seansni boshlaydi. Markaziy doiraga yoki "Pauza" tugmasiga bosib to'xtatib turasiz va davom ettirasiz. "To'xtatish va saqlash" seansni saqlaydi. Ilova fonga o'tsa, Android uni yopib qo'ysa yoki telefon qayta yoqilsa ham seans yo'qolmaydi — ilova ochilganda tiklanadi. |
| **Sonlar** | Har bir seans uch turdan biri: **aniq** (o'zingiz kiritgan, hech qachon avtomatik o'zgarmaydi), **taxminiy** (faol daqiqalar × sur'at, butun songa yaxlitlangan) yoki **faqat vaqt** (sur'at hali o'lchanmagan bo'lsa). Taxminiy sonlar doim `~` belgisi va "Taxminiy" yorlig'i bilan ko'rsatiladi. |
| **Avvalgi seanslar** | "+ Avvalgi seansni qo'shish": davomiylik (soat/daqiqa), ixtiyoriy sana (standart — bugun, kelajak sanasi tanlanmaydi), ixtiyoriy aniq son, izoh va taxminiy hisob. |
| **Kalibrlash** | To'liq ekranli o'lchov (1/2/3 daqiqa): har bir istig'forda tasbeh tugmasini bir marta bosasiz. Vaqt birinchi bosish bilan boshlanadi, shuning uchun reaksiya kechikishi hisobga kirmaydi. Xohlasangiz, yakunida jami sonni qo'lda kiritasiz. Joriy sur'at, avvalgi o'lchovlar bilan solishtirish, vaqtidan oldin to'xtatish va sanalgan sonni tuzatish mavjud. Statistika: o'rtacha, mediana, eng yuqori, eng past, o'lchovlar soni. O'lchovni tasdiqlab o'chirish mumkin. |
| **Taqvim** | Oylik taqvimda faol kunlar, joriy va eng uzun ketma-ketlik, faol kunlar soni, tanlangan kun tafsilotlari va shu kunga seans qo'shish. |
| **Statistika** | Maqsad sari yo'l, aniq / taxminiy / umumiy sonlar, umumiy vaqt, kunlik o'rtacha, ketma-ketliklar, haftalik va oylik diagrammalar (son yoki daqiqa). |
| **Seans tarixi** | Barcha seanslar kunlar bo'yicha guruhlangan. Sana oralig'i va turi (vaqtli / qo'lda kiritilgan) bo'yicha filtrlash, ochish, tahrirlash (qo'lda kiritilganlar) va tasdiqlab o'chirish. |
| **Sozlamalar** | Maqsad, ixtiyoriy kunlik eslatma (standart holatda o'chiq), JSON eksport/import, ikki marta tasdiqlab barcha ma'lumotlarni o'chirish. |

## Taxmin uchun ishlatiladigan sur'at ("Hisobdagi tezlik")

Kalibrlashda diqqat bilan o'qiladi, shuning uchun natija oddiy o'qishdagidan
tezroq chiqadi. Haqiqiy misol: kalibrlashda daqiqasiga 66 ta, oddiy seansda
esa 55 ta. Shu sababli taxminlar **hisobdagi tezlik** bilan qilinadi:

1. **Diqqat tuzatmasi** — kalibrlash medianasi × tuzatma (standart **87%**,
   Kalibrlash ekranida 70–100% oralig'ida o'zgartiriladi). Misol:
   66 × 0,87 ≈ 57,4.
2. **Tekshirilgan seanslar** — kamida 1 daqiqalik vaqtli seansdan keyin aniq
   son kiritilsa, u haqiqiy sur'atingizni o'lchaydi. 1–2 ta shunday seans
   bo'lsa, ular hisobga ⅓ va ⅔ ulush bilan qo'shiladi. 3 tadan boshlab hisob
   faqat ularning medianasiga tayanadi.

Yangi seans qaysi sur'at bilan taxmin qilingan bo'lsa, o'shani saqlaydi.
Mavjud seanslar hech qachon qayta hisoblanmaydi.

## Asosiy qoidalar

- **Vaqt** doim saqlangan vaqt belgilaridan (`started_at`, `paused_at`,
  `paused_total_ms`) hisoblanadi, ekrandagi hisoblagichdan emas. Pauza vaqti
  hisobga kirmaydi. Telefon soati orqaga surilsa ham davomiylik manfiy
  bo'lmaydi.
- **Bir vaqtda faqat bitta faol seans** bo'lishi mumkin (ma'lumotlar bazasida
  `slot = 1` cheklovi va tranzaksiya ichida boshlash). Yakunlash bitta
  tranzaksiyada bajariladi, shuning uchun tugmani ikki marta bosish seansni
  ikki marta saqlamaydi.
- **Avvalgi taxminlar o'zgarmaydi.** Har bir seans `pace_used` va
  `calibration_version` ni saqlaydi. O'lchov qo'shish yoki o'chirish faqat
  *keyingi* seanslarga ta'sir qiladi. Qo'lda kiritilgan seansning
  davomiyligi tahrirlansa, shu seansning o'z sur'ati bilan qayta taxmin
  qilinadi.
- **O'ylab topilgan son yo'q.** Kalibrlash bo'lmasa, seans faqat davomiylik
  bilan saqlanadi va prognozlarda kalibrlash kerakligi aytiladi.
- **Taqvim kuni** seans yaratilganda belgilanadi (`local_date`), shuning
  uchun telefonning vaqt mintaqasi o'zgarsa ham eski seanslar boshqa kunga
  o'tib ketmaydi. Kelajakdagi sanalar faol kun hisoblanmaydi. Joriy
  ketma-ketlik bugun tugaguncha saqlanadi va faqat ma'lumot uchun —
  ogohlantirish yoki "jazo" yo'q.
- **Maqsad**: `qolgan = max(0, maqsad − bajarilgan)`;
  `qolgan vaqt = qolgan / sur'at`. Maqsaddan oshib ketish odatdagidek
  ko'rsatiladi.

## Arxitektura

```
lib/
  core/          mavzu (dizayn tokenlari), DateKey, o'zbekcha formatlash, id generatori
  domain/        sinflar (Session, CalibrationMeasurement, ActiveSession)
                 mantiq: count_estimator, pace_calculator, session_factory,
                        progress_calculator, activity_calculator (ketma-ketlik, taqvim)
  data/          database/app_database.dart  (SQLite sxemasi + migratsiyalar)
                 repositories/ (seanslar, o'lchovlar, faol seans, sozlamalar)
                 backup/backup_service.dart  (eksport, tekshirilgan import, tozalash)
  services/      notification_service.dart   (ixtiyoriy kunlik eslatma)
  presentation/  providers/ (Riverpod), widgets/, screens/
```

- `domain/` dagi biznes mantiq sof Dart'da yozilgan, Flutter yoki
  fayl/tarmoq amallariga bog'liq emas.
- Holat boshqaruvi: `flutter_riverpod` 3 (`Notifier`/`AsyncNotifier`, kod
  generatsiyasiz). Statistika saqlangan seanslardan hosil qilinadigan
  provayderlar orqali hisoblanadi.
- Saqlash: `sqflite` orqali SQLite (WAL rejimi). Kichik sozlamalar (maqsad,
  eslatma, nafas halqasi, diqqat tuzatmasi) `shared_preferences` da.

### Ma'lumotlar bazasi sxemasi (1-versiya)

| Jadval | Vazifasi |
|---|---|
| `sessions` | id, started_at, ended_at, active_seconds (>0), local_date, source (timed/manual), count_type (exact/estimated/none), exact_count, estimated_count, pace_used, calibration_version, note, created_at, updated_at |
| `calibrations` | id, measured_at, duration_seconds (>0), count (>0), pace |
| `active_session` | yakunlanmagan yagona seans (slot = 1) |
| `meta` | kalit/qiymat, masalan `calibration_version` |

**Migratsiyalar:** `AppDatabase.schemaVersion` ni oshiring, yangi versiya
uchun yangilash buyruqlarini `_migrations` ga qo'shing va `_createLatest` ni
yangilang. Yangilanishlar bosqichma-bosqich bajariladi. Eski versiyaga
qaytishda baza ochilmaydi — ma'lumotlar o'chirib yuborilmaydi.

### Zaxira nusxa formati

`Sozlamalar → Eksport (JSON)` quyidagini yozadi:
`{"app":"istigfar_tracker","format_version":1,"settings":{...},"sessions":[...],"calibrations":[...]}`.
Import avval **butun** faylni tekshiradi; birorta yozuv noto'g'ri bo'lsa,
hech narsa yozilmaydi. So'ng bitta tranzaksiyada **qo'shadi**: id'si mavjud
yozuvlar o'zgarishsiz qoladi, shuning uchun import hech qachon ma'lumotni
ustidan yozmaydi yoki o'chirmaydi.

## O'rnatish va build qilish

Talablar: Flutter (stable, Dart ≥ 3.12), Android SDK, JDK 17.

```bash
flutter pub get
flutter test                 # unit, ma'lumotlar bazasi, holat va widget testlari
flutter run                  # ulangan Android qurilma yoki emulyatorda
flutter build apk --release  # build/app/outputs/flutter-apk/app-release.apk
```

### Testerlar uchun release build (har bir protsessor turiga alohida)

```bash
./scripts/build_release.sh
```

Skript tahlil va testlarni ishga tushiradi, so'ng imzolangan va
kichraytirilgan release APK'larni `dist/istigfar-<versiya>/` ga joylaydi:

| Fayl | Qaysi telefonlar uchun |
|---|---|
| `Istigfar-<v>-arm64-v8a.apk` | Deyarli barcha zamonaviy Android telefonlar (2017+) — **shuni ulashing** |
| `Istigfar-<v>-armeabi-v7a.apk` | Eski yoki arzon 32-bitli telefonlar |
| `Istigfar-<v>-x86_64.apk` | Emulyatorlar / Chromebook |

Ilova ma'lumotlari: nomi **Istig'for**, application id `uz.sakina.istigfar`,
Android 8.0 va undan yangi (minSdk 26). Har bir yangi test build uchun
`pubspec.yaml` dagi `version:` ni oshiring (masalan `1.0.1+2`), shunda
testerlar uni eski ilova ustidan o'rnata oladi.

**Imzo kaliti — ehtiyot bo'ling.** Release kaliti
`android/keystore/istigfar-release.jks`, parollar esa
`android/key.properties` da. Ikkalasi ham git'ga tushmaydi. Ularni shaxsiy,
xavfsiz joyda zaxiralang: kalit yo'qolsa, keyingi versiyalar o'rnatilgan
ilovani yangilay olmaydi (testerlar ilovani o'chirib, ma'lumotlarini
yo'qotishi kerak bo'ladi). `key.properties` bo'lmasa, release build debug
kaliti bilan imzolanadi.

### Icon

Adaptiv vektor icon (suv ustidagi nilufar)
`android/app/src/main/res/drawable/ic_launcher_foreground.xml` da, fon rangi
`#1B382B`. Android 13 mavzuli (monoxrom) icon qatlami va bildirishnomalar
uchun alohida oq `ic_notification.xml` ham bor.

Shriftlar (Outfit, Inter, SIL Open Font License) `assets/fonts/` ga
joylangan, shuning uchun ilova internetga muhtoj emas.

## Android bo'yicha eslatmalar

- Eslatmalar `flutter_local_notifications` orqali kuniga bir marta, aniq
  bo'lmagan vaqt bilan rejalashtiriladi (maxsus "aniq budilnik" ruxsati
  kerak emas). Android 13+ da bildirishnoma ruxsati faqat foydalanuvchi
  eslatmani yoqqanda so'raladi. Eslatmalar ilova ochilganda (vaqt mintaqasi
  o'zgarsa ham to'g'ri ishlashi uchun) va telefon qayta yoqilgandan keyin
  qayta rejalashtiriladi.
- `WAKE_LOCK` faol seans va kalibrlash paytida ekranni yoqiq saqlaydi.
- Core library desugaring yoqilgan (bildirishnomalar plagini talab qiladi).

## Testlar

`test/domain/` — vaqt hisobi, pauza/davom ettirish, taxminlar, aniq va
taxminiy sonlar, o'rtacha / mediana / hisobdagi tezlik, diqqat tuzatmasi va
tekshirilgan seanslar, maqsad sari yo'l, qolgan vaqt, ketma-ketliklar,
taqvim bo'yicha jamlash.
`test/data/` — SQLite'da saqlash va qayta ochilgandan keyin tiklash,
takroriy yozuvdan himoya, yakunlashning bir martaligi, kalibrlash tarixining
saqlanishi, Riverpod orqali qo'shish/tahrirlash/o'chirishdan keyin qayta
hisoblash, zaxira nusxa va noto'g'ri fayllarni rad etish, tozalash.
`test/widget/` — to'rtala bo'limni haqiqiy ma'lumotlar bilan chizish va
tasbeh bilan kalibrlashning to'liq jarayoni.
