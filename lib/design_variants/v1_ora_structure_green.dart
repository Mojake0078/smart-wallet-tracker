// النسخة ١: هوية محمد زي ما هي (الأخضر #10B981، خط IBM Plex Sans Arabic،
// نفس توكنز Material 3 بتاعته) وهيكل ORA.
//
// الهيكل نفسه في ora_structure.dart، والنسخة ٢ بتستدعيه بلوحة تانية. الملف
// ده هو اللي بيتشال لو النسخة دي اترفضت.
import 'package:flutter/material.dart';

import 'ora_structure.dart';
import 'variant_data.dart';
import 'variant_kit.dart';

class Variant1Home extends StatelessWidget {
  const Variant1Home({super.key, required this.data, required this.dark});

  final VariantData data;
  final bool dark;

  @override
  Widget build(BuildContext context) =>
      OraHomeScreen(data: data, palette: dark ? kV1Dark : kV1Light);
}

class Variant1Transactions extends StatelessWidget {
  const Variant1Transactions({
    super.key,
    required this.data,
    required this.dark,
  });

  final VariantData data;
  final bool dark;

  @override
  Widget build(BuildContext context) =>
      OraTransactionsScreen(data: data, palette: dark ? kV1Dark : kV1Light);
}
