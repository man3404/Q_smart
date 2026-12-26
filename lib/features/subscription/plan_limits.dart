import 'package:flutter/material.dart' hide Text;

import 'package:q_smart/core/l10n/l10n.dart';
import 'package:q_smart/core/theme/app_colors.dart';
import 'package:q_smart/features/subscription/data/subscription_repository.dart';
import 'package:q_smart/features/subscription/pages/plans_page.dart';

/// يُستدعى قبل إضافة عقار أو مهمة. عند بلوغ حد الباقة يعرض الترقية ويرجع false.
/// تعذّر الفحص لا يمنع المستخدم من العمل.
Future<bool> ensureCanAdd(BuildContext context, LimitKind kind) async {
  try {
    final plan = await SubscriptionRepository.reachedLimit(kind);
    if (plan == null) return true;
    if (!context.mounted) return false;

    final isProperty = kind == LimitKind.property;
    final limit = (isProperty ? plan.properties : plan.tasks)!;
    // تمييز العدد: 3-10 جمع، و11 فأكثر مفرد
    final many = limit > 10;
    final upgrade = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: appTextDirection,
        child: AlertDialog(
          icon: const Icon(Icons.workspace_premium_rounded,
              size: 44, color: AppColors.goldPrimary),
          title: const Text('وصلت إلى حد باقتك'),
          content: Text(
            isProperty
                ? trf(
                    many
                        ? 'الباقة {0} تسمح بـ {1} عقاراً. رقِّ باقتك لإضافة المزيد.'
                        : 'الباقة {0} تسمح بـ {1} عقارات. رقِّ باقتك لإضافة المزيد.',
                    [plan.name, limit])
                : trf(
                    many
                        ? 'الباقة {0} تسمح بـ {1} مهمة مفتوحة. أنجز مهمة أو رقِّ باقتك لإضافة المزيد.'
                        : 'الباقة {0} تسمح بـ {1} مهام مفتوحة. أنجز مهمة أو رقِّ باقتك لإضافة المزيد.',
                    [plan.name, limit]),
            textAlign: TextAlign.center,
            style: const TextStyle(height: 1.8),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('لاحقاً'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.navyDark),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('عرض الباقات'),
            ),
          ],
        ),
      ),
    );
    if (upgrade == true && context.mounted) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const PlansPage()));
    }
    return false;
  } catch (e) {
    debugPrint('Plan limit check failed: $e');
    return true;
  }
}
