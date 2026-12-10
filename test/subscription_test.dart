import 'package:flutter_test/flutter_test.dart';
import 'package:hamyon/data/subscription.dart';

void main() {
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
