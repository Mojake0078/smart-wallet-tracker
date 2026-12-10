import 'package:flutter/material.dart';

import 'bank_logo.dart';
import 'wallet_amount_format.dart';

class WalletAccountRow extends StatelessWidget {
  const WalletAccountRow({
    super.key,
    required this.name,
    required this.last4,
    required this.balance,
  });

  final String name;
  final String last4;
  final num balance;

  int? get _approvedLogo => const {
        'بنك مصر': 1,
        'بنك مصر - Banque Misr': 1,
        'BM': 1,
        'Banque Misr': 1,
      }[name];

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final logo = kBankLogos[_approvedLogo];
    return Container(
      height: 57,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF1A2529) : Colors.white,
        border: Border.all(
          color: dark ? const Color(0xFF2A3539) : const Color(0xFFEAE9EA),
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              key: const Key('account-logo-square'),
              width: 36,
              height: 36,
              child: ColoredBox(
                color: logo == null
                    ? (dark ? const Color(0xFF263338) : const Color(0xFFF2F4F5))
                    : ((logo.needsLightPlate || _approvedLogo == 1)
                        ? const Color(0xFFF7F7F7)
                        : const Color(0xFF16202A)),
                child: logo == null
                    ? const Icon(Icons.account_balance, size: 19)
                    : Padding(
                        padding: const EdgeInsets.all(2),
                        child: Image.asset(logo.asset, fit: BoxFit.contain),
                      ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    name,
                    key: const Key('account-row-name'),
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'ينتهي بـ: \u2066***$last4\u2069',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontSize: 11,
                      color: dark
                          ? const Color(0xFFB4C1C5)
                          : const Color(0xFF526169),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 2,
            fit: FlexFit.tight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '${formatWalletAmount(balance)} ج.م',
                key: const Key('account-row-amount'),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
