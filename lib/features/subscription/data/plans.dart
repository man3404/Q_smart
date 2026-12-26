import 'package:cloud_firestore/cloud_firestore.dart';

/// باقة اشتراك. [properties] و[tasks] = null تعني بلا حدود.
class Plan {
  const Plan(
    this.code,
    this.name, {
    this.properties,
    this.tasks,
    this.monthly = 0,
    this.yearly = 0,
  });

  final String code;
  final String name;
  final int? properties;
  final int? tasks;
  final int monthly;
  final int yearly;

  bool get isFree => code == 'free';

  int priceOf(String period) => period == 'yearly' ? yearly : monthly;

  /// ما يوفّره الدفع السنوي مقارنة بـ 12 شهرًا
  int get yearlySaving => monthly * 12 - yearly;
}

/// الباقات وأسعارها. القيم هنا افتراضية، ويغيّرها المدير من لوحة الإدارة
/// (app_config/plans) دون تحديث التطبيق.
/// ملاحظة: نفس الملف موجود في مشروع الإدارة، فعدّلهما معًا.
class PlanCatalog {
  const PlanCatalog(this.plans, {this.payment = ''});

  factory PlanCatalog.fromConfig(Map<String, dynamic>? data) {
    int number(String key, int fallback) {
      final v = data?[key];
      return v is num && v >= 0 ? v.toInt() : fallback;
    }

    return PlanCatalog([
      for (final p in defaults)
        Plan(
          p.code,
          p.name,
          properties: p.properties == null
              ? null
              : number('${p.code}_properties', p.properties!),
          tasks: p.tasks == null ? null : number('${p.code}_tasks', p.tasks!),
          monthly: number('${p.code}_monthly', p.monthly),
          yearly: number('${p.code}_yearly', p.yearly),
        ),
    ], payment: (data?['payment'] ?? '').toString().trim());
  }

  static const defaults = [
    Plan('free', 'المجانية', properties: 3, tasks: 10),
    Plan('basic', 'العادية',
        properties: 10, tasks: 20, monthly: 39, yearly: 390),
    Plan('silver', 'الفضية',
        properties: 20, tasks: 20, monthly: 89, yearly: 890),
    Plan('ai', 'Q Smart AI', monthly: 119, yearly: 1190),
  ];

  /// حسابات سجّلت قبل نظام الباقات: بلا حدود حتى تنتهي تجربتها
  static const trial = Plan('trial', 'التجربة');

  final List<Plan> plans;

  /// تعليمات الدفع التي يكتبها المدير (الآيبان مثلًا)
  final String payment;

  Plan byCode(String code) => code == trial.code
      ? trial
      : plans.firstWhere((p) => p.code == code, orElse: () => plans.first);
}

/// رمز الباقة السارية الآن من مستند users/{uid}.
/// الباقة المدفوعة المنتهية ترجع إلى المجانية، ولا يُقفل الحساب.
String effectivePlanCode(Map<String, dynamic>? user, DateTime now) {
  final code = (user?['subscriptionPlan'] ?? 'free').toString();
  final end = user?['subscriptionEnd'];
  if (code == 'free' || end is! Timestamp || !end.toDate().isAfter(now)) {
    return 'free';
  }
  return const ['basic', 'silver', 'ai'].contains(code) ? code : 'trial';
}
