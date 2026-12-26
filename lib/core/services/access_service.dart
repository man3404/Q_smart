import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:q_smart/core/data/app_db.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:q_smart/core/services/account_service.dart';
import 'package:q_smart/core/services/device_service.dart';

/// نتيجة فحص صلاحية الدخول
enum AccessStatus {
  profileIncomplete, // دخل بـ Google ولم يكمل بياناته بعد
  deviceNotApproved, // الجهاز غير معتمد
  blocked, // الحساب محظور
  noSubscription, // لا يوجد اشتراك / الحساب غير موجود
  inactive, // الاشتراك موقوف
  expired, // الاشتراك منتهي
  active, // كل شيء سليم
}

class AccessResult {
  final AccessStatus status;
  final DateTime? subscriptionEnd;

  const AccessResult(this.status, {this.subscriptionEnd});
}

class AccessService {
  static const _timeout = Duration(seconds: 6);

  /// يفحص الجهاز ثم الحساب.
  /// انتهاء الباقة المدفوعة لا يقفل الحساب، بل يرجع إلى حدود المجانية
  /// (انظر effectivePlanCode في features/subscription).
  static Future<AccessResult> check(User user) async {
    final ref = AppDb.instance.collection('users').doc(user.uid);

    // 0) حساب جديد لم يكمل بياناته → نموذج إكمال البيانات قبل أي فحص
    final profile = await ref.get();
    if (!AccountService.isProfileComplete(profile.data())) {
      return const AccessResult(AccessStatus.profileIncomplete);
    }

    // تسجيل وقت السيرفر يبدأ الآن بالتوازي مع فحص الجهاز بدل انتظاره بعده
    // (اتصالان متتاليان أقل عند كل فتح للتطبيق).
    // update وليس set حتى لا يُنشأ مستند لمستخدم غير موجود.
    // لا يرمي خطأ أبداً: يعيد false عند الفشل أو انقطاع الإنترنت.
    final Future<bool> touched = ref
        .update({'lastSeenAt': FieldValue.serverTimestamp()})
        .timeout(_timeout)
        .then((_) => true, onError: (Object e) {
      debugPrint('⚠️ lastSeenAt update failed: $e');
      return false;
    });

    // 1) فحص الجهاز
    final approved = await DeviceService.checkDeviceApproval();
    if (approved != true) {
      return const AccessResult(AccessStatus.deviceNotApproved);
    }

    // 2) قراءة بيانات المستخدم من السيرفر
    DocumentSnapshot<Map<String, dynamic>>? serverDoc;

    if (await touched) {
      try {
        serverDoc = await ref
            .get(const GetOptions(source: Source.server))
            .timeout(_timeout);
      } catch (e) {
        debugPrint('⚠️ Server check failed, falling back to cache: $e');
        serverDoc = null;
      }
    }

    // بدون إنترنت أو المستند غير موجود -> القراءة العادية (تستخدم الكاش)
    final DocumentSnapshot<Map<String, dynamic>> doc =
        serverDoc ?? await ref.get();

    if (!doc.exists) {
      return const AccessResult(AccessStatus.noSubscription);
    }

    final data = doc.data()!;

    if (data['isBlocked'] == true) {
      return const AccessResult(AccessStatus.blocked);
    }

    final end = data['subscriptionEnd'];
    final endDate = end is Timestamp ? end.toDate() : null;

    if (data['subscriptionStatus'] != 'active') {
      return AccessResult(AccessStatus.inactive, subscriptionEnd: endDate);
    }

    return AccessResult(AccessStatus.active, subscriptionEnd: endDate);
  }
}
