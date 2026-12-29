# סיבוב – לימוד נהיגה משחקי

אפליקציית Flutter (אנדרואיד + iOS) ללומדי נהיגה בישראל:

- **תיאוריה – חינם, בלי פרסומות:** שיעור יומי של 10 שאלות עם משוב מיידי, חזרה מרווחת (Leitner), תרגול טעויות, מבחן דמה (30 שאלות, 40 דקות, עוברים עם 26), אחוז מוכנות, נקודות ורצף ימים.
- **חבילת טסט מעשי – רכישה חד-פעמית מתוכננת (49 ₪):** תרחישי כביש דו-ממדיים במבט עילי, שבהם מקבלים החלטות בזמן אמת. כרגע 12 תרחישים (2 חינמיים) ומסך "אני רוצה את החבילה" למדידת ביקוש.

גרסת ווב: https://ofiratwork.github.io/driving-app/ (כמו שמשתמשים רואים: 2 תרחישים חינמיים ומסך החבילה). הכול פתוח ב-https://ofiratwork.github.io/driving-app/preview/ (נבנית עם `--dart-define=UNLOCK_ALL=true`).

שם העבודה "סיבוב" הוא זמני.

## הרצה

```bash
flutter pub get
flutter run            # מכשיר/אמולטור
flutter run -d chrome  # דפדפן
flutter test
```

## מבנה

```
lib/
  app.dart, main.dart          ניתוב (go_router), עברית RTL
  core/                        providers (Riverpod), ערכת עיצוב
  features/theory/             שאלות, מסך שיעור/מבחן דמה
  features/progress/           התקדמות, רצף, Leitner, מוכנות (לוגיקה טהורה)
  features/scenarios/          מנוע תרחישים (לוגיקה טהורה) + ציור ב-Flame
  features/practical/          מסך חבילת הטסט המעשי (fake door)
assets/
  questions/bank_he.json       מאגר שאלות רשמי, רישיון B (1,273 שאלות)
  scenarios/*.json             תרחישים, אחד לקובץ; index.json קובע סדר
```

## עדכון מאגר השאלות

1. בדפדפן: https://data.gov.il/api/3/action/datastore_search?resource_id=bf7cb748-f220-474b-a4d5-2d59f93db28d&limit=5000 ושמירה כ-`tqhe.json`.
2. `dart run tool/import_bank.dart tqhe.json assets/questions/bank_he.json B`

למאגר אין הסברים לתשובות; השדה `explanation` ריק עד שייכתבו ויאושרו.
טיוטות הסברים ל-50 שאלות נמצאות ב-`tool/drafts/explanations_draft.json`, מסומנות "לא מאושר". הקובץ מחוץ ל-`assets/` ולכן לא נכלל באפליקציה. מעבירים הסבר למאגר רק אחרי אישור של מורה מוסמך. התמונות נטענות כרגע מאתר gov.il.

## הוספת תרחיש בלי קוד

כל תרחיש הוא קובץ JSON ב-`assets/scenarios/`, ונוסף ל-`index.json`. עולם התרחיש ברוחב 400 יחידות, ציר y כלפי מטה.

- `map`: צורות לציור: `rect`, `circle`, `building`, `tree`, `dashes`, `line`, `zebra`, `yieldTeeth`, `yieldSign`, `stopSign`, `light` (רמזור עם `id`).
- `agents[].kind`: `car`, `bus`, `ped`, `ball`; `speed: 0` = רכב חונה; `siren: true` = רכב חירום.
- רמזורים: `lights` ברמת התרחיש, ובכל צעד `lights` / `lightsOnAsk` / `lightsAfter` / `lightsOnWrong`.
- `player` / `agents[].path`: מסלולים מנקודות `{"p":[x,y]}` וקשתות `{"arc":[cx,cy,r,a0,a1,step]}` (מעלות).
- `steps`: נקודות החלטה. `stop` = היכן הרכב נעצר, `moves` = תנועת רכבים/הולכי רגל בזמן ההתקרבות, `options` עם `correct`, `drive` (הרכב ממשיך ועלול להתנגש) ו-`severity` (`fail` פוסל, `minor` הערה בלבד).
- `reviewed`: להפוך ל-`true` רק אחרי אישור מורה נהיגה מוסמך.

`flutter test` מריץ כל תרחיש מההתחלה עד הסוף ובודק שהוא תקין.

## לפני העלאה לחנויות

- **מזהה האפליקציה** (`app.sivuv.sivuv`) הוא זמני. חייבים לקבוע את הסופי לפני ההעלאה הראשונה, כי אחר כך אי אפשר לשנות.
- לאשר מול עורך דין את רישיון המאגר ואת השימוש בתמונות לפני שמכניסים אותן לאפליקציה.
- Firebase (Crashlytics, סנכרון) ו-RevenueCat (רכישות) עוד לא מחוברים.

## מדידה (PostHog)

אירועים נשלחים ל-PostHog (שרת אירופי) כשהאפליקציה נבנית עם `--dart-define=POSTHOG_KEY=phc_...`. בלי המפתח הם נכתבים ללוג בלבד. האירועים אנונימיים: מזהה אקראי שנשמר במכשיר, בלי פרטים אישיים ובלי פרופיל משתמש.

- `app_open` – פתיחת האפליקציה (המכנה של הבדיקה).
- `practical_pack_view` – כניסה למסך החבילה.
- `practical_pack_waitlist` – לחיצה על "אני רוצה את החבילה".
- `scenario_start` / `scenario_finish`, `quiz_start` / `quiz_finish`.

**הגדרה חד-פעמית:** לפתוח פרויקט ב-PostHog Cloud (EU), להעתיק את ה-Project API key, ולהוסיף אותו במאגר תחת Settings → Secrets and variables → Actions → Variables בשם `POSTHOG_KEY`. מפתח הפרויקט של PostHog נועד להיות ציבורי בקוד הלקוח, ולכן משתנה ולא סוד.

**גרסאות הדפדפן:** `/driving-app/` היא הגרסה למשתמשים (נעולה, עם מדידה). `/driving-app/preview/` פתוחה כולה, בלי מדידה.
