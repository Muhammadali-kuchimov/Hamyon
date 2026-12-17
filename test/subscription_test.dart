import 'package:flutter_test/flutter_test.dart';
import 'package:hamyon/data/subscription.dart';

void main() {
  test("Yangi foydalanuvchi bepul", () {
    const s = Subscription();
    expect(s.isPremium, false);
    expect(s.isTrialActive, false);
    expect(s.daysRemaining, 0);
  });

  test('Premium muddati kelajakda bo\'lsa faol', () {
    final s = Subscription(
      plan: SubscriptionPlan.premium,
      expiresAt: DateTime.now().add(const Duration(days: 30)),
    );
    expect(s.isPremium, true);
    expect(s.isTrialActive, false);
  });

  test("Muddati o'tgan premium faol emas", () {
    final s = Subscription(
      plan: SubscriptionPlan.premium,
      expiresAt: DateTime.now().subtract(const Duration(days: 1)),
    );
    expect(s.isPremium, false);
  });

  test('Sinov muddati faol', () {
    final s = Subscription(trialEndsAt: DateTime.now().add(const Duration(days: 7)));
    expect(s.isPremium, true);
    expect(s.isTrialActive, true);
  });

  test('toMap / fromMap aylanma', () {
    final exp = DateTime.utc(2030, 1, 1);
    final s = Subscription(plan: SubscriptionPlan.premium, expiresAt: exp);
    final back = Subscription.fromMap(s.toMap());
    expect(back.plan, SubscriptionPlan.premium);
    expect(back.expiresAt, exp);
  });

  group('Subscription', () {
    test('free subscription has no active trial or premium access', () {
      const subscription = Subscription();
      expect(subscription.isTrialActive, isFalse);
      expect(subscription.isPremium, isFalse);
      expect(subscription.daysRemaining, 0);
    });

    test('active trial grants premium access', () {
      final subscription = Subscription(
        trialEndsAt: DateTime.now().add(const Duration(days: 7)),
      );
      expect(subscription.isTrialActive, isTrue);
      expect(subscription.isPremium, isTrue);
      expect(subscription.daysRemaining, greaterThanOrEqualTo(6));
    });

    test('expired trial does not grant premium access', () {
      final subscription = Subscription(
        trialEndsAt: DateTime.now().subtract(const Duration(days: 1)),
      );
      expect(subscription.isTrialActive, isFalse);
      expect(subscription.isPremium, isFalse);
      expect(subscription.daysRemaining, 0);
    });

    test('subscription survives serialization round trip', () {
      final original = Subscription(
        plan: SubscriptionPlan.premium,
        expiresAt: DateTime.now().add(const Duration(days: 30)),
      );
      final restored = Subscription.fromMap(original.toMap());
      expect(restored.plan, SubscriptionPlan.premium);
      expect(restored.isPremium, isTrue);
    });
  });
}
