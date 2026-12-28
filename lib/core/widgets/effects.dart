import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as m show Text;
import 'package:flutter/services.dart';

import 'package:q_smart/core/l10n/l10n.dart';

/// ═════════════════════════════════════════════════════════════
///  المؤثرات البصرية — كل حركات التطبيق من هنا
///
///  للتحكم بها كلها:
///   - [Fx.enabled] = false  → إيقاف الحركات في كل التطبيق
///   - [Fx.speed]  = 1.5     → أبطأ مرة ونصف، و 0.5 → أسرع مرتين
///
///  تتوقف تلقائياً لمن فعّل "إزالة الحركات" في إعدادات جهازه.
/// ═════════════════════════════════════════════════════════════
class Fx {
  Fx._();

  static const bool enabled = true;
  static const double speed = 1;

  static Duration ms(int value) =>
      Duration(milliseconds: (value * speed).round());

  static bool on(BuildContext context) =>
      enabled && !MediaQuery.disableAnimationsOf(context);

  /// اهتزاز خفيف للأزرار المهمة
  static void tap() => HapticFeedback.lightImpact();

  /// علامة ✓ متحركة فوق الشاشة، لا تمنع اللمس وتختفي وحدها.
  /// تُستدعى قبل إغلاق الصفحة (Navigator.pop).
  static void success(BuildContext context) {
    HapticFeedback.mediumImpact();
    if (!on(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _SuccessMark(
        onDone: () => entry
          ..remove()
          ..dispose(),
      ),
    );
    overlay.insert(entry);
  }
}

// ─────────────────────────────────────────────
//  الانتقال بين الصفحات
// ─────────────────────────────────────────────

/// تلاشٍ مع انزلاق بسيط من جهة نهاية القراءة (يناسب العربي والإنجليزي)
class FxPageTransitions extends PageTransitionsBuilder {
  const FxPageTransitions();

  /// آيفون وماك يحتفظان بحركة النظام حتى يبقى الرجوع بالسحب من الحافة
  static const theme = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: FxPageTransitions(),
      TargetPlatform.windows: FxPageTransitions(),
      TargetPlatform.linux: FxPageTransitions(),
      TargetPlatform.fuchsia: FxPageTransitions(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
    },
  );

  static final _fade = CurveTween(curve: const Interval(0, 0.7));
  static final _slide = Tween(begin: const Offset(0.06, 0), end: Offset.zero)
      .chain(CurveTween(curve: Curves.easeOutCubic));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!Fx.on(context)) return child;
    return FadeTransition(
      opacity: animation.drive(_fade),
      child: SlideTransition(
        position: animation.drive(_slide),
        textDirection: appTextDirection,
        child: child,
      ),
    );
  }
}

/// تلاشٍ سريع عند الانتقال بين تبويبات الشريط السفلي أو الجانبي
class FxTabFade extends StatefulWidget {
  const FxTabFade({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<FxTabFade> createState() => _FxTabFadeState();
}

class _FxTabFadeState extends State<FxTabFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Fx.ms(200), value: 1);

  @override
  void didUpdateWidget(FxTabFade old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && Fx.on(context)) _c.forward(from: 0.25);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _c, child: widget.child);
}

// ─────────────────────────────────────────────
//  الظهور المتتابع
// ─────────────────────────────────────────────

/// يُلف حول القائمة: العناصر تظهر بالتتابع عند فتحها فقط،
/// وما يُبنى بعد ذلك (بالتمرير أو التصفية) يظهر مباشرة بلا حركة.
class FxList extends StatefulWidget {
  const FxList({super.key, required this.child});

  final Widget child;

  @override
  State<FxList> createState() => _FxListState();
}

class _FxListState extends State<FxList> {
  final _opened = Stopwatch()..start();

  @override
  Widget build(BuildContext context) =>
      _FxListScope(opened: _opened, child: widget.child);
}

class _FxListScope extends InheritedWidget {
  const _FxListScope({required this.opened, required super.child});

  final Stopwatch opened;

  @override
  bool updateShouldNotify(_FxListScope old) => false;
}

/// ظهور هادئ لمرة واحدة: تلاشٍ مع صعود بسيط، أو تكبير عند [zoom].
/// [index] ترتيب العنصر في القائمة (يتأخر قليلاً عن الذي قبله).
class FxAppear extends StatefulWidget {
  const FxAppear({
    super.key,
    required this.child,
    this.index = 0,
    this.zoom = false,
  });

  final Widget child;
  final int index;
  final bool zoom;

  @override
  State<FxAppear> createState() => _FxAppearState();
}

class _FxAppearState extends State<FxAppear>
    with SingleTickerProviderStateMixin {
  static const _step = 45;
  static const _length = 280;

  /// بعد هذا العدد تظهر العناصر معاً حتى لا ينتظر المستخدم
  static const _maxSteps = 8;

  late final AnimationController _c = AnimationController(vsync: this);
  late final Animation<double> _curve;
  late final Animation<double> _opacity;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, _maxSteps) * _step;
    final total = delay + _length;
    _c.duration = Fx.ms(total);
    final start = delay / total;
    _opacity = CurvedAnimation(
        parent: _c, curve: Interval(start, 1, curve: Curves.easeOut));
    _curve = CurvedAnimation(
        parent: _c,
        curve: Interval(start, 1,
            curve: widget.zoom ? Curves.easeOutBack : Curves.easeOutCubic));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final opened =
        context.getInheritedWidgetOfExactType<_FxListScope>()?.opened;
    final afterOpen = opened != null && opened.elapsedMilliseconds > 500;
    if (afterOpen || !Fx.on(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: AnimatedBuilder(
        animation: _curve,
        child: widget.child,
        builder: (_, child) => widget.zoom
            ? Transform.scale(scale: 0.8 + 0.2 * _curve.value, child: child)
            : Transform.translate(
                offset: Offset(0, 18 * (1 - _curve.value)), child: child),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  الضغط على البطاقات والأزرار
// ─────────────────────────────────────────────

/// ينكمش قليلاً أثناء الضغط. مرّر الدالة إلى onHighlightChanged في InkWell
/// (تُلغى وحدها عند التمرير، فلا تبقى البطاقة منكمشة).
class FxPress extends StatefulWidget {
  const FxPress({super.key, required this.builder});

  final Widget Function(BuildContext context, ValueChanged<bool> onPressed)
      builder;

  @override
  State<FxPress> createState() => _FxPressState();
}

class _FxPressState extends State<FxPress> {
  bool _pressed = false;

  void _set(bool value) {
    if (mounted && value != _pressed) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed && Fx.on(context) ? 0.975 : 1,
      duration: Fx.ms(120),
      curve: Curves.easeOut,
      child: widget.builder(context, _set),
    );
  }
}

/// نفس التأثير للأزرار الجاهزة مثل FilledButton
class FxTouch extends StatelessWidget {
  const FxTouch({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return FxPress(
      builder: (_, onPressed) => Listener(
        onPointerDown: (_) => onPressed(enabled),
        onPointerUp: (_) => onPressed(false),
        onPointerCancel: (_) => onPressed(false),
        child: child,
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  الأرقام والأشرطة
// ─────────────────────────────────────────────

/// رقم يعدّ حتى قيمته، وعند تغيّرها ينتقل من القديمة إلى الجديدة
class FxCount extends StatelessWidget {
  const FxCount(this.value, {super.key, this.format, this.style});

  final num value;

  /// شكل الرقم النهائي، مثل Fmt.money. الافتراضي: رقم صحيح
  final String Function(num value)? format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final show = format ?? (num v) => v.round().toString();
    if (!Fx.on(context)) return m.Text(show(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: Fx.ms(700),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => m.Text(
        // أثناء العدّ بلا كسور، وفي النهاية القيمة الدقيقة
        show(v == value ? value : v.round()),
        style: style,
        maxLines: 1,
        semanticsLabel: show(value),
      ),
    );
  }
}

/// شريط نسبة يمتلئ تدريجياً ([value] من 0 إلى 1)
class FxBar extends StatelessWidget {
  const FxBar({
    super.key,
    required this.value,
    required this.height,
    required this.color,
    required this.background,
  });

  final double value;
  final double height;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: Fx.on(context) ? Fx.ms(700) : Duration.zero,
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => LinearProgressIndicator(
        value: v,
        minHeight: height,
        backgroundColor: background,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  التحميل
// ─────────────────────────────────────────────

/// بطاقات رمادية لامعة مكان المحتوى أثناء تحميله
class FxSkeleton extends StatefulWidget {
  const FxSkeleton({
    super.key,
    this.count = 6,
    this.dark = false,
    this.maxWidth = 1100,
    this.padding = const EdgeInsets.all(16),
  });

  final int count;

  /// للصفحات ذات الخلفية الداكنة
  final bool dark;
  final double maxWidth;
  final EdgeInsets padding;

  @override
  State<FxSkeleton> createState() => _FxSkeletonState();
}

class _FxSkeletonState extends State<FxSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Fx.ms(1300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Fx.on(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.dark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE6EAEF);
    final shine = widget.dark
        ? Colors.white.withValues(alpha: 0.22)
        : const Color(0xFFF6F8FA);

    final cards = Column(
      children: [
        for (var i = 0; i < widget.count; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _card(base),
          ),
      ],
    );

    return Semantics(
      label: tr('جاري التحميل...'),
      // يتأخر لحظة حتى لا يومض عندما تصل البيانات فوراً من ذاكرة الجهاز
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 350),
        curve: const Interval(0.4, 1),
        builder: (_, v, child) => Opacity(opacity: v, child: child),
        child: SingleChildScrollView(
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          padding: widget.padding,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxWidth),
              child: AnimatedBuilder(
                animation: _c,
                child: cards,
                builder: (_, child) => ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (rect) {
                    final x = -2 + 4 * _c.value;
                    return LinearGradient(
                      begin: Alignment(x - 1, 0),
                      end: Alignment(x + 1, 0),
                      colors: [
                        shine.withValues(alpha: 0),
                        shine,
                        shine.withValues(alpha: 0),
                      ],
                    ).createShader(rect);
                  },
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Color c) {
    Widget line(double widthFactor, double height) => FractionallySizedBox(
          widthFactor: widthFactor,
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c, width: 1.4),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                line(0.6, 14),
                const SizedBox(height: 10),
                line(0.85, 11),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  علامة النجاح
// ─────────────────────────────────────────────
class _SuccessMark extends StatefulWidget {
  const _SuccessMark({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_SuccessMark> createState() => _SuccessMarkState();
}

class _SuccessMarkState extends State<_SuccessMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Fx.ms(1000));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _part(double from, double to, Curve curve) =>
      Interval(from, to, curve: curve).transform(_c.value);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Center(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => Opacity(
              opacity: 1 - _part(0.8, 1, Curves.easeIn),
              child: Transform.scale(
                scale: _part(0, 0.3, Curves.easeOutBack),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    color: Color(0xFF16A34A),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x330D233A),
                        blurRadius: 24,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: CustomPaint(
                    painter: _CheckPainter(_part(0.2, 0.5, Curves.easeOut)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.29, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.67)
      ..lineTo(size.width * 0.72, size.height * 0.36);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.progress != progress;
}
