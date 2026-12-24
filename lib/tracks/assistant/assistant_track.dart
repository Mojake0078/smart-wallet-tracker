// المساعد مسجّل كمسار ORA: سطر واحد بيتضاف في `oraTracks` من مسار الدمج.
//
//   kOraAssistantTrack,
//
// الصف بيفتح الشاشة من الإعدادات، والشاشة نفسها بتقرا بياناتها من القاعدة،
// فمفيش حاجة مطلوبة من `main.dart` غير السطر ده.
import 'package:flutter/material.dart';

import '../../app_icons.dart';
import '../track_registry.dart';
import 'assistant_page.dart';

/// المسار جاهز للتسجيل زي ما هو.
const OraTrack kOraAssistantTrack = OraTrack(
  id: 'assistant',
  arabicTitle: 'اسأل عن فلوسك',
  buildSettingsRow: buildAssistantSettingsRow,
);

/// صف الإعدادات اللي بيفتح شاشة المساعد.
Widget buildAssistantSettingsRow(BuildContext context) => ListTile(
      key: const Key('settings-ora-assistant'),
      leading: const Icon(AppIcons.chatCircleText),
      title: const Text('اسأل عن فلوسك'),
      subtitle: const Text('أسئلة جاهزة بتتحسب من حركاتك'),
      trailing: const Icon(AppIcons.caretLeft),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext _) => const AssistantPage(),
        ),
      ),
    );
