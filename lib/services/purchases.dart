import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';

import '../state/store.dart';

/// Obuna mahsulot identifikatorlari.
/// Ular Play Console (Subscriptions) va App Store Connect'da AYNAN shu nom bilan yaratilishi kerak.
class SubscriptionProducts {
  static const monthly = 'hamyon_premium_monthly';
  static const yearly = 'hamyon_premium_yearly';
  static const all = {monthly, yearly};
}

/// Xarid, qayta tiklash va serverda tekshirish oqimi.
///
/// Muhim: premium faqat serverda (Apple / Google) tasdiqlangandan keyin yoqiladi.
/// Serveri sozlanmagan bo'lsa xarid tasdiqlanmaydi.
class PurchaseService {
  PurchaseService(this._store);

  final Store _store;
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  final Map<String, ProductDetails> products = {};
  bool available = false;
  String? lastError;
  void Function()? onChanged;

  Future<void> init() async {
    available = await _iap.isAvailable();
    if (!available) return;
    _sub ??= _iap.purchaseStream.listen(_onPurchases, onError: (e) {
      lastError = e.toString();
      onChanged?.call();
    });
    await loadProducts();
  }

  Future<void> loadProducts() async {
    final res = await _iap.queryProductDetails(SubscriptionProducts.all);
    if (res.error != null) lastError = res.error!.message;
    products
      ..clear()
      ..addEntries(res.productDetails.map((p) => MapEntry(p.id, p)));
    onChanged?.call();
  }

  Future<void> buy(String productId) async {
    final product = products[productId];
    if (product == null) {
      lastError = "Obuna hozircha mavjud emas. Keyinroq urinib ko'ring.";
      onChanged?.call();
      return;
    }
    lastError = null;
    await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
  }

  Future<void> restore() async {
    lastError = null;
    await _iap.restorePurchases();
  }

  void dispose() {
    _sub?.cancel();
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.pending:
          break;
        case PurchaseStatus.error:
          lastError = p.error?.message ?? "To'lov amalga oshmadi";
          break;
        case PurchaseStatus.canceled:
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _verifyAndActivate(p);
          break;
      }
      if (p.pendingCompletePurchase) {
        await _iap.completePurchase(p);
      }
    }
    onChanged?.call();
  }

  Future<void> _verifyAndActivate(PurchaseDetails p) async {
    if (!SubscriptionProducts.all.contains(p.productID)) return;
    if (_store.serverUrl.isEmpty) {
      lastError = "Obunani tasdiqlash uchun server manzilini sozlang (Sozlamalar).";
      return;
    }
    try {
      final res = await http
          .post(
            Uri.parse('${_store.serverUrl}/subscription/verify'),
            headers: {
              'authorization': 'Bearer ${_store.syncKey}',
              'content-type': 'application/json',
            },
            body: jsonEncode({
              'platform': Platform.isIOS ? 'ios' : 'android',
              'productId': p.productID,
              'receipt': p.verificationData.serverVerificationData,
            }),
          )
          .timeout(const Duration(seconds: 25));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && body['active'] == true) {
        final expires = DateTime.fromMillisecondsSinceEpoch(body['expiresAt'] as int);
        await _store.activatePremium(expires);
        lastError = null;
      } else {
        lastError = body['message']?.toString() ?? "Obuna tasdiqlanmadi";
      }
    } catch (e) {
      lastError = "Tarmoq xatosi: obunani tasdiqlab bo'lmadi";
    }
  }
}
