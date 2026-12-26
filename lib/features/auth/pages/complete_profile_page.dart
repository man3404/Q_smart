import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart' hide Text;

import 'package:q_smart/core/data/countries.dart';
import 'package:q_smart/core/l10n/l10n.dart';
import 'package:q_smart/core/services/account_service.dart';
import 'package:q_smart/core/theme/app_colors.dart';
import 'package:q_smart/core/utils/phone_utils.dart';
import 'package:q_smart/core/widgets/portal_ui.dart';

/// ═════════════════════════════════════════════════════════════
///  إكمال البيانات — تظهر مرة واحدة بعد أول دخول بـ Google
///  يعرضها AuthChecker ولا تُغلق إلا بالحفظ أو تسجيل الخروج
/// ═════════════════════════════════════════════════════════════
class CompleteProfilePage extends StatefulWidget {
  const CompleteProfilePage({
    super.key,
    required this.user,
    required this.onCompleted,
  });

  final User user;
  final VoidCallback onCompleted;

  @override
  State<CompleteProfilePage> createState() => _CompleteProfilePageState();
}

class _CompleteProfilePageState extends State<CompleteProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.displayName);
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  /// من أنشأ حسابه بالبريد لديه كلمة مرور من قبل
  late final bool _askPassword = !AccountService.hasPassword(widget.user);

  Country _country = kCountries.first;
  bool _saving = false;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_saving || !_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await AccountService.completeProfile(
        user: widget.user,
        name: _name.text.trim(),
        phone: PhoneUtils.fromCountry(_country.dial, _phone.text)!,
        country: _country,
        password: _askPassword ? _password.text.trim() : null,
      );
      if (mounted) widget.onCompleted();
    } catch (e) {
      if (mounted) {
        showPortalSnack(context, AccountService.errorMessage(e), error: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PortalAuthScaffold(
      showBack: false,
      title: 'أكمل بياناتك',
      subtitle: 'خطوة واحدة ويصبح حسابك جاهزاً',
      children: [
        Text(
          widget.user.email ?? '',
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
        ),
        const SizedBox(height: 20),
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortalField(
                  label: 'الاسم الكامل',
                  controller: _name,
                  hint: 'اسم المالك أو المكتب',
                  action: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  validator: (v) {
                    final n = (v ?? '').trim();
                    return n.length < 2 || n.length > 80
                        ? 'اكتب اسمك الكامل'
                        : null;
                  },
                ),
                const SizedBox(height: 20),
                _countryField(),
                const SizedBox(height: 20),
                PortalField(
                  label: 'رقم الجوال',
                  controller: _phone,
                  hint: _country.isSaudi ? '05xxxxxxxx' : '+${_country.dial}',
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  action: _askPassword
                      ? TextInputAction.next
                      : TextInputAction.done,
                  onSubmitted: _askPassword ? null : (_) => _save(),
                  autofillHints: const [AutofillHints.telephoneNumber],
                  validator: (v) =>
                      PhoneUtils.fromCountry(_country.dial, v ?? '') != null
                          ? null
                          : _country.isSaudi
                              ? 'أدخل رقم جوال صحيح (05xxxxxxxx)'
                              : 'أدخل رقم جوال صحيح',
                ),
                if (_askPassword) ...[
                  const SizedBox(height: 20),
                  PortalField(
                    label: 'كلمة المرور',
                    controller: _password,
                    hint: '••••••••',
                    obscure: _obscure,
                    action: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    suffix: IconButton(
                      tooltip: tr(_obscure ? 'إظهار' : 'إخفاء'),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.textHint,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                    validator: (v) => (v ?? '').trim().length < 8
                        ? 'كلمة المرور 8 أحرف على الأقل'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  PortalField(
                    label: 'تأكيد كلمة المرور',
                    controller: _confirm,
                    hint: '••••••••',
                    obscure: _obscure,
                    action: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    autofillHints: const [AutofillHints.newPassword],
                    validator: (v) => (v ?? '').trim() != _password.text.trim()
                        ? 'كلمات المرور غير متطابقة'
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 30),
        PortalButton(
          label: 'حفظ ومتابعة',
          loading: _saving,
          onPressed: _save,
        ),
        const SizedBox(height: 12),
        Center(
          child: PortalTextLink(
            'تسجيل الخروج',
            onTap: _saving ? null : () => FirebaseAuth.instance.signOut(),
          ),
        ),
      ],
    );
  }

  Widget _countryField() {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: c, width: w),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'الدولة',
          style: TextStyle(
            color: AppColors.navyDark,
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<Country>(
          value: _country,
          isExpanded: true,
          menuMaxHeight: 420,
          borderRadius: BorderRadius.circular(16),
          decoration: InputDecoration(
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            border: border(AppColors.fieldBorder),
            enabledBorder: border(AppColors.fieldBorder),
            focusedBorder: border(AppColors.navyDark, 1.6),
          ),
          items: [
            for (final c in kCountries)
              DropdownMenuItem(
                value: c,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(c.name, overflow: TextOverflow.ellipsis),
                    ),
                    Text(
                      '+${c.dial}',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: _saving
              ? null
              : (c) => setState(() => _country = c ?? _country),
        ),
      ],
    );
  }
}
