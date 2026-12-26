import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:q_smart/core/data/app_db.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'package:q_smart/core/utils/phone_utils.dart';

/// ═════════════════════════════════════════════════════════════
///  فهرس أرقام الجوال للمالكين — phone_index/{05xxxxxxxx} = {email, uid}
///  يسمح بتسجيل دخول المالك برقم الجوال بدل البريد (Firebase يتطلب البريد)
///  القراءة بالمعرّف فقط (get) — لا يمكن سرد القائمة
/// ═════════════════════════════════════════════════════════════
class PhoneIndex {
  PhoneIndex._();

  static CollectionReference<Map<String, dynamic>> get _col =>
      AppDb.instance.collection('phone_index');

  static DocumentReference<Map<String, dynamic>> doc(String phone) =>
      _col.doc(PhoneUtils.accountKey(phone));

  /// صاحب الرقم (null = الرقم متاح)
  static Future<String?> ownerOf(String phone) async =>
      (await doc(phone).get()).data()?['uid'] as String?;

  /// البريد المرتبط بالرقم (null إن لم يوجد)
  static Future<String?> emailFor(String phone) async {
    final snap = await doc(phone).get();
    final email = (snap.data()?['email'] ?? '').toString().trim();
    return email.isEmpty ? null : email;
  }

  static Future<void> save({
    required String phone,
    required String email,
    required String uid,
  }) async {
    try {
      await doc(phone).set({
        'email': email.trim(),
        'uid': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('PhoneIndex.save: $e');
    }
  }

  /// للحسابات القديمة: إن كان في users/{uid} رقم جوال ولم يُفهرس بعد → نفهرسه
  static Future<void> syncCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? '';
    if (user == null || email.isEmpty) return;
    try {
      final doc = await AppDb.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final phone = PhoneUtils.accountKey((doc.data()?['phone'] ?? '').toString());
      if (!PhoneUtils.isValidAccountPhone(phone)) return;
      final indexed = await _col.doc(phone).get();
      if (indexed.data()?['uid'] == user.uid &&
          indexed.data()?['email'] == email) {
        return;
      }
      if (indexed.exists && indexed.data()?['uid'] != user.uid) return;
      await save(phone: phone, email: email, uid: user.uid);
    } catch (e) {
      debugPrint('PhoneIndex.sync: $e');
    }
  }
}
