// GENERATED from tokens.json by gen_dart.py — edit tokens.json, not this file.
import 'package:flutter/material.dart';

import 'app_theme_tokens.dart';
import 'themes/original_theme.dart';
import 'themes/raseen_theme.dart';
import 'themes/nabd_theme.dart';
import 'themes/safi_theme.dart';

/// Every theme the picker can offer, in the order the settings screen shows
/// them: today's look first, then the three approved directions.
const Map<AppThemeId, Map<Brightness, AppThemeTokens>> kAppThemes = {
  AppThemeId.original: OriginalTheme.all,
  AppThemeId.raseen: RaseenTheme.all,
  AppThemeId.nabd: NabdTheme.all,
  AppThemeId.safi: SafiTheme.all,
};

AppThemeTokens tokensFor(AppThemeId id, Brightness brightness) =>
    kAppThemes[id]?[brightness] ?? OriginalTheme.all[brightness]!;

/// Row data for the theme picker (name + the two colours that identify it).
class ThemePickerEntry {
  const ThemePickerEntry({required this.id, required this.nameAr, required this.nameEn, required this.swatches});
  final AppThemeId id;
  final String nameAr;
  final String nameEn;
  final List<Color> swatches;
}

List<ThemePickerEntry> themePickerEntries(Brightness brightness) => [
  for (final AppThemeId id in AppThemeId.values)
    ThemePickerEntry(
      id: id,
      nameAr: tokensFor(id, brightness).nameAr,
      nameEn: tokensFor(id, brightness).nameEn,
      swatches: [
        tokensFor(id, brightness).colours.primary,
        tokensFor(id, brightness).colours.bg,
        tokensFor(id, brightness).colours.cardFace,
      ],
    ),
];
