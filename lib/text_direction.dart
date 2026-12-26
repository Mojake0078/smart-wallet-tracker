// اتجاه النص للأسماء اللاتينية جوه واجهة عربية.
//
// اسم تاجر لاتيني بحت («CARREFOUR EGYPT») لما بيتكتب في سطر اتجاهه RTL
// بيتقص من أول الاسم («...CARREFOUR») أو بيتكسر في نص الكلمة
// («CARREFOU / R EGYPT»)، لأن العربية واللاتيني بيتحسبوا في نفس الاتجاه.
// الحل: الاسم اللاتيني البحت ياخد اتجاهه LTR، فالقص واللف يحصلوا في آخره
// زي أي نص لاتيني، وأي اسم فيه حرف عربي يفضل زي ما هو.
library;

import 'dart:ui' show TextDirection;

final RegExp _arabic = RegExp(r'[\u0600-\u06FF]');

/// النص لاتيني بحت: فيه حروف، ومفيش ولا حرف عربي.
bool isLatinOnly(String text) =>
    text.trim().isNotEmpty && !_arabic.hasMatch(text);

/// اتجاه السطر اللي بيتعرض بيه النص: LTR للاتيني البحت، وnull يعني
/// «سيبه على اتجاه الواجهة».
TextDirection? textDirectionFor(String text) =>
    isLatinOnly(text) ? TextDirection.ltr : null;
