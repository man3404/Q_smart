import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:flutter/material.dart' hide Text;

import 'package:q_smart/core/widgets/effects.dart';
import 'package:q_smart/core/l10n/l10n.dart';
import 'package:q_smart/core/theme/app_colors.dart';
import 'package:q_smart/core/widgets/app_widgets.dart';
import 'package:q_smart/core/widgets/portal_ui.dart';
import 'package:q_smart/features/subscription/data/plans.dart';
import 'package:q_smart/features/subscription/data/subscription_repository.dart';

String _date(DateTime d) =>
    '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

String _error(Object e) {
  debugPrint('Subscription error: $e');
  return e is FirebaseException && e.code == 'permission-denied'
      ? 'تعذر الحفظ، تأكد من نشر قواعد Firestore'
      : 'تعذر الاتصال، تحقق من الإنترنت ثم حاول';
}

/// ═════════════════════════════════════════════════════════════
///  الاشتراك والباقات: الباقة الحالية، الاستخدام، وطلب الترقية
///  الطلب يصل إلى لوحة الإدارة، وتُفعَّل الباقة هنا فور الموافقة
/// ═════════════════════════════════════════════════════════════
class PlansPage extends StatefulWidget {
  const PlansPage({super.key});

  @override
  State<PlansPage> createState() => _PlansPageState();
}

class _PlansPageState extends State<PlansPage> {
  late final Stream<PlanCatalog> _catalog =
      SubscriptionRepository.watchCatalog();
  late final Stream<CurrentPlan> _current =
      SubscriptionRepository.watchCurrent();
  late final Stream<SubscriptionRequest?> _request =
      SubscriptionRepository.watchRequest();
  late final Future<(int, int)> _usage = _loadUsage();

  String _period = 'monthly';

  Future<(int, int)> _loadUsage() async => (
        await SubscriptionRepository.countUsed(LimitKind.property),
        await SubscriptionRepository.countUsed(LimitKind.task),
      );

  Future<void> _subscribe(
      Plan plan, PlanCatalog catalog, CurrentPlan current) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => _RequestSheet(
        plan: plan,
        period: _period,
        payment: catalog.payment,
        replacesCurrent: current.end != null && current.code != plan.code,
      ),
    );
    if (sent == true && mounted) {
      showPortalSnack(context, 'وصل طلبك، وستتفعل الباقة بعد الموافقة');
    }
  }

  Future<void> _cancel() async {
    final ok = await showConfirmDialog(context,
        title: 'إلغاء الطلب', message: 'هل تريد إلغاء طلب الاشتراك؟');
    if (!ok) return;
    try {
      await SubscriptionRepository.cancelRequest();
    } catch (e) {
      if (mounted) showPortalSnack(context, _error(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.whiteBg,
      appBar: AppBar(
        backgroundColor: AppColors.navyDark,
        foregroundColor: Colors.white,
        centerTitle: true,
        title: const Text('الاشتراك والباقات',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: StreamBuilder<PlanCatalog>(
          stream: _catalog,
          builder: (context, catalogSnap) => StreamBuilder<CurrentPlan>(
            stream: _current,
            builder: (context, currentSnap) =>
                StreamBuilder<SubscriptionRequest?>(
              stream: _request,
              builder: (context, requestSnap) {
                final current = currentSnap.data;
                if (currentSnap.hasError) {
                  return Center(child: Text(_error(currentSnap.error!)));
                }
                if (current == null) {
                  return const FxSkeleton(maxWidth: 1080);
                }
                return _content(
                  // إعدادات الأسعار لم تصل → القيم الافتراضية
                  catalogSnap.data ?? PlanCatalog.fromConfig(null),
                  current,
                  requestSnap.data,
                  // لا نسمح بطلب جديد قبل معرفة حالة الطلب السابق
                  requestReady:
                      requestSnap.connectionState != ConnectionState.waiting,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(
    PlanCatalog catalog,
    CurrentPlan current,
    SubscriptionRequest? request, {
    required bool requestReady,
  }) {
    final pending = request?.isPending ?? false;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _currentCard(catalog.byCode(current.code), current.end),
              if (request != null && pending) ...[
                const SizedBox(height: 14),
                _pendingCard(catalog, request),
              ],
              if (request != null && request.isRejected) ...[
                const SizedBox(height: 14),
                _notice(
                  Icons.info_outline_rounded,
                  AppColors.danger,
                  'لم يُقبل طلبك السابق',
                  request.reason.isEmpty
                      ? 'تواصل مع الدعم الفني أو أرسل طلباً جديداً.'
                      : request.reason,
                ),
              ],
              const SizedBox(height: 24),
              Center(
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'monthly', label: Text('شهري')),
                    ButtonSegment(value: 'yearly', label: Text('سنوي')),
                  ],
                  selected: {_period},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _period = s.first),
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, box) {
                  const gap = 14.0;
                  final columns = box.maxWidth >= 920
                      ? 4
                      : box.maxWidth >= 560
                          ? 2
                          : 1;
                  final width = (box.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final (i, p) in catalog.plans.indexed)
                        SizedBox(
                          width: width.floorToDouble(),
                          child: FxAppear(
                              index: i,
                              child: _planCard(
                                p,
                                isCurrent: p.code == current.code,
                                onSubscribe:
                                    p.isFree || pending || !requestReady
                                        ? null
                                        : () => _subscribe(p, catalog, current),
                              )),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              const Text(
                'عند انتهاء الباقة المدفوعة ينتقل حسابك إلى المجانية، وتبقى كل بياناتك محفوظة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSubDark, height: 1.7),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _currentCard(Plan plan, DateTime? end) {
    return FxFrame(radius: 20, child: Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.navyDark,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('باقتك الحالية', style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 2),
          Text(
            plan.name,
            style: const TextStyle(
                color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
          ),
          if (end != null)
            Text(
              trf('سارية حتى {0}', [_date(end)]),
              style: const TextStyle(color: AppColors.goldAccent),
            ),
          const SizedBox(height: 16),
          FutureBuilder<(int, int)>(
            future: _usage,
            builder: (context, s) => Column(
              children: [
                _usageBar('العقارات', s.data?.$1, plan.properties),
                const SizedBox(height: 12),
                _usageBar('المهام المفتوحة', s.data?.$2, plan.tasks),
              ],
            ),
          ),
        ],
      ),
    ));
  }

  Widget _usageBar(String label, int? used, int? limit) {
    final full = used != null && limit != null && used >= limit;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: const TextStyle(color: Colors.white)),
            ),
            Text(
              limit == null
                  ? trf('{0} • بلا حدود', [used ?? '…'])
                  : trf('{0} من {1}', [used ?? '…', limit]),
              style: TextStyle(
                color: full ? AppColors.goldAccent : Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        if (limit != null) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: FxBar(
              value: used == null || limit == 0
                  ? 0
                  : (used / limit).clamp(0.0, 1.0),
              height: 6,
              background: Colors.white24,
              color: AppColors.goldAccent,
            ),
          ),
        ],
      ],
    );
  }

  Widget _notice(IconData icon, Color color, String title, String body,
      {Widget? action}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(body, style: const TextStyle(height: 1.7)),
              ],
            ),
          ),
          if (action != null) action,
        ],
      ),
    );
  }

  Widget _pendingCard(PlanCatalog catalog, SubscriptionRequest r) => _notice(
        Icons.hourglass_top_rounded,
        AppColors.goldDark,
        'طلبك قيد المراجعة',
        trf('الباقة {0}، {1}، {2} ريال', [
          catalog.byCode(r.plan).name,
          r.period == 'yearly' ? 'سنوي' : 'شهري',
          r.price,
        ]),
        action: TextButton(
          onPressed: _cancel,
          child: const Text('إلغاء الطلب',
              style: TextStyle(color: AppColors.danger)),
        ),
      );

  Widget _planCard(Plan p,
      {required bool isCurrent, required VoidCallback? onSubscribe}) {
    final saving = _period == 'yearly' ? p.yearlySaving : 0;
    return FxFrame(radius: 18, child: Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isCurrent ? AppColors.goldPrimary : AppColors.tileBorder,
          width: isCurrent ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            p.name,
            style: const TextStyle(
                color: AppColors.navyDark,
                fontSize: 19,
                fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            p.isFree
                ? 'مجاناً'
                : _period == 'yearly'
                    ? trf('{0} ريال في السنة', [p.yearly])
                    : trf('{0} ريال في الشهر', [p.monthly]),
            style: const TextStyle(
                color: AppColors.goldDark,
                fontSize: 17,
                fontWeight: FontWeight.w700),
          ),
          if (saving > 0)
            Text(
              trf('توفّر {0} ريال عن الدفع الشهري', [saving]),
              style: const TextStyle(color: Color(0xFF15803D), fontSize: 13),
            ),
          const SizedBox(height: 14),
          _feature(p.properties == null
              ? 'عقارات بلا حدود'
              : trf(p.properties! > 10 ? 'حتى {0} عقاراً' : 'حتى {0} عقارات',
                  [p.properties])),
          _feature(p.tasks == null
              ? 'مهام بلا حدود'
              : trf(
                  p.tasks! > 10 ? 'حتى {0} مهمة مفتوحة' : 'حتى {0} مهام مفتوحة',
                  [p.tasks])),
          const SizedBox(height: 14),
          if (p.isFree)
            Text(
              isCurrent ? 'باقتك الحالية' : 'متاحة دائماً',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSubDark),
            )
          else
            PortalButton(
              label: isCurrent ? 'تجديد' : 'اشترك',
              onPressed: onSubscribe,
            ),
        ],
      ),
    ));
  }

  Widget _feature(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          children: [
            const Icon(Icons.check_rounded, size: 20, color: Color(0xFF15803D)),
            const SizedBox(width: 8),
            Expanded(child: Text(text)),
          ],
        ),
      );
}

/// تأكيد الطلب: المبلغ وتعليمات الدفع وملاحظة التحويل
class _RequestSheet extends StatefulWidget {
  const _RequestSheet({
    required this.plan,
    required this.period,
    required this.payment,
    required this.replacesCurrent,
  });

  final Plan plan;
  final String period;
  final String payment;
  final bool replacesCurrent;

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  final _note = TextEditingController();
  bool _sending = false;
  String? _failure;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sending = true;
      _failure = null;
    });
    try {
      final note = _note.text.trim();
      await SubscriptionRepository.sendRequest(
        plan: widget.plan,
        period: widget.period,
        note: note.length > 300 ? note.substring(0, 300) : note,
      ).timeout(const Duration(seconds: 20));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _failure = _error(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final yearly = widget.period == 'yearly';
    return Directionality(
      textDirection: appTextDirection,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 24, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  trf('الاشتراك في {0}', [widget.plan.name]),
                  style: const TextStyle(
                      fontSize: 21, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  yearly
                      ? trf('{0} ريال في السنة', [widget.plan.yearly])
                      : trf('{0} ريال في الشهر', [widget.plan.monthly]),
                  style: const TextStyle(
                      color: AppColors.goldDark,
                      fontSize: 18,
                      fontWeight: FontWeight.w700),
                ),
                if (widget.replacesCurrent) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'ستحل محل باقتك الحالية من يوم الموافقة، ولا تُنقل الأيام المتبقية.',
                    style: TextStyle(color: AppColors.danger, height: 1.7),
                  ),
                ],
                const SizedBox(height: 18),
                const Text('طريقة الدفع',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.softBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: widget.payment.isEmpty
                      ? const Text(
                          'أرسل الطلب وسيتواصل معك فريق Q Smart لإتمام الدفع.',
                          style: TextStyle(height: 1.7),
                        )
                      // نص من المدير، يظهر كما كتبه مع إمكانية النسخ
                      : SelectableText(widget.payment,
                          style: const TextStyle(height: 1.7)),
                ),
                const SizedBox(height: 18),
                PortalField(
                  label: 'ملاحظة أو رقم التحويل (اختياري)',
                  controller: _note,
                  hint: '',
                ),
                if (_failure != null) ...[
                  const SizedBox(height: 12),
                  Text(_failure!,
                      style: const TextStyle(color: AppColors.danger)),
                ],
                const SizedBox(height: 22),
                PortalButton(
                  label: 'إرسال الطلب',
                  loading: _sending,
                  onPressed: _send,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
