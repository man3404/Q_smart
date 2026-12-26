import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// نقطة الوصول الوحيدة لقاعدة Firestore في التطبيق كله.
///
/// للانتقال إلى قاعدة أخرى غيّر [databaseId] فقط.
/// '(default)' = القاعدة الحالية .
class AppDb {
  AppDb._();

  static const String databaseId = '(default)';

  static FirebaseFirestore get instance => databaseId == '(default)'
      ? FirebaseFirestore.instance
      : FirebaseFirestore.instanceFor(
          app: Firebase.app(), databaseId: databaseId);
}
