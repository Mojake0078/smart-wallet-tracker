# مفتاح نسخ الاختبار — مش مفتاح نشر، ومش في الريبو

نسخ الاختبار الخاصة (البناء اللي بيتعمل بـ `--dart-define=SHOW_TEST_MENU=true`
عشان قائمة الاختبار اليدوي تظهر) لازم تتوقّع بمفتاح ثابت. السبب: GitHub Actions
بيبدأ كل رن بجهاز نضيف، فـ `debug.keystore` بيتولّد من جديد كل مرة، وكل APK
بيطلع بتوقيع مختلف. أندرويد بيرفض تركيب APK بتوقيع مختلف فوق اللي قبله، فكان
لازم يتشيل التطبيق ويعيد الاستعادة كل مرة. المفتاح الثابت بيخلّي نسخ الاختبار
تركّب فوق بعضها.

## فين المفتاح دلوقتي

المفتاح **مش موجود في الريبو** وممنوع يرجع له. مكانه GitHub Actions secrets:

| السر | إيه اللي جواه |
| --- | --- |
| `TESTMENU_KEYSTORE_B64` | ملف `testmenu.jks` نفسه، base64 في سطر واحد |
| `TESTMENU_STORE_PASSWORD` | كلمة سر المخزن |
| `TESTMENU_KEY_PASSWORD` | كلمة سر المفتاح |

الـworkflow بيفكّ الملف لـ `android/test-signing/testmenu.jks` وقت البناء بس
(الخطوة «Write the test-menu keystore»)، والملف ده في `.gitignore`. مسار الملف
وكلمات السر بتوصل لـ gradle من متغيرات بيئة (`TESTMENU_KEYSTORE`،
`TESTMENU_STORE_PASSWORD`، `TESTMENU_KEY_PASSWORD`)، والـalias اسمه `testmenu`.

## ممنوع

- ممنوع المفتاح يوقّع أي نسخة بتتشحن. نسخة الشحن بتفضل على
  `signingConfigs.debug`، والتبديل بيحصل بمتغير `TESTMENU_SIGNING` اللي
  الـworkflow بيحطه لبناء الاختبار وحده.
- ممنوع أي كلمة سر أو ملف keystore يتكتب في الريبو أو في محادثة.

## تبديل المفتاح

المفتاح القديم (بصمة SHA-256 تبدأ بـ `0F:66:CA:E1…`) محروق وممنوع يستخدم تاني.

لو المفتاح اتبدّل:

1. ولّد مخزن جديد: `keytool -genkeypair -keystore testmenu.jks -alias testmenu -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Smart Wallet Test Menu,O=Smart Wallet,C=EG"`.
2. حدّث التلات أسرار فوق في إعدادات الريبو.
3. أي حد مركّب نسخة اختبار قديمة يشيلها مرة واحدة ويركّب الجديدة، لأن التوقيع
   بيتغير.
