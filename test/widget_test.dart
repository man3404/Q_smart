import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:q_smart/core/services/account_service.dart';
import 'package:q_smart/core/utils/phone_utils.dart';
import 'package:q_smart/features/subscription/data/plans.dart';

void main() {
  test('رقم الجوال السعودي بكل صيغه', () {
    for (final input in [
      '0501234567',
      '501234567',
      '+966 50 123 4567',
      '00966501234567',
      '٠٥٠١٢٣٤٥٦٧',
    ]) {
      expect(PhoneUtils.fromCountry('966', input), '0501234567', reason: input);
    }
    for (final input in ['', '0401234567', '05012345', 'abc']) {
      expect(PhoneUtils.fromCountry('966', input), isNull, reason: input);
    }
  });

  test('الأرقام الدولية', () {
    for (final input in ['0501234567', '501234567', '+971501234567']) {
      expect(PhoneUtils.fromCountry('971', input), '+971501234567');
    }
    expect(PhoneUtils.fromCountry('971', '+20 100 123 4567'), isNull);
    expect(PhoneUtils.accountKey('00971501234567'), '+971501234567');
    expect(PhoneUtils.isValidAccountPhone('+971501234567'), isTrue);
  });

  test('الباقة السارية', () {
    final now = DateTime(2026, 12, 26);
    Map<String, dynamic> user(String plan, DateTime? end) => {
          'subscriptionPlan': plan,
          if (end != null) 'subscriptionEnd': Timestamp.fromDate(end),
        };
    expect(effectivePlanCode(null, now), 'free');
    expect(effectivePlanCode(user('free', null), now), 'free');
    expect(effectivePlanCode(user('silver', DateTime(2027)), now), 'silver');
    expect(effectivePlanCode(user('silver', DateTime(2026)), now), 'free');
    expect(effectivePlanCode(user('quarterly', DateTime(2027)), now), 'trial');
  });

  test('إعدادات المدير تغيّر الأسعار والحدود', () {
    final c = PlanCatalog.fromConfig({'basic_monthly': 45, 'free_tasks': 5});
    expect(c.byCode('basic').monthly, 45);
    expect(c.byCode('basic').yearly, 390);
    expect(c.byCode('free').tasks, 5);
    expect(c.byCode('ai').properties, isNull);
  });

  test('الملف لا يكتمل بدون الدولة والباقة', () {
    expect(AccountService.isProfileComplete(null), isFalse);
    expect(AccountService.isProfileComplete({'name': 'م'}), isFalse);
    expect(
      AccountService.isProfileComplete(
          {'country': 'SA', 'subscriptionPlan': 'free'}),
      isTrue,
    );
  });
}
