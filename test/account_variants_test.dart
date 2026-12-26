// قواعد «أكتر من كتابة لنفس الحساب»: التوحيد، والعيوب، والمطابقة، والخبط.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/account_variants.dart';

void main() {
  group('التوحيد', () {
    test('أرقام عربية وأشكال القناع بتبقى قيمة واحدة', () {
      expect(normalizeAccountTail('٦٥٢٠'), '6520');
      expect(normalizeAccountTail(' a4b2 '), 'A4B2');
      expect(normalizeAccountTail('x007'), 'X007');
      expect(normalizeAccountTail('*007'), 'X007');
      expect(normalizeAccountTail('•007'), 'X007');
      expect(normalizeAccountTail('XX-07'), 'XX07');
    });
  });

  group('عيوب الكتابة', () {
    test('أي كتابة صاحب الحساب كتبها مقبولة', () {
      expect(tailIssue('6520'), isNull);
      expect(tailIssue('A4B2'), isNull);
      expect(tailIssue('007'), isNull);
      expect(tailIssue('x007'), isNull);
      expect(tailIssue('xx07'), isNull);
      expect(tailIssue('07'), isNull);
      expect(tailIssue('65-20'), isNull);
    });

    test('اللي مش كتابة خالص مرفوض', () {
      expect(tailIssue(''), TailIssue.empty);
      // حرف واحد مش كتابة حساب.
      expect(tailIssue('7'), TailIssue.tooShort);
      expect(tailIssue('65200'), TailIssue.tooLong);
      expect(tailIssue('65#20'), TailIssue.badChar);
      // قناع كله من غير أي حرف ظاهر.
      expect(tailIssue('XXXX'), TailIssue.tooFewVisible);
    });

    test('رسالة العيب عربية ومفهومة', () {
      expect(
        tailIssueMessage(TailIssue.tooFewVisible),
        'لازم حرف ظاهر على الأقل',
      );
      expect(tailIssueMessage(TailIssue.tooLong), 'أربع خانات بالكتير');
    });
  });

  group('المطابقة', () {
    test('نفس الكتابة بأشكال مختلفة بتطابق', () {
      expect(tailMatchesVariant('007', 'X007'), isTrue);
      expect(tailMatchesVariant('X007', '007'), isTrue);
      expect(tailMatchesVariant('X007', 'XX07'), isTrue);
      expect(tailMatchesVariant('6520', '6520'), isTrue);
      // رسالة مقنّعة بأربع خانات بتطابق الرقم الكامل.
      expect(tailMatchesVariant('6520', 'X520'), isTrue);
      expect(tailMatchesVariant('X520', '6520'), isTrue);
    });

    test('كتابة من ٣ خانات ما بتاخدش رسالة كتبت الأربعة كاملين', () {
      expect(tailMatchesVariant('520', '6520'), isFalse);
      expect(tailMatchesVariant('520', 'X520'), isTrue);
    });

    test('حساب مختلف مش بيتطابق', () {
      expect(tailMatchesVariant('007', '6520'), isFalse);
      // «X411» قناع على أول خانة، فالظاهر 411 — وآخر «4411» هو 411 فعلًا.
      expect(tailMatchesVariant('4411', 'X411'), isTrue);
      expect(tailMatchesVariant('4411', 'X412'), isFalse);
    });
  });

  // الدالة دي بقت بتلاقي الحسابات اللي ممكن تتخبط، مش بترفض الحفظ: المستخدم
  // هو اللي بيختار وقت الرسالة.
  group('الحسابات اللي ممكن تتخبط', () {
    final List<Map<String, Object?>> accounts = <Map<String, Object?>>[
      <String, Object?>{
        'id': 1,
        'bank_name': 'CIB',
        'last4': '6520',
        'closed_at': null,
      },
      <String, Object?>{
        'id': 2,
        'bank_name': 'CIB',
        'last4': '007',
        'closed_at': null,
      },
      <String, Object?>{
        'id': 3,
        'bank_name': 'NBE',
        'last4': '4411',
        'closed_at': null,
      },
    ];

    test('كتابة من ٣ أرقام بتخبط الحساب اللي آخره نفس التلاتة', () {
      // رسالة «X520» تنفع للحسابين، فالحفظ بيوقف بدل ما يختار.
      final List<TailCollision> found = tailCollisions(
        bankName: 'CIB',
        variants: <String>['520'],
        accounts: accounts,
      );
      expect(found, hasLength(1));
      expect(found.single.otherAccountId, 1);
    });

    test('كتابة من ٣ أرقام مالهاش شبيه في نفس البنك بتعدي', () {
      expect(
        tailCollisions(
          bankName: 'CIB',
          variants: <String>['931'],
          accounts: accounts,
        ),
        isEmpty,
      );
    });

    test('الكتابة المقنّعة بتخبط الحساب اللي نفس أرقامه', () {
      final List<TailCollision> found = tailCollisions(
        bankName: 'CIB',
        variants: <String>['x520'],
        accounts: accounts,
      );
      expect(found, hasLength(1));
      expect(found.single.otherAccountId, 1);
      expect(found.single.variant, 'X520');
    });

    test('نفس الكتابة في بنك تاني مش خبط', () {
      expect(
        tailCollisions(
          bankName: 'CIB',
          variants: <String>['4411'],
          accounts: accounts,
        ),
        isEmpty,
      );
    });

    test('التكرار جوّه نفس الحساب بيتكشف', () {
      expect(
        duplicateTails(<String>['6520', ' 6520 ', '٦٥٢٠', 'x520']),
        <String>['6520'],
      );
    });
  });
}
