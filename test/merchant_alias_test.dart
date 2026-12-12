// صيغ نفس المحل بتتجمّع على مفتاح واحد، واللي مش في القائمة بيتنضّف بس.
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_bank_tracker_egypt/merchant_alias.dart';

void main() {
  test('the three Carrefour spellings land on one key', () {
    final Set<String> keys = <String>{
      merchantKey('CARREFOUR'),
      merchantKey('CARREFOUR EGYPT'),
      merchantKey('Carrefour Egypt'),
      merchantKey('  carrefour   egypt.  '),
    };
    expect(keys, <String>{'كارفور'});
  });

  test('an unknown merchant keeps its own name, cleaned', () {
    expect(merchantKey('TALABAT EGYPT'), 'TALABAT EGYPT');
    expect(merchantKey('Talabat Egypt'), merchantKey('TALABAT EGYPT'));
    expect(merchantKey('Uber Trip,'), 'UBER TRIP');
    expect(merchantKey('   '), '');
  });

  test('Carrefour does not swallow a different shop', () {
    expect(merchantKey('CARREFOUR MARKET'), 'CARREFOUR MARKET');
  });
}
