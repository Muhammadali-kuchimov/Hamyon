import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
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
      ('🎙️', 'Gapiring — yozib qo\'yamiz', '«Taksi 15 ming» deng, qolganini AI to\'ldiradi'),
      ('🧾', 'Chekni suratga oling', 'Summa va toifa avtomatik aniqlanadi'),
      ('📶', 'Internetsiz ishlaydi', 'Hammasi telefonda, internet bo\'lsa — sinxron'),
      ('⏰', 'Vaqtida eslatamiz', 'Vazifa, qarz muddati, tug\'ilgan kunlar'),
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
                  Text(f.$1, style: const TextStyle(fontSize: 26)),
                  Gap.m,
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(f.$2, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(f.$3, style: TextStyle(color: muted, fontSize: 13)),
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
