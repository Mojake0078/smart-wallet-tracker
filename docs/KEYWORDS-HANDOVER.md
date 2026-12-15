# تسليم قايمة الكلمات لمسار التصنيف

الفرع: `work/keyword-list` — الكوميت `26f7f8e` (واللي بعده على نفس الفرع).
الملف اللي فيه الكلمات: `lib/keywords.dart`. مفيش نسخة تانية من الكلمات في أي
مكان تاني في الريبو.

## اللي بيتقرا

| الرمز | إيه هو |
|---|---|
| `seedKeywordEntries()` | القايمة الجاهزة كلها (٧٨ كلمة) كـ`List<KeywordEntry>` |
| `KeywordsStore(txn).entries()` | كلمات المستخدم من القاعدة + الجاهزة اللي مكرّرهاش، كـ`List<KeywordEntry>` |
| `decideByKeywords(text, entries, hasAmount: …)` | القرار: `KeywordVerdict` فيه `isMovement` و`meaning` و`entry` و`reasonAr` |

`KeywordEntry`: `word` و`meaning` (`expense` / `income` / `notMoney` /
`declined`) و`accountId` و`accountLabel` و`builtIn` و`onlyWithoutMovement`.

## الاستيراد

```dart
import 'package:smart_bank_tracker_egypt/keywords.dart';
import 'package:smart_bank_tracker_egypt/keywords_store.dart';
```

## مثال سطر واحد

```dart
final KeywordVerdict verdict =
    decideByKeywords(rawSms, await KeywordsStore(txn).entries(), hasAmount: true);
if (!verdict.isMovement) return InboxImportOutcome.rejected; // ومفيش صف، ومفيش مراجعة، ومفيش رصيد بيتحرك
```

## اللي القرار بيعمله

- بيرجع `isMovement: false` لرسالة مش فلوس، ومعاها `reasonAr` بنص المستخدم
  («الكلمة الجاهزة «رصيد حسابك»: الرسالة إشعار أو عرض، مفيش حركة فيها»).
- `verdict.entry?.accountId` بيقول الحركة تروح على أي حساب لما الكلمة ليها
  حساب. الكلمة ما بتنشئش حساب: الحساب اللي مش موجود بيترجع للمراجعة.
- `verdict.meaning` بيقول مصروف ولا دخل، و`verdict.entry?.word` هو اللي
  بيتكتب في `transactions.keyword_word` عشان شيل الكلمة يفضل شفاف.

## الترتيب اللي بيحكم

1. كلمة «مش فلوس» اللي مش شرطية (كود تحقق، كشف حساب، عملية مرفوضة) بتلغي
   الرسالة مهما كان فيها.
2. أي كلمة حركة (دخل أو مصروف) — لأن الرسالة الحقيقية ساعات بتنتهي بإشعار رصيد.
3. كلمة «مش فلوس» الشرطية (`onlyWithoutMovement`) — إشعار رصيد أو عرض، بتلغي
   الرسالة لما مفيش حركة فيها.
4. مفيش كلمة: الرسالة حركة لو فيها مبلغ (نفس سلوك التطبيق النهاردة).

جوّه كل درجة: كلمة المستخدم بتغلب الجاهزة، والأطول بتغلب الأقصر.

## التخزين

`keywords` (كلمات المستخدم بس، والجاهزة من الكود) و`transactions.keyword_word`.
الاتنين بيتعملوا في الترحيل ١٩ (`lib/main.dart`, `oldVersion < 19`).

## اللي لسه مش موصول

الاستيراد (`_storeSms` في `lib/main.dart`) لسه بيستخدم `EgyptSmsParser` زي ما
هو. القايمة متوصّلة بالشاشة والقاعدة، مش بمسار الاستيراد.
