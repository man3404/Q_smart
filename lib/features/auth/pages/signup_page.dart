import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart' hide Text;

import 'package:q_smart/core/services/biometric_login.dart';
import 'package:q_smart/core/services/portal_session.dart';
import 'package:q_smart/core/theme/app_colors.dart';
import 'package:q_smart/core/widgets/portal_ui.dart';
import 'package:q_smart/core/l10n/l10n.dart';
import 'package:q_smart/main.dart' show AuthChecker;

/// ═════════════════════════════════════════════════════════════
///  إنشاء حساب بالبريد — للأجهزة التي لا تدعم دخول Google (Windows)
///  بعده يعرض AuthChecker نموذج إكمال البيانات (الاسم، الجوال، الدولة)
/// ═════════════════════════════════════════════════════════════
class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _snack(String msg, {bool error = true}) =>
      showPortalSnack(context, msg, error: error);

  Future<void> _signUp() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    setState(() => _isLoading = true);
    try {
      BiometricLogin.markFreshLogin(email);
      await PortalSession.clear();
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await BiometricLogin.save(email, password);

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AuthChecker()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      _snack(switch (e.code) {
        'email-already-in-use' => 'البريد الإلكتروني مستخدم لحساب آخر',
        'invalid-email' => 'صيغة البريد الإلكتروني غير صحيحة',
        'weak-password' => 'كلمة المرور ضعيفة (6 أحرف على الأقل)',
        'network-request-failed' => 'تحقق من اتصالك بالإنترنت',
        _ => e.message ?? 'حدث خطأ، حاول مرة أخرى',
      });
    } catch (e) {
      debugPrint('❌ signUp error: $e');
      _snack('حدث خطأ، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _eye(bool obscure, VoidCallback onTap) => IconButton(
        tooltip: tr(obscure ? 'إظهار' : 'إخفاء'),
        icon: Icon(
          obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          color: AppColors.textHint,
          size: 20,
        ),
        onPressed: onTap,
      );

  @override
  Widget build(BuildContext context) {
    return PortalAuthScaffold(
      title: 'إنشاء حساب جديد',
      subtitle: 'أنشئ حسابك وابدأ بإدارة عقاراتك بسهولة',
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortalField(
                  label: 'البريد الإلكتروني',
                  controller: _emailController,
                  hint: 'name@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  action: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch((v ?? '').trim())
                      ? null
                      : 'أدخل بريداً إلكترونياً صحيحاً',
                ),
                const SizedBox(height: 20),
                PortalField(
                  label: 'كلمة المرور',
                  controller: _passwordController,
                  hint: '••••••••',
                  obscure: _obscurePassword,
                  action: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  suffix: _eye(_obscurePassword,
                      () => setState(() => _obscurePassword = !_obscurePassword)),
                  validator: (v) => (v ?? '').trim().length < 8
                      ? 'كلمة المرور 8 أحرف على الأقل'
                      : null,
                ),
                const SizedBox(height: 20),
                PortalField(
                  label: 'تأكيد كلمة المرور',
                  controller: _confirmPasswordController,
                  hint: '••••••••',
                  obscure: _obscureConfirmPassword,
                  action: TextInputAction.done,
                  onSubmitted: (_) => _isLoading ? null : _signUp(),
                  suffix: _eye(
                      _obscureConfirmPassword,
                      () => setState(() =>
                          _obscureConfirmPassword = !_obscureConfirmPassword)),
                  validator: (v) => (v ?? '').trim() !=
                          _passwordController.text.trim()
                      ? 'كلمات المرور غير متطابقة'
                      : null,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 30),
        PortalButton(
          label: 'إنشاء الحساب',
          loading: _isLoading,
          onPressed: _signUp,
        ),
        const SizedBox(height: 32),
        PortalPromptLink(
          prompt: 'لديك حساب بالفعل؟',
          link: 'تسجيل الدخول',
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
