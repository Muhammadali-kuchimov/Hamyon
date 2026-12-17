import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../services/notifications.dart';
import '../state/store.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  String _currency = 'UZS';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final store = context.read<Store>();
    store.name = _name.text;
    store.currency = _currency;
    await Notifier.instance.requestPermission();
    store.onboarded = true;
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    const features = [
      (CupertinoIcons.waveform, Color(0xFF007AFF), 'Ayting — biz yozamiz', '«Kofe 25 ming» deng, summa va toifa o\'zi tushadi'),
      (CupertinoIcons.doc_text_viewfinder, Color(0xFF34C759), 'Chekni suratga oling', 'Summa va toifani avtomatik aniqlaymiz'),
      (CupertinoIcons.wifi_slash, Color(0xFF5856D6), 'Internetsiz ham ishlaydi', 'Ma\'lumotlar telefonda, internet bo\'lsa sinxronlanadi'),
      (CupertinoIcons.bell_fill, Color(0xFFFF9500), 'O\'z vaqtida eslatamiz', 'Vazifalar, qarz muddatlari va tug\'ilgan kunlar'),
    ];
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(gradient: AppColors.cardGradient, borderRadius: BorderRadius.circular(16)),
              alignment: Alignment.center,
              child: const Icon(CupertinoIcons.creditcard_fill, size: 32, color: Colors.white),
            ),
            Gap.m,
            Text('Hamyon', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
            Gap.xs,
            Text('Pul, qarz va ishlar —\nbitta daftarda.', style: Theme.of(context).textTheme.headlineLarge),
            Gap.s,
            Text('Hamyon xarajatlaringizni, qarzlaringizni, omboringizni va rejalaringizni bir joyda yuritadi.',
                style: TextStyle(color: muted, height: 1.45, fontSize: 15)),
            Gap.l,
            for (final f in features)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Row(children: [
                  IconTile(icon: f.$1, color: f.$2, size: 40),
                  Gap.m,
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.$3, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                      Text(f.$4, style: TextStyle(color: muted, fontSize: 13)),
                    ]),
                  ),
                ]),
              ),
            Gap.m,
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Ismingiz', prefixIcon: Icon(CupertinoIcons.person)),
            ),
            Gap.m,
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in currencies)
                  ChoiceChip(
                    label: Text('$c · ${currencySymbol(c)}'),
                    selected: _currency == c,
                    onSelected: (_) => setState(() => _currency = c),
                  ),
              ],
            ),
            Gap.l,
            FilledButton(onPressed: _start, child: const Text('Boshlash')),
          ],
        ),
      ),
    );
  }
}
