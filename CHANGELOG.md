# Changelog

All notable changes to this app, newest first.

**How the version number works.** Every change below is classified: **major** is
a big change in shape or in how the app works, **minor** is a new feature or a
behaviour change, **patch** is a fix only. The version follows the highest class
present in that build: any major moves the first number, otherwise any minor
moves the middle one, otherwise only the last number moves. The name is the
version alone, `1.7.0`, with no build number in brackets. Android still needs an
integer `versionCode`, so it is computed from that name in
`android/app/build.gradle`: major × 1000000 + minor × 1000 + patch, which makes
1.7.0 → 1007000 and 1.7.1 → 1007001. The spacing is 1000 rather than 100 so a
long patch series (1.7.15, 1.7.99) can never collide with the next minor. It is
never typed in a second place, so the two cannot drift. Sections below that were published before this rule keep the name
they were published under.

Bullets marked **internal** are not user-facing and do not move the number.

The git tags were published before this rule existed and keep their old names;
each entry names its tag on the commits line.

## [1.10.0] - 2026-12-15

### سجل التغييرات

- الرقم اتحرك لـ١.١٠.٠ مش ١.٩.١: ده تغيير في شكل شاشة سجل التغييرات نفسها (أقسام مرقّمة، خطوط فاصلة، مسافات، واتجاه كل سطر)، والقاعدة إن الشكل الجديد بيتحرك بيه الرقم الأوسط.
- سجل التغييرات بقى أقسام مرقّمة: كل تغيير برقم وعنوان واضح، وتحته نقاط قصيرة.
- خط فاصل ومسافة بين الأقسام، والنسخة على اليمين وتاريخها على الشمال.
- البند العربي بيتكتب من اليمين والإنجليزي من الشمال، فالنص الإنجليزي مابقاش يتقلب.
- الأرقام اللي في سجل 1.9.0 اتظبطت على اللي الكود بيعمله فعلاً، والـ٥٠٠ رسالة مكتوبة إنها عينة اختبار.

## [1.9.0] - 2026-12-15

### قايمة الكلمات

- ٨٣ كلمة عربي وإنجليزي في خمس مجموعات.
- دخل ٢٩، مصروف ٢٣، «مش فلوس» ٩، «ما تمتش» ٦، وشرطية للرصيد والعروض ١٦.
- الشرطية بتلغي الرسالة بس لما ميكونش فيها حركة.
- كلمتك أقوى من الجاهزة، والأطول أقوى من الأقصر.
- الكلمة ما بتنشئش حساب: لو الحساب مش موجود أو اتقفل، الحركة بتتسجل من غير حساب وبتظهر في «معاملات من غير حساب».

### شاشة الكلمات في الإعدادات

- كل كلمة ومعناها والحساب اللي بتروح عليه.
- تضيف كلمة من عندك، وتشيل كلمة من عندك، وتغيّر معنى كلمة جاهزة بإنك تضيفها بمعناك.
- شيل كلمة مابيمسحش أي معاملة: الحركات اللي اتقبلت بيها بتفضل بمبالغها، وبتظهر في «رسايل اتشالت من الكلمات» تحت القايمة.

### شحن المحفظة

- لو الحساب اللي الفلوس خرجت منه والمحفظة الاتنين عندك: الحركة واحدة بين حسابين.
- ناقص من اللي خرجت منه، وزايد في المحفظة.
- ومش داخلة في المصروف.
- لو المحفظة مش مسجّلة كحساب: بتتسجل مصروف على الكارت زي ما هي.

### قايمة المراجعة

- الرسالة اللي كلمة من القايمة بتقول إنها مش فلوس (كود تحقق، إعلان، عملية مرفوضة، إشعار رصيد) مابقتش تدخل القايمة أصلاً.
- اللي بيفضل فيها: الرسالة اللي مالهاش كلمة ولسه ممكن تكون فلوس.
- على عينة اختبار من ٥٠٠ رسالة: ٤٤٢ اتسجلت، ٥٨ اترمت، و٣ بس فضلوا في المراجعة.
- الـ٣ دول إعلانات كاش باك مالهاش كلمة في القايمة، فبقت في المراجعة بدل ما تبقى مصروف.
- الـ٥٨: ٣٤ كود تحقق، ١٢ مرفوضة، ٩ إعلانات، ٣ رصيد.
- **internal** الـ٥٠٠ رسالة وهارنس التشغيل في `test/fixtures/benchmark_500_messages.json` و`test/benchmark_500_test.dart`، عشان الأرقام دي تبقى قابلة للتكرار في أي رن.

## [1.8.0] - 2026-12-14

- شاشة إضافة الحساب بقت خمسة أنواع بدل اختيار واحد، وأكواد البنوك في المنتقي جاية من سجل البنك المركزي.
- الكارت: خانة «الرصيد» (اللي عليه) وخانة «الحد الائتماني» لوحدها، و«المتاح» بيتحسب على الشاشة (الحد − الرصيد) ومابيتخزنش. الاستيراد بيكتب مديونية = الحد − المتاح لما الحد يكون معروف، ومن غير حد الرصيد بيفضل زي ما هو والكارت بيتعلّم إنه محتاج حده.
- كتابات الحساب (آخر أربعة أرقام) بقت أكتر من واحدة، في جدول `account_tails` (نسخة القاعدة ١٥ → ١٦) بتعبئة من `last4`: بتتوحّد قبل الحفظ، المطابقة بتستخدمها كلها، وأي كتابة كتبها صاحب الحساب مقبولة، وبتنتقل مع الحساب لما أرقامه تتغيّر.
- الكارت اللي مالهوش حد ائتماني بيعرض «حدد الحد الائتماني» فوق الكارت، والضغط بيفتح شيت التعديل على خانة الحد، والسطر بيختفي أول ما الحد يتسجل.
- الرقم على الكارت مابقاش مسمّى «الحد الائتماني المتاح»: العمود اللي بيتخزن هو المديونية، فالعنوان بقى «المستحق على الكارت» والحد المسجّل في سطر لوحده تحته. وخانة الرصيد في شيت التعديل بقت تقول اللي بتخزنه بس: «الرصيد»، وسطر «اللي على الكارت دلوقتي — المديونية» للكارت.
- كتابات الحساب في شيت التعديل زي شيت الإضافة، وأي كتابة تتشال رسايلها بتفضل على الحساب ورسالة الحفظ بتقول عددها.
- المحفظة بقت بتتعرف برقمها: الشيت بياخد الرقم كامل والمطابقة بتقراه موحّد، والرقم اللي بيتكتب بيتحفظ بآخر أربع خانات، وترقية ١٦ بتصلّح الذيل اللي كان متقطع من قدامه.
- خانة آخر أرقام الحساب: المثال بقى واحد جوه الخانة بخط باهت ومابيتحفظش، مش مكتوب مرتين في العنوان وفي القيمة.
- قايمة المراجعة: رسالة بتطابق أكتر من حساب بتتعرض باختيار متعدد، وجنب كل حساب اللي هيحصل له، وتحذير إن اختيار اتنين معناه إن المبلغ هيتحسب مرتين.
- شاشة «الجديد في هذا الإصدار»: بتظهر مرة واحدة أول فتحة بعد ما النسخة تتغيّر، وبتتفتح في أي وقت من الإعدادات ← عن التطبيق، وسجل التغييرات جوه التطبيق بقى بيتقرا من `CHANGELOG.md` نفسه وقت الفتح، فالشاشة والسجل والملف نص واحد.
- التحليلات بفترة تختارها: اليوم، أمس، هذا الأسبوع، الأسبوع الماضي، هذا الشهر، الشهر الماضي. الهيدر والحلقة والترتيب بيتبعوا الفترة، وقايمة الفترات بتقول صافي كل واحدة، وأول الأسبوع السبت. مقارنة الشهور فضلت شهرية وبعنوان وسطر بيقولوا كده.
- قسم «الالتزامات والرصيد» تحت كارت الميزانيات: الفواتير والاشتراكات في قايمة واحدة، توقع رصيدك مبني على أرصدة حساباتك ومتوسط صرفك الفعلي، وتقويم الالتزامات الشهري.
- تقويم الالتزامات: مفتاح ألوان تحته (كهرماني مستحق خلال أسبوع، أخضر بعد كده، وأحمر للمتأخر)، والمتأخر مايختفيش لما يقع في شهر فات: بيتعلّم على خلية النهاردة ومبلغه في سطر تحته.
- ربط خصم الاشتراك: الخصم اللي بيوصل من متجر اشتراك مثبّت بيتسجل كخصم اشتراك مرة واحدة، ولو المبلغ اتغيّر بيتعلّم «اتغيّر» ومبلغ الاشتراك نفسه مايتغيّرش لوحده، وتاريخ الخصم الجاي بيتقدّم للأمام بس، والتثبيت بيربط خصومات السجل اللي فاتت.
- تذكير قبل التجديد: إشعار محلي الساعة ٩ الصبح قبل الخصم بعدد أيام بتحدده، الإذن بيتطلب لحظة تشغيل التذكير مش عند الفتح، والجدولة بترجع لوحدها بعد إعادة تشغيل التليفون. اشتراك اتوقف أو اتشال أو تذكيره اتقفل: تنبيهه بيتلغي.
- اللوجوهات: ٤٣ علامة بأسماء الدومين في `assets/logos`، كل واحدة بنسختها اللي البنك بينشرها في الوضعين، وكل صورة مقيس عليها التضاد (WCAG) قبل ما تدخل، والبلاطة بقت من الثيم بدل لون مخترع. ومنتقي البنوك بيعرض صف بالاسم بس للبنك اللي ماله علامة موثقة.
- منتقي جهات التقسيط بقى شبكة بعلامات (valU، tabby، فرصة، سهولة، حالًا، كونتكت، سيمبل، خزنة، Lucky) على بلاطة واحدة بنفس المقاس والظل في الثيمين، بدل ليستة أسماء.
- إذن الرسايل بيتطلب في أول فتح، مرة واحدة في عمر التثبيت، بجملة تقول الإذن لمين. وطول ما الإذن ناقص صف في الرئيسية بيقول إن الرسايل مش بتتقرا؛ ولو الرفض نهائي الصف بيقول المسار في إعدادات النظام والدوسة بتفتحها. ولما الإذن ناقص، شريحة «تتبع الرسائل» بتبقى «متوقف» بدل «نشط».
- المزامنة بقت تقول اللي حصل بالأرقام: كام رسالة مخزّنة، وكام اتطابقت، وليه الباقي ماتطابقش (مفيش حساب بيطابق بنكها وآخر أرقامها، أو بتنفع لأكتر من حساب، أو إنت رابطها أو فكّتها بإيدك، أو مش رسالة بنكية)، و«مفيش حساب» متقسومة بالبنك وآخر الأرقام بعدد كل مجموعة عشان تعرف أي حساب ناقص.
- حذف الحساب بيسيب رسايله: المعاملات بتفضل موجودة من غير حساب وبتفضل محسوبة في مجاميع الصرف والدخل، والتأكيد بيقول العدد بالنص، وأول مزامنة بعد كده بتربطهم بالحساب الجديد.
- الأيقونات بقت من مجموعة Phosphor في شريط التبويبات وصفوف الإعدادات وأيقونات التصنيفات وأزرار الهيدر، وخط ألكسندريا اتأكد باختبار إن الأرقام اللاتينية والهندية والعربي والإنجليزي كلهم من نفس العائلة.
- إصلاح: المصروف في هيدر الفترة بقى مجموع صفوف التصنيفات بعد تقريب واحد، فالأرقام المعروضة بتجمع لبعضها.
- الترقية من 1.7.1: الكروت اللي على تليفونه رصيدها كان «الحد الائتماني المتاح»، وبقى اللي عليها. الحد المعروف بيتحوّل بالحساب (الحد − المتاح)، والكارت اللي مالهوش حد مسجّل بيفضل رقمه زي ما هو وبيتعرض بمعناه القديم لحد ما الحد يتسجل، وأول ما يتسجل بيتحوّل. الكاش والحسابات المقفولة مابتتلمسش، ومفيش رقم بيتألف من غير حد.
- النسخة الاحتياطية بقت تقول جواها معنى رصيد الكارت، وملف قديم بيتحوّل عند الاستعادة بنفس تحويل الترقية — وإلا الاستعادة بعد التحديث كانت بترجّع الأرقام مقلوبة.
- «مسح كل الرسائل» بقى بيصفّر أرصدة الحسابات المفتوحة مع الرسايل، الكروت كمان: بعد المسح الكارت بيقول «المستحق 0» مش «حد متاح 0»، والحساب المقفول مابيتلمسش.
- **internal** اختبار لقطة إثبات لمنتقي جهات التقسيط، بيتكتب في كل رن زي لقطة اللوجوهات وبيتخطّى على الـCI لما المرجع مش موجود بدل ما يفشل.
- **internal** الصور المرجعية للشاشات اللي اتغيّرت (الأيقونات، التحليلات، منتقي البنوك، شيت الحساب) اتاخدت من جديد، واختبارات الترقية والاستعادة اشتغلت على السكيما الحقيقية بتاعة الوسم.
- **internal** ٥٣ كوميت من `test-menu-1.7.1-1007001` لـ`b475a6b`. النسخة دي اتنشرت يوم ١٤ ديسمبر بالوسم `test-menu-1.7.2-1007002` وبالرقم 1.7.2، والرقم اتصحح هنا لـ1.8.0 لأن اللي جواها مميزات جديدة، وده تغيير فرعي (minor) مش إصلاح. الوسم بيفضل باسمه لأنه اتنشر بيه.

## [1.7.1] - 2026-12-14

- صف «مسح كل الرسائل» في الإعدادات ← بياناتك، جنب «إعادة قراءة كل الرسائل»: بيمسح الرسايل المحفوظة بس (المعاملات وقايمة اللي المحلّل مارضيهاش)، ويسيب الحسابات والأرصدة والخطط والاشتراكات زي ما هي.
- التأكيد بيقول العدد بالظبط («هيتحذف N رسالة محفوظة») وبيقول صريح إن الحسابات والأرصدة مش هتتلمس، والحذف نهائي.
- بيرفض يمسح وسط استيراد شغّال، وبعد المسح علامة آخر استيراد بتتحرك فالرسايل القديمة ماترجعش لوحدها.

## [1.7.0] - 2026-12-14

- صفحة «خطة جديدة» بقى فيها طريقتين: «القسط والعدد» تكتب القسط والشهور والإجمالي بيتحسب بالضرب، أو «المبلغ والفائدة» تكتب المبلغ والنسبة والتطبيق يحسب الفايدة والإجمالي والقسط. مفيش قسمة في أي مكان.
- الفايدة مرة واحدة على المبلغ كله، والقسط بيتقرّب للقرش، وآخر قسط بياخد فرق القرش عشان مجموع الأقساط يساوي الإجمالي بالظبط — والسطر ده مكتوب على الشاشة.
- كارت المعاملة: لوجو البنك بصورته بدل الحروف، والرسالة الأصلية بأربع سطور بالكتير، و«الحد الائتماني المتاح» على كارت الائتمان بدل «الرصيد المتاح».
- الإعدادات: آخر صف بقى بيطلع كامل فوق شريط التبويبات، وقائمة ⋮ اتشالت وأدوات الاختبار بقت صفوف في الإعدادات تحت «الاختبار».
- سطر «عندك جدول الأقساط في صورة؟» اتشال من شاشة الخطة لحد ما مسار الصورة يبقى موجود.

## [1.6.0] - 2026-12-13

**1.6.0 (8)**

- صفحة «الاشتراكات والأقساط»: تاب الأقساط بإجمالي القسط الشهري والتوقّع والقسط الجاي، وتاب الاشتراكات بتشغيل وإيقاف، وتفاصيل الخطة بسجل دفعاتها وتذكير قبل كل قسط.
- خطة جديدة: المبلغ والعدد، والمعاينة بالقسط الشهري وآخر قسط، وأسماء شركات التقسيط. لو المبلغ مش بينقسم بالتساوي الحفظ مقفول لحد ما تتقرر قاعدة التقريب.
- كارت على الرئيسية تحت الرصيد بيفتح الصفحة، ونفس أرقامها.
- نص الرسالة الأصلية بيتعرض باتجاهه: رسالة إنجليزي جوه شاشة عربي بقت النقطة في آخرها في مكانها الصح، في كل الشاشات اللي بتعرض رسالة خام.
- المرسل اللي مالوش بنك في السجل بياخد أول حرف من كل كلمة («MW»، «PS») بدل حرفين مقطوعين من أول كلمة.
- شحن رصيد الموبايل عنوانه «شحن رصيد موبايل» وتصنيفه «فواتير واتصالات»، مش قطعة من نص الرسالة ولا «رسوم بنكية» بسبب «Service Fee».
- رسالة تحويل بتحكي رسومها («Transfer Fee» و«Total Debited») بقت تحويل، مش رسوم بنكية.

**1.6.0 (7)**

- قراءة الرسايل بقت أوسع: «ج.م» كعملة، ورسالة الرصيد لوحدها مش حركة، و«عكس عملية» بالعربي دخل، وشحن الموبايل الإنجليزي مصروف، و«استخدام البطاقة» بتتقري، واسم التاجر من الأقواس ومن «for your X subscription»، واسم البنك مش اسم تاجر.
- تحويل المحفظة: الطرف التاني بيتخزن ويتعرض، والرسالة نوعها تحويل محفظة، وفيه خانة اختيارية لرقم المحفظة على الحساب.
- معاملات المحاكاة: صفحة بتوريك الصفوف المولّدة قبل الحذف، والحذف بيرجّع أثرها على الرصيد، وبيشيل الحسابات الأربعة المزروعة بس لو مفيش عليها رسالة حقيقية.
- إعادة قراءة الرسايل المحفوظة بالقراءة الجديدة، وبتقولك كام صف هيتغيّر قبل ما تنفّذ.
- قايمة المعاملات: «لسه فيه معاملات أقدم» بيختفي لما الكل يتحمّل، وتحديث الخلفية مش بيرجّع القايمة لأول صفحة.
- إصلاح بطاقة الائتمان: مابقتش تعرض حد متاح بالسالب، وبتنتظر رسالة بالحد.
- رقم الإصدار اللي في الإعدادات بقى بيتقري من التطبيق نفسه، فمش ممكن يقول رقم قديم.

## [1.5.0] - 2026-12-12

**1.5.0 (6)**

- قايمة «رسائل محتاجة مراجعة»: الرسالة اللي مش عارفين نقراها بقت بتستناك، تسجّلها أو تتجاهلها، بدل ما تفضل في الصندوق من غير ما تعرف.
- قفل التطبيق: بصمة أو رقم سر الجهاز، ومدة بتحددها قبل ما يقفل، والأرقام مش بتبان في صورة التطبيقات الأخيرة.
- فلتر في الرئيسية بالحساب، وفيه «من غير حساب» عشان تشوف اللي لسه محتاج تحديد.
- شريط الأرقام فوق بقى بيحسب المعاملات المربوطة بحساباتك بس، فالمجموع ما بيتلخبطش بمعاملة من غير حساب.
- إصلاح آخر أربعة أرقام: الحساب المقنّع بقى بياخد الأربعة اللي بعد القناع، مش أول أربعة في الرسالة.
- المحاكاة الكبيرة بقت بتحط كل رسالة على بنكها، فالمعاملات بتتربط بحساباتها، والرسايل المولّدة معلّمة، وفيه مسح آمن للمولّد بس بدل مسح كل حاجة.

## [1.4.0] - 2026-12-12

**1.4.0 (5)**

- التطبيق شايل خطه جواه، فشكله زي ما هو على أي تليفون.
- كارت الحساب بياخد ألوان البنك ونقشته، واللوجو بقى له هامش بدل ما يبقى لازق في الحرف.
- منتقي المحافظ فيه قسم للمحافظ وبحث، وكل محفظة ليها علامتها.
- فلتر وترتيب على آخر المعاملات.
- مزامنة الحسابات: بتربط الرسائل القديمة بحساباتك، وبتوريك اللي هيتغيّر قبل ما تحفظ.
- قايمة بالمعاملات اللي من غير حساب، تحددها بإيدك من الإعدادات.
- إصلاح الرصيد: المعاملة اللي بتتسجل على حساب بتحرّكه، سواء التطبيق كان مفتوح أو مقفول، وسواء الربط كان لوحده أو بإيدك.
- خانة الرصيد بقت تقرا الأرقام العربية.
- الرسالة الواحدة مابقتش تتحول لمعاملتين.
- شريحة الحالة بقت تقول حاجة واحدة بدل اتنين.

## [1.3.0] - 2026-12-12

**1.3.0 (4)**

### Minor — new features and behaviour changes
- A transaction row is named from the message body only. When the body names a
  merchant or a person the name is unchanged (CARREFOUR EGYPT, JOHN DOE, UBER
  EGYPT); when it names nobody the row shows the operation: «سحب ATM»، «مرتب»،
  «إيداع من 01098765432»، «تحويل إلى 01012345678»، «فاتورة كهرباء»،
  «إيداع بطاقة»، «خصم من الحساب».
- The bank that sent the SMS is never used as the merchant name any more. That
  was the fallback, so an unnamed debit used to be titled «NBE».
- A number the message states stays in the title next to the type instead of
  being dropped: «إيداع من 01098765432»، «تحويل إلى 01012345678».
- A withdrawal is titled «سحب ATM» and the branch it names is not used. This
  replaces the 1.2.0 behaviour that printed the branch name.
- The bank marker in the row is the bank's own logo on a plate instead of the
  text code. A bank with no logo file (Vodafone Cash is not on the CBE register)
  keeps its text monogram, so the space is never empty.
- The row's subtitle no longer repeats the title: a type title carries
  «رسالة SMS» only, a merchant title keeps its category.
- A withdrawal lands on the `atm_withdrawal` category instead of «أخرى», and
  salary on `salary`.

### Internal — does not move the number
- Schema 6. Rows already in the database are relabelled once, during the
  5 → 6 upgrade, and only when the stored title is exactly what the old rule
  would have written from the same message text. A title he edited by hand, an
  empty title, and a row with no stored sender (written before schema 2, where
  the old rule used the sender as the default name) are left alone rather than
  guessed at. The run writes its own counts — changed / kept / no sender — to
  `app_meta` under `labels_backfill_1_3_0`, which is also what stops a second
  run. Cost on his phone: order of one to two seconds on the first launch after
  the update, once.
- `categoryFor` resolves a stored value that equals a category's own Arabic name,
  so the parser stores registry labels («سحب ATM»، «راتب») without a keyword
  entry per category.
- `ParsedSmsResult.operation` carries the kind the title came from.
- The reference images that show the transaction list were taken again on the
  CI renderer for nav_capture, detail_sheet_capture, merchants_alias_capture,
  analytics_capture and analytics_summary_capture.

## [1.2.0] - 2026-12-12

**1.2.0 (3)**

### Minor — new features and behaviour changes
- The old SMS backlog is now behind «استيراد من الرسايل القديمة» in Settings, بياناتك.
  It is imported only when he presses it.
- Launch imports new messages only. Clearing the data leaves the app empty, and
  the old backlog is no longer pulled in on every start.
- Analytics uses one spending rule everywhere: a move between his own accounts is
  neither income nor spending, a transfer to another person is spending, and a
  refund reduces spending instead of counting as income.

### Patch — fixes only
- The ring, the ranked list and the month summary card now print the same numbers
  for the same month, so the percentage in the ring matches the row under it.

### Internal — does not move the number
- The database schema is 5, with an app_meta watermark for the import backlog.
- Each capture suite photographs its own database instead of a run-wide shared
  one, and a missing reference image now fails the test instead of passing
  silently.
- A test now pins the merchant name that ends at a full stop. The parser already
  handled it; nothing in the app changed for it.

### Known limit
- Clearing storage from Android's own settings cannot be told apart from a fresh
  install, so it imports messages from the install date again. Clearing from
  inside the app keeps it empty, and that is the supported path.

Commits: `v0.0.2-combined..68701b6` (9 commits).

## [1.1.0] - 2026-12-12

**1.1.0 (2)** — tagged `v0.0.2-combined` when it was published; the second build
he received.

### Minor — new features and behaviour changes
- A 51-category registry with custom categories he can add himself, and a
  migration that keeps every existing row.
- The full Central Bank bank register with the official logos, and a bank picker
  when adding an account.
- Card chip, ranked spending breakdown, settings page and a crash-log screen.
- Analytics by shop, one row per shop, starting with Carrefour.
- A message that arrives while the app is open is imported straight away, and the
  queue is drained when the app comes back to the foreground.

### Patch — fixes only
- A queued record that cannot be read is never acknowledged, so it is retried
  rather than lost.
- The parser never uses the bank name as the merchant when the message names one,
  and reads masked card tails and the merchant named after the amount.
- A move between his own accounts is recorded as a debit on the account the money
  leaves, filed as a transfer, and left out of both income and spending.

### Internal — does not move the number
- The database layer is the one from the morning build, and each service uses its
  own handle instead of the shared one.

Commits: `v0.0.1-morning..v0.0.2-combined` (22 commits).

## [1.0.0] - 2026-12-12

**1.0.0 (1)** — tagged `v0.0.1-morning` when it was published; the first build he
received.

### Major — the first build
- Reads SMS and notifications from Egyptian banks and wallets, stores everything
  in a local SQLite database, and backs up and restores to JSON.
- Arabic interface, right to left, with a dark and a light theme.

### Patch — fixes only
- Carries the mandatory 1000-message test, a confirmation before clearing data,
  duplicate-message checks, an account-matching fallback, transfer classification
  priority, and JSON backup validation.

The second build also displayed 1.0.0 in the app, because the version was not
being stepped per build yet. It is written here as 1.1.0 so the history reads in
order; nothing he installed reported 1.1.0 at the time.

Commit: `1e24711`, tagged `v0.0.1-morning`.
