enum SubscriptionPlan {
  free,
  premium,
}

class Subscription {
  final SubscriptionPlan plan;
  final DateTime? expiresAt;
  final DateTime? trialEndsAt;

  const Subscription({
    this.plan = SubscriptionPlan.free,
    this.expiresAt,
    this.trialEndsAt,
  });

  bool get isTrialActive =>
      trialEndsAt != null && trialEndsAt!.isAfter(DateTime.now());

  bool get isPremium {
    final now = DateTime.now();

    return (plan == SubscriptionPlan.premium &&
            expiresAt != null &&
            expiresAt!.isAfter(now)) ||
        (trialEndsAt != null && trialEndsAt!.isAfter(now));
  }

  bool get isTrialActive =>
      trialEndsAt != null && trialEndsAt!.isAfter(DateTime.now());

  int get daysRemaining {
    final end =
        trialEndsAt?.isAfter(DateTime.now()) == true ? trialEndsAt : expiresAt;

    if (end == null || !isPremium) return 0;

    return end.difference(DateTime.now()).inDays;
  }

  Map<String, dynamic> toMap() => {
        'plan': plan.name,
        'expiresAt': expiresAt?.toIso8601String(),
        'trialEndsAt': trialEndsAt?.toIso8601String(),
      };

  factory Subscription.fromMap(Map<String, dynamic> map) {
    return Subscription(
      plan: map['plan'] == 'premium'
          ? SubscriptionPlan.premium
          : SubscriptionPlan.free,
      expiresAt:
          map['expiresAt'] != null ? DateTime.tryParse(map['expiresAt']) : null,
      trialEndsAt: map['trialEndsAt'] != null
          ? DateTime.tryParse(map['trialEndsAt'])
          : null,
    );
  }
}
