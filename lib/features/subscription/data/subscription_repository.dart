import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:q_smart/core/data/app_db.dart';
import 'package:q_smart/features/subscription/data/plans.dart';

enum LimitKind { property, task }

/// طلب اشتراك: subscription_requests/{uid} — طلب واحد لكل مستخدم
class SubscriptionRequest {
  SubscriptionRequest(Map<String, dynamic> d)
      : plan = (d['plan'] ?? '').toString(),
        period = (d['period'] ?? '').toString(),
        price = d['price'] is num ? (d['price'] as num).toInt() : 0,
        status = (d['status'] ?? '').toString(),
        reason = (d['reason'] ?? '').toString();

  final String plan;
  final String period;
  final int price;
  final String status;
  final String reason;

  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';
}

/// باقة المستخدم الحالية
class CurrentPlan {
  const CurrentPlan(this.code, this.end);

  final String code;

  /// نهاية الاشتراك المدفوع أو التجربة (null = مجانية)
  final DateTime? end;
}

class SubscriptionRepository {
  SubscriptionRepository._();

  static FirebaseFirestore get _db => AppDb.instance;
  static String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '_';

  static DocumentReference<Map<String, dynamic>> get _user =>
      _db.collection('users').doc(_uid);
  static DocumentReference<Map<String, dynamic>> get _config =>
      _db.collection('app_config').doc('plans');
  static DocumentReference<Map<String, dynamic>> get _request =>
      _db.collection('subscription_requests').doc(_uid);

  static CurrentPlan _current(Map<String, dynamic>? data) {
    // آخر وقت من الخادم يمنع تمديد الباقة بإرجاع ساعة الجهاز
    var now = DateTime.now();
    final seen = data?['lastSeenAt'];
    if (seen is Timestamp && seen.toDate().isAfter(now)) now = seen.toDate();

    final code = effectivePlanCode(data, now);
    final end = data?['subscriptionEnd'];
    return CurrentPlan(
      code,
      code != 'free' && end is Timestamp ? end.toDate() : null,
    );
  }

  static Stream<CurrentPlan> watchCurrent() =>
      _user.snapshots().map((d) => _current(d.data()));

  static Stream<PlanCatalog> watchCatalog() =>
      _config.snapshots().map((d) => PlanCatalog.fromConfig(d.data()));

  static Stream<SubscriptionRequest?> watchRequest() =>
      _request.snapshots().map((d) {
        final data = d.data();
        return data == null ? null : SubscriptionRequest(data);
      });

  static Future<void> sendRequest({
    required Plan plan,
    required String period,
    required String note,
  }) async {
    final profile = (await _user.get()).data() ?? const {};
    await _request.set({
      'uid': _uid,
      'email': FirebaseAuth.instance.currentUser?.email,
      'name': (profile['name'] ?? '').toString(),
      'phone': (profile['phone'] ?? '').toString(),
      'plan': plan.code,
      'period': period,
      'price': plan.priceOf(period),
      'note': note,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> cancelRequest() => _request.delete();

  // ───────────── الاستخدام والحدود ─────────────

  /// العقارات كلها، والمهام المفتوحة فقط (المنجزة لا تُحسب)
  static Future<int> countUsed(LimitKind kind) async {
    final query = switch (kind) {
      LimitKind.property =>
        _db.collection('properties').where('userId', isEqualTo: _uid),
      LimitKind.task => _db
          .collection('tasks')
          .where('userId', isEqualTo: _uid)
          .where('isDone', isEqualTo: false),
    };
    try {
      final r = await query.count().get().timeout(const Duration(seconds: 6));
      return r.count ?? 0;
    } catch (e) {
      // بدون إنترنت → نعدّ من المحفوظ على الجهاز
      debugPrint('count failed, using cache: $e');
      return (await query.get(const GetOptions(source: Source.cache))).size;
    }
  }

  /// يرجع الباقة إذا وصل المستخدم إلى حدّها، و null إذا كان يستطيع الإضافة
  static Future<Plan?> reachedLimit(LimitKind kind) async {
    final used = countUsed(kind);
    final user = _user.get();
    final config = _config.get().then<Map<String, dynamic>?>(
          (d) => d.data(),
          onError: (Object _) => null, // تُستخدم القيم الافتراضية
        );
    final results = await Future.wait<Object?>([used, user, config]);

    final data = (results[1] as DocumentSnapshot<Map<String, dynamic>>).data();
    final plan = PlanCatalog.fromConfig(results[2] as Map<String, dynamic>?)
        .byCode(_current(data).code);
    final limit = kind == LimitKind.property ? plan.properties : plan.tasks;
    return limit != null && (results[0] as int) >= limit ? plan : null;
  }
}
