import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../services/purchases.dart';
import '../state/store.dart';
import '../widgets/common.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  late final PurchaseService _purchases;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _purchases = PurchaseService(context.read<Store>())
      ..onChanged = () {
        if (mounted) setState(() => _busy = false);
      };
    _purchases.init();
  }

  @override
  void dispose() {
    _purchases.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await action();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final muted = TextStyle(color: cs.onSurfaceVariant, fontSize: 13);
    final sub = store.subscription;

    String priceOf(String id, String fallback) => _purchases.products[id]?.price ?? fallback;

    return Scaffold(
      appBar: AppBar(title: const Text('Hamyon Premium')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
        children: [
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    store.isPremium
                        ? (store.isTrialActive
                            ? 'Sinov muddati: ${store.subscriptionDaysRemaining} kun qoldi'
                            : 'Premium faol: ${store.subscriptionDaysRemaining} kun qoldi')
                        : 'Premium obunasi yo\'q',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  Gap.xs,
                  Text('Cheksiz qarzlar, ombor, byudjet va bulutli sinxronlash.', style: muted),
                ],
              ),
            ),
          ),
          const SectionTitle('Tarif'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(CupertinoIcons.calendar),
                title: const Text('Oylik'),
                trailing: Text(priceOf(SubscriptionProducts.monthly, '—'), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: _busy || !_purchases.available ? null : () => _run(() => _purchases.buy(SubscriptionProducts.monthly)),
              ),
              ListTile(
                leading: const Icon(CupertinoIcons.calendar_badge_plus),
                title: const Text('Yillik'),
                subtitle: Text('Oyiga kam to\'lov', style: muted),
                trailing: Text(priceOf(SubscriptionProducts.yearly, '—'), style: const TextStyle(fontWeight: FontWeight.w700)),
                onTap: _busy || !_purchases.available ? null : () => _run(() => _purchases.buy(SubscriptionProducts.yearly)),
              ),
            ]),
          ),
          Gap.m,
          if (!_purchases.available)
            Text("Do'kon hozir mavjud emas. Internet va Play/App Store hisobingizni tekshiring.", style: muted),
          if (_purchases.lastError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_purchases.lastError!, style: const TextStyle(color: AppColors.expense)),
            ),
          Gap.m,
          OutlinedButton.icon(
            onPressed: _busy || !_purchases.available ? null : () => _run(_purchases.restore),
            icon: const Icon(CupertinoIcons.arrow_counterclockwise),
            label: const Text('Xaridlarni tiklash'),
          ),
          Gap.m,
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (sub.isPremium) ...[
            Gap.m,
            Text('Obuna istalgan vaqt Play Market / App Store sozlamalaridan bekor qilinadi.', style: muted),
          ],
          Gap.m,
          Text(
            'To\'lov Google Play yoki App Store orqali amalga oshadi. Obuna avtomatik yangilanadi.',
            style: muted,
          ),
        ],
      ),
    );
  }
}
