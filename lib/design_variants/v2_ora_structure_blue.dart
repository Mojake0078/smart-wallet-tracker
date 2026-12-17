// النسخة ٢: نفس هيكل ORA بالظبط، بلوحة أزرق/أبيض.
//
// الأزرق اختيار مني (درجة واحدة مظبوطة للتباين) — مش أصل ولا لون متاخد من
// ORA. الغرض من النسخة دي إن محمد يشوف فرق اللون بعينه، فكل حاجة تانية
// (الأرقام، الترتيب، المسافات، الخط) مطابقة للنسخة ١ بالحرف.
import 'package:flutter/material.dart';

import 'ora_structure.dart';
import 'variant_data.dart';
import 'variant_kit.dart';

class Variant2Home extends StatelessWidget {
  const Variant2Home({super.key, required this.data, required this.dark});

  final VariantData data;
  final bool dark;

  @override
  Widget build(BuildContext context) =>
      OraHomeScreen(data: data, palette: dark ? kV2Dark : kV2Light);
}

class Variant2Transactions extends StatelessWidget {
  const Variant2Transactions({
    super.key,
    required this.data,
    required this.dark,
  });

  final VariantData data;
  final bool dark;

  @override
  Widget build(BuildContext context) =>
      OraTransactionsScreen(data: data, palette: dark ? kV2Dark : kV2Light);
}
