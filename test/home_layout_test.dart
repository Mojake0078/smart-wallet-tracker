// ترتيب أقسام الرئيسية والستايل: القراءة والكتابة والنقل.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/home_layout.dart';

class _FakeStore implements HomeLayoutStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> readMeta(String key) async => values[key];

  @override
  Future<void> writeMeta(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  test('defaults: كل الأقسام موجودة بالترتيب الافتراضي', () {
    const HomeLayout layout = HomeLayout.defaults;
    expect(layout.order, kDefaultHomeOrder);
    expect(layout.style, kHomeStyleGreen);
    expect(layout.order.length, HomeSection.values.length);
  });

  test('encode/decode: الترتيب والستايل بيرجعوا زي ما هما', () {
    final HomeLayout layout = HomeLayout.defaults.copyWith(
      order: <HomeSection>[
        HomeSection.recent,
        HomeSection.spendToday,
        HomeSection.accounts,
        HomeSection.quickActions,
      ],
      style: kHomeStyleBlue,
    );
    final HomeLayout back = HomeLayout.decode(layout.encode());
    expect(back.order, layout.order);
    expect(back.style, kHomeStyleBlue);
  });

  test('decode متسامح: مفيش بيانات، أو JSON بايظ، أو ستايل مش معروف', () {
    expect(HomeLayout.decode(null).order, kDefaultHomeOrder);
    expect(HomeLayout.decode('').style, kHomeStyleGreen);
    expect(HomeLayout.decode('{oops').order, kDefaultHomeOrder);
    expect(HomeLayout.decode('{"order":["recent"],"style":"rainbow"}').style,
        kHomeStyleGreen);
    // قسم واحد بس محفوظ: الباقي بيتحط وراه بترتيبه الافتراضي
    expect(
      HomeLayout.decode('{"order":["recent"]}').order,
      <HomeSection>[
        HomeSection.recent,
        HomeSection.spendToday,
        HomeSection.accounts,
        HomeSection.quickActions,
      ],
    );
    // قسم مش موجود في الكود بيتشال بدل ما يظهر كاسم فاضي
    expect(
      HomeLayout.decode('{"order":["ghost","accounts"]}').order.first,
      HomeSection.accounts,
    );
    // تكرار قسم مايتحفظش مرتين
    expect(
      HomeLayout.decode('{"order":["recent","recent"]}').order
          .where((HomeSection s) => s == HomeSection.recent)
          .length,
      1,
    );
  });

  test('moveTo: النقل بيحافظ على كل الأقسام', () {
    final List<HomeSection> moved = HomeLayout.moveTo(
      kDefaultHomeOrder,
      0,
      3,
    );
    expect(moved.length, kDefaultHomeOrder.length);
    expect(moved.toSet(), kDefaultHomeOrder.toSet());
    expect(moved.last, HomeSection.spendToday);
    // فهرس غلط مايكسرش حاجة
    expect(HomeLayout.moveTo(kDefaultHomeOrder, 9, 0), kDefaultHomeOrder);
  });

  test('save/load: الترتيب بيفضل بعد ما التطبيق يقفل ويفتح', () async {
    final _FakeStore store = _FakeStore();
    final HomeLayout layout = HomeLayout.defaults.copyWith(
      order: HomeLayout.moveTo(kDefaultHomeOrder, 3, 0),
      style: kHomeStyleBlue,
    );
    await layout.save(store);
    expect(store.values.containsKey(kHomeLayoutMetaKey), isTrue);

    final HomeLayout loaded = await HomeLayout.load(store);
    expect(loaded.order, layout.order);
    expect(loaded.style, kHomeStyleBlue);
  });

  test('isDefault: بيعرف الافتراضي من المتغيّر', () {
    expect(HomeLayout.defaults.isDefault, isTrue);
    expect(HomeLayout.defaults.copyWith(style: kHomeStyleBlue).isDefault,
        isFalse);
    expect(
      HomeLayout.defaults.copyWith(order: HomeLayout.moveTo(
        kDefaultHomeOrder,
        0,
        2,
      )).isDefault,
      isFalse,
    );
  });
}
