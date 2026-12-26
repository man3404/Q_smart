import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'package:q_smart/core/data/app_db.dart';
import 'package:q_smart/core/data/countries.dart';
import 'package:q_smart/core/services/biometric_login.dart';
import 'package:q_smart/core/services/phone_index.dart';
import 'package:q_smart/firebase_options.dart';

/// رقم الجوال مسجّل لحساب آخر
class PhoneTakenException implements Exception {}

/// ═════════════════════════════════════════════════════════════
///  حساب المالك: الدخول بـ Google ثم إكمال البيانات
///  (الاسم، الجوال، الدولة، كلمة المرور) مرة واحدة
/// ═════════════════════════════════════════════════════════════
class AccountService {
  AccountService._();

  static Future<void>? _googleInit;

  /// دخول Google متاح على الويب وAndroid وiOS
  static bool get supportsGoogle =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> signInWithGoogle() async {
    final auth = FirebaseAuth.instance;
    if (kIsWeb) {
      await auth.signInWithPopup(
        GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'}),
      );
      return;
    }

    await _initGoogle();
    final account = await GoogleSignIn.instance.authenticate();
    // دخل للتو → لا نطلب البصمة مرة ثانية في AuthChecker
    BiometricLogin.markFreshLogin(account.email);
    await auth.signInWithCredential(
      GoogleAuthProvider.credential(idToken: account.authentication.idToken),
    );
  }

  static Future<void> _initGoogle() async {
    try {
      await (_googleInit ??= GoogleSignIn.instance.initialize(
        clientId: defaultTargetPlatform == TargetPlatform.iOS
            ? DefaultFirebaseOptions.ios.iosClientId
            : null,
      ));
    } catch (_) {
      _googleInit = null;
      rethrow;
    }
  }

  /// الملف مكتمل إذا اختار الدولة وبدأت باقته
  static bool isProfileComplete(Map<String, dynamic>? data) =>
      data != null &&
      (data['country'] ?? '').toString().isNotEmpty &&
      (data['subscriptionPlan'] ?? '').toString().isNotEmpty;

  static bool hasPassword(User user) => user.providerData
      .any((p) => p.providerId == EmailAuthProvider.PROVIDER_ID);

  /// يحفظ بيانات الحساب ويبدأ بالباقة المجانية.
  /// [phone] بصيغة PhoneUtils.fromCountry، و[password] = null لمن لديه كلمة مرور.
  static Future<void> completeProfile({
    required User user,
    required String name,
    required String phone,
    required Country country,
    String? password,
  }) async {
    final email = user.email!;
    final owner = await PhoneIndex.ownerOf(phone);
    if (owner != null && owner != user.uid) throw PhoneTakenException();

    if (password != null) {
      try {
        await user.linkWithCredential(
          EmailAuthProvider.credential(email: email, password: password),
        );
      } on FirebaseAuthException catch (e) {
        // محاولة سابقة أضافت كلمة المرور ولم يكتمل الحفظ
        if (e.code != 'provider-already-linked') rethrow;
        await user.updatePassword(password);
      }
    }

    // الملف وفهرس الجوال في عملية واحدة: إما يُحفظان معاً أو لا يُحفظ شيء
    final db = AppDb.instance;
    final batch = db.batch()
      ..set(db.collection('users').doc(user.uid), {
        'name': name,
        'email': email,
        'phone': phone,
        'country': country.code,
        'role': 'user',
        'isBlocked': false,
        'createdAt': FieldValue.serverTimestamp(),
        'lastLogin': FieldValue.serverTimestamp(),
        'subscriptionPlan': 'free',
        'subscriptionStatus': 'active',
      })
      ..set(PhoneIndex.doc(phone), {
        'email': email,
        'uid': user.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    await batch.commit();

    try {
      await user.updateDisplayName(name);
    } catch (e) {
      debugPrint('updateDisplayName: $e');
    }
    if (password != null) await BiometricLogin.save(email, password);
  }

  static String errorMessage(Object e) {
    debugPrint('❌ account error: $e');
    if (e is PhoneTakenException) return 'رقم الجوال مسجّل لحساب آخر';
    if (e is GoogleSignInException) {
      return e.code == GoogleSignInExceptionCode.canceled
          ? 'لم يكتمل الدخول بحساب Google'
          : 'تعذر الدخول بحساب Google';
    }
    if (e is FirebaseException) {
      return switch (e.code) {
        'popup-closed-by-user' ||
        'cancelled-popup-request' =>
          'لم يكتمل الدخول بحساب Google',
        'popup-blocked' => 'المتصفح منع نافذة Google، اسمح بها ثم حاول',
        'operation-not-allowed' =>
          'طريقة الدخول غير مفعّلة في Firebase (Google أو Email/Password)',
        'unauthorized-domain' => 'الدخول بحساب Google غير مفعّل لهذا الموقع',
        'requires-recent-login' => 'سجّل الخروج ثم ادخل مرة أخرى لإكمال البيانات',
        'email-already-in-use' => 'البريد الإلكتروني مستخدم لحساب آخر',
        'weak-password' => 'كلمة المرور ضعيفة، اختر كلمة أقوى',
        'user-disabled' => 'هذا الحساب معطّل',
        'too-many-requests' => 'محاولات كثيرة، حاول بعد قليل',
        'network-request-failed' || 'unavailable' => 'تحقق من اتصالك بالإنترنت',
        'permission-denied' => 'تعذر الحفظ، تأكد من نشر قواعد Firestore',
        _ => 'حدث خطأ، حاول مرة أخرى',
      };
    }
    return 'حدث خطأ، حاول مرة أخرى';
  }
}
