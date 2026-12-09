
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../state/store.dart';

const _monthlyProduct = 'uz.hamyon.premium.monthly';
const _yearlyProduct = 'uz.hamyon.premium.yearly';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> with WidgetsBindingObserver {
  final _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;
  List<ProductDetails> _products = [];
  List<dynamic> _plans = [];
  bool _loading = true;
  bool _storeAvailable = false;
  bool _busy = false;
  String? _message;
  Map<String, dynamic>? _subscription;

  bool get _nativeStore => !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
       defaultTargetPlatform == TargetPlatform.iOS);

  String _base(Store store) => store.serverUrl.replaceFirst(RegExp(r'/+$'), '');

  Map<String, String> _headers(Store store) => {
    'authorization': 'Bearer ${store.syncKey}',
    'content-type': 'application/json',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_nativeStore) {
      _purchaseSubscription = _iap.purchaseStream.listen(
        _onPurchaseUpdates,
        onError: (Object error) => _show('Do\'kon xarid xatosi: $error'),
      );
    }
    unawaited(_load());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_load());
  }

  Future<void> _load() async {
    final store = context.read<Store>();
    if (store.serverUrl.isNotEmpty) {
      try {
        final response = await http.get(
          Uri.parse('${_base(store)}/billing/me'),
          headers: _headers(store),
        ).timeout(const Duration(seconds: 12));
        if (response.statusCode == 200) {
          _subscription = jsonDecode(response.body) as Map<String, dynamic>;
          await store.refreshSubscription();
        }
        final catalog = await http.get(Uri.parse('${_base(store)}/billing/catalog'))
            .timeout(const Duration(seconds: 12));
        if (catalog.statusCode == 200) {
          _plans = (jsonDecode(catalog.body)['plans'] as List?) ?? [];
        }
      } catch (_) {
        _message = 'Serverga ulanib bo‘lmadi. Server manzilini tekshiring.';
      }
    } else {
      _message = 'Avval Sozlamalar bo‘limida server manzilini kiriting.';
    }

    if (_nativeStore) {
      try {
        _storeAvailable = await _iap.isAvailable();
        if (_storeAvailable) {
          final result = await _iap.queryProductDetails({_monthlyProduct, _yearlyProduct});
          _products = result.productDetails;
          if (result.error != null) _message = result.error!.message;
        }
      } catch (e) {
        _message = 'Google Play / App Store bilan aloqa xatosi: $e';
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _checkout(String planId, String provider) async {
    final store = context.read<Store>();
    if (store.serverUrl.isEmpty) return _show('Server manzili sozlanmagan.');
    setState(() => _busy = true);
    try {
      final response = await http.post(
        Uri.parse('${_base(store)}/billing/orders'),
        headers: _headers(store),
        body: jsonEncode({'planId': planId, 'provider': provider}),
      ).timeout(const Duration(seconds: 20));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 201 || data['paymentUrl'] == null) {
        throw Exception(data['error'] ?? 'Buyurtma yaratilmadi');
      }
      final uri = Uri.parse(data['paymentUrl'] as String);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw Exception('To‘lov sahifasini ochib bo‘lmadi');
      }
    } catch (e) {
      _show('To‘lovni boshlashda xatolik: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _buyStoreProduct(String productId) async {
    final store = context.read<Store>();
    if (store.serverUrl.isEmpty) return _show('Premiumni tasdiqlash uchun server manzili kerak.');
    final matches = _products.where((p) => p.id == productId);
    if (matches.isEmpty) return _show('Mahsulot Play Console / App Store Connect’da topilmadi.');
    setState(() => _busy = true);
    try {
      final response = await http.get(
        Uri.parse('${_base(store)}/billing/store/account'),
        headers: _headers(store),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw Exception('Hisob identifikatori olinmadi');
      final account = jsonDecode(response.body) as Map<String, dynamic>;
      final accountName = defaultTargetPlatform == TargetPlatform.iOS
          ? account['appStoreAccountToken'] as String
          : account['googlePlayAccountId'] as String;
      final param = PurchaseParam(productDetails: matches.first, applicationUserName: accountName);
      await _iap.buyNonConsumable(purchaseParam: param);
    } catch (e) {
      _show('Xaridni boshlashda xatolik: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      if (purchase.status == PurchaseStatus.pending) {
        if (mounted) setState(() => _message = 'To‘lov do‘kon tomonidan tasdiqlanmoqda…');
        continue;
      }
      if (purchase.status == PurchaseStatus.error) {
        _show('Xarid bajarilmadi: ${purchase.error?.message ?? 'Noma’lum xato'}');
        continue;
      }
      if (purchase.status != PurchaseStatus.purchased &&
          purchase.status != PurchaseStatus.restored) continue;

      final store = context.read<Store>();
      final provider = defaultTargetPlatform == TargetPlatform.iOS ? 'apple_app_store' : 'google_play';
      final verification = purchase.verificationData.serverVerificationData;
      try {
        final response = await http.post(
          Uri.parse('${_base(store)}/billing/store/verify'),
          headers: _headers(store),
          body: jsonEncode({
            'provider': provider,
            'productId': purchase.productID,
            if (provider == 'google_play') 'purchaseToken': verification,
            if (provider == 'apple_app_store') 'signedTransactionInfo': verification,
          }),
        ).timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) {
          final body = jsonDecode(response.body);
          throw Exception(body['error'] ?? 'Server xaridni tasdiqlamadi');
        }
        if (purchase.pendingCompletePurchase) await _iap.completePurchase(purchase);
        await store.refreshSubscription();
        if (mounted) {
          setState(() {
            _subscription = jsonDecode(response.body) as Map<String, dynamic>;
            _message = 'Premium obuna muvaffaqiyatli faollashtirildi.';
          });
        }
      } catch (e) {
        _show('Xarid serverda tasdiqlanmadi: $e. Qayta urinish uchun xaridni tiklang.');
      }
    }
  }

  Future<void> _restore() async {
    try {
      final store = context.read<Store>();
      final response = await http.get(
        Uri.parse('${_base(store)}/billing/store/account'),
        headers: _headers(store),
      ).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw Exception('Hisob identifikatori olinmadi');
      final account = jsonDecode(response.body) as Map<String, dynamic>;
      final accountName = defaultTargetPlatform == TargetPlatform.iOS
          ? account['appStoreAccountToken'] as String
          : account['googlePlayAccountId'] as String;
      await _iap.restorePurchases(applicationUserName: accountName);
      _show('Oldingi xaridlar tekshirilmoqda…');
    } catch (e) {
      _show('Xaridlarni tiklashda xatolik: $e');
    }
  }

  Future<void> _connectTelegram() async {
    final store = context.read<Store>();
    if (store.serverUrl.isEmpty) return _show('Server manzili sozlanmagan.');
    try {
      final response = await http.post(
        Uri.parse('${_base(store)}/telegram/link'),
        headers: _headers(store),
        body: '{}',
      ).timeout(const Duration(seconds: 12));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode != 200) throw Exception(data['error'] ?? 'Telegram sozlanmagan');
      await launchUrl(Uri.parse(data['url'] as String), mode: LaunchMode.externalApplication);
    } catch (e) {
      _show('Telegramni ulashda xatolik: $e');
    }
  }

  void _show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _purchaseSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cs = Theme.of(context).colorScheme;
    final active = _subscription?['active'] == true || store.isPremium;
    final expiry = _subscription?['expiresAt'];
    final expiryText = expiry is num
        ? DateTime.fromMillisecondsSinceEpoch(expiry.toInt()).toLocal().toString().split('.').first
        : (store.subscription.expiresAt?.toLocal().toString().split('.').first ?? '—');

    return Scaffold(
      appBar: AppBar(title: const Text('Hamyon Premium')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 36),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        const Icon(Icons.workspace_premium_rounded, size: 30),
                        const SizedBox(width: 10),
                        Expanded(child: Text(active ? 'Premium faol' : 'Bepul tarif', style: Theme.of(context).textTheme.titleLarge)),
                        Icon(active ? Icons.verified_rounded : Icons.lock_outline_rounded,
                          color: active ? Colors.green : cs.onSurfaceVariant),
                      ]),
                      const SizedBox(height: 8),
                      Text(active ? 'Amal qilish muddati: $expiryText' : 'Premium imkoniyatlarini yoqing va obunangizni barcha qurilmalarda ishlating.'),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Obuna rejasi', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (_nativeStore) ...[
                  if (!_storeAvailable)
                    const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('Google Play / App Store hozircha mavjud emas. Do‘kon ilovasida mahsulotlar sozlanganini tekshiring.'))),
                  if (_storeAvailable && _products.isEmpty)
                    const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('Premium mahsulotlari do‘konda topilmadi. Play Console yoki App Store Connect’da uz.hamyon.premium.monthly va uz.hamyon.premium.yearly mahsulotlarini yarating.'))),
                  for (final product in _products)
                    Card(
                      child: ListTile(
                        title: Text(product.title),
                        subtitle: Text(product.description.isEmpty ? product.price : '${product.description}\n${product.price}'),
                        trailing: FilledButton(
                          onPressed: _busy ? null : () => _buyStoreProduct(product.id),
                          child: const Text('Obuna bo‘lish'),
                        ),
                      ),
                    ),
                  TextButton.icon(onPressed: _busy ? null : _restore, icon: const Icon(Icons.restore), label: const Text('Xaridlarni tiklash')),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Text(
                      'Obuna tanlangan davr oxirida do‘kon qoidalariga muvofiq avtomatik yangilanishi mumkin. Bekor qilish va to‘lovlarni boshqarish Google Play yoki Apple Account obuna sozlamalarida amalga oshiriladi.',
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                  ),
                ] else if (kIsWeb) ...[
                  for (final plan in _plans)
                    Card(
                      child: ListTile(
                        title: Text(plan['title'] as String),
                        subtitle: Text((plan['configured'] == true)
                            ? '${plan['priceUzs']} so‘m'
                            : 'Narx serverda sozlanmagan'),
                        trailing: Wrap(spacing: 6, children: [
                          OutlinedButton(onPressed: _busy || plan['configured'] != true ? null : () => _checkout(plan['id'] as String, 'click'), child: const Text('Click')),
                          FilledButton(onPressed: _busy || plan['configured'] != true ? null : () => _checkout(plan['id'] as String, 'payme'), child: const Text('Payme')),
                        ]),
                      ),
                    ),
                ] else
                  const Card(child: Padding(padding: EdgeInsets.all(14), child: Text('Click/Payme web to‘lovlari veb-versiyada ko‘rsatiladi. Android va iOS ilovalarida tegishli do‘kon to‘lovi ishlatiladi.'))),
                const SizedBox(height: 18),
                Text('Telegram', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.telegram, size: 30),
                    title: const Text('Telegram botni ulash'),
                    subtitle: const Text('Obuna va to‘lov xabarnomalarini Telegram orqali oling.'),
                    trailing: const Icon(Icons.open_in_new_rounded),
                    onTap: _busy ? null : _connectTelegram,
                  ),
                ),
                if (_message != null) ...[
                  const SizedBox(height: 12),
                  Text(_message!, style: TextStyle(color: cs.onSurfaceVariant)),
                ],
                const SizedBox(height: 12),
                Text(
                  'To‘lov tasdiqlanishi server orqali tekshiriladi. Ilovadagi lokal ma’lumotning o‘zi Premium huquqini bermaydi.',
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ),
    );
  }
}
