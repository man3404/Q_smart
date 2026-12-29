import 'dart:async';
import 'dart:math' as math;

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
  /// [confetti] يضيف قصاصات ملوّنة — للإنجازات المهمة فقط.
  static void success(BuildContext context, {bool confetti = false}) {
    HapticFeedback.mediumImpact();
    if (confetti) Fx.confetti(context);
    _play(context, (onDone) => _SuccessMark(onDone: onDone));
  }

  /// قصاصات احتفال ملوّنة تنطلق من وسط الشاشة ثم تتساقط وتختفي وحدها
  static void confetti(BuildContext context) =>
      _play(context, (onDone) => _Confetti(onDone: onDone));

  /// يعرض مؤثراً فوق كل الصفحات ويزيله عند انتهائه
  static void _play(
    BuildContext context,
    Widget Function(VoidCallback onDone) effect,
  ) {
    if (!on(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => effect(() => entry
        ..remove()
        ..dispose()),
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
//  الإطار الملوّن
// ─────────────────────────────────────────────

/// إطار رفيع بألوان الطيف تدور ببطء حول البطاقة.
///
/// [radius] نفس استدارة زوايا البطاقة، و [margin] المسافة خارج الإطار.
/// [interactive] للبطاقات القابلة للضغط: يزداد السمك عند التمرير أو الضغط.
class FxFrame extends StatefulWidget {
  const FxFrame({
    super.key,
    required this.radius,
    required this.child,
    this.interactive = false,
    this.margin = EdgeInsets.zero,
  });

  /// false → يلغي الإطار الملوّن من كل بطاقات التطبيق
  static const bool enabled = true;

  final double radius;
  final Widget child;
  final bool interactive;
  final EdgeInsetsGeometry margin;

  @override
  State<FxFrame> createState() => _FxFrameState();
}

class _FxFrameState extends State<FxFrame> with TickerProviderStateMixin {
  /// دورة الألوان الكاملة بالملّي ثانية
  static const _cycle = 7000;

  // فحص واحد مشترك: البطاقات خارج الشاشة تتوقف حركتها حتى لا تُبطئ القوائم
  static final Set<_FxFrameState> _all = {};
  static Timer? _watch;

  late final AnimationController _turn;

  /// السمك: 0 عادي، 1 أعرض
  late final AnimationController _power;

  Size _screen = Size.zero;
  bool _motion = false;

  @override
  void initState() {
    super.initState();
    _turn = AnimationController(vsync: this, duration: Fx.ms(_cycle));
    _power = AnimationController(vsync: this, duration: Fx.ms(220));
    if (!FxFrame.enabled) return;
    _all.add(this);
    _watch ??= Timer.periodic(const Duration(milliseconds: 300), (_) {
      for (final frame in _all) {
        frame._sync();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screen = MediaQuery.sizeOf(context);
    _motion = FxFrame.enabled && Fx.on(context);
    if (!_motion) {
      _turn.stop();
    } else if (!_turn.isAnimating) {
      _start();
    }
  }

  @override
  void dispose() {
    _all.remove(this);
    if (_all.isEmpty) {
      _watch?.cancel();
      _watch = null;
    }
    _turn.dispose();
    _power.dispose();
    super.dispose();
  }

  /// تبدأ من الساعة حتى تدور ألوان كل البطاقات معاً
  void _start() {
    final cycle = _turn.duration!.inMilliseconds;
    _turn.value = (DateTime.now().millisecondsSinceEpoch % cycle) / cycle;
    _turn.repeat();
  }

  void _sync() {
    if (!mounted || !_motion) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final area = box.localToGlobal(Offset.zero) & box.size;
    final visible = area.overlaps((Offset.zero & _screen).inflate(80));
    if (visible && !_turn.isAnimating) {
      _start();
    } else if (!visible && _turn.isAnimating) {
      _turn.stop();
    }
  }

  void _highlight(bool on) {
    if (mounted) on ? _power.forward() : _power.reverse();
  }

  @override
  Widget build(BuildContext context) {
    Widget result = widget.child;
    if (FxFrame.enabled) {
      result = Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          result,
          Positioned.fill(
            child: IgnorePointer(
              // طبقة مستقلة: حركة الإطار لا تعيد رسم البطاقة نفسها
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _FramePainter(_turn, _power, widget.radius),
                ),
              ),
            ),
          ),
        ],
      );
      if (widget.interactive) {
        result = MouseRegion(
          onEnter: (_) => _highlight(true),
          onExit: (_) => _highlight(false),
          child: Listener(
            onPointerDown: (_) => _highlight(true),
            onPointerUp: (_) => _highlight(false),
            onPointerCancel: (_) => _highlight(false),
            child: result,
          ),
        );
      }
    }
    return Padding(padding: widget.margin, child: result);
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter(this.turn, this.power, this.radius)
      : super(repaint: Listenable.merge([turn, power]));

  final Animation<double> turn;
  final Animation<double> power;
  final double radius;

  /// أول لون وآخر لون متطابقان حتى لا يظهر فاصل في الدائرة
  static const _colors = [
    Color(0xFFFF4D4D), // أحمر
    Color(0xFFFFB02E), // برتقالي
    Color(0xFF3DDC5B), // أخضر
    Color(0xFF22D3EE), // سماوي
    Color(0xFF3B82F6), // أزرق
    Color(0xFFD946EF), // بنفسجي
    Color(0xFFFF4D4D),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // سمك الإطار: 2 عادي، و 3 عند التمرير أو الضغط
    final width = 2 + power.value;
    final rect = Offset.zero & size;
    final card = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawDRRect(
      card.inflate(width),
      card.deflate(0.5), // تداخل بسيط يمنع ظهور فراغ بين الإطار والبطاقة
      Paint()
        ..shader = SweepGradient(
          colors: _colors,
          transform: GradientRotation(math.pi * 2 * turn.value),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.radius != radius;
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

// ─────────────────────────────────────────────
//  قصاصات الاحتفال (Confetti)
// ─────────────────────────────────────────────
class _Confetti extends StatefulWidget {
  const _Confetti({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti>
    with SingleTickerProviderStateMixin {
  /// عدد القصاصات
  static const _count = 110;

  late final AnimationController _c =
      AnimationController(vsync: this, duration: Fx.ms(2800));
  late final List<_Piece> _pieces;

  @override
  void initState() {
    super.initState();
    final random = math.Random();
    _pieces = List.generate(_count, (i) => _Piece(random, i));
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(_c, _pieces),
          ),
        ),
      ),
    );
  }
}

/// قصاصة واحدة: قيمها عشوائية وثابتة طوال الحركة
class _Piece {
  _Piece(math.Random r, int index)
      : color = _colors[index % _colors.length],
        round = index % 4 == 0,
        angle = math.pi / 2 + (r.nextDouble() - 0.5) * math.pi * 0.95,
        power = 0.3 + r.nextDouble() * 0.7,
        fall = 0.75 + r.nextDouble() * 0.5,
        width = 6 + r.nextDouble() * 5,
        phase = r.nextDouble() * math.pi * 2,
        spin = (r.nextDouble() - 0.5) * 12,
        tumble = 8 + r.nextDouble() * 10;

  static const _colors = [
    Color(0xFFCB9F2B), // ذهبي التطبيق
    Color(0xFF2F9BFF),
    Color(0xFFFF5E7E),
    Color(0xFF2ECC71),
    Color(0xFFA25AFD),
    Color(0xFFFF8A3D),
  ];

  final Color color;
  final bool round;
  final double angle;
  final double power;
  final double fall;
  final double width;
  final double phase;
  final double spin;
  final double tumble;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.animation, this.pieces) : super(repaint: animation);

  final Animation<double> animation;
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0 || t >= 1) return;

    // اندفاع سريع يتباطأ بمقاومة الهواء، ثم سقوط هادئ
    final burst = 1 - math.exp(-14 * t);
    final reach = (size.height * 0.5).clamp(240.0, 560.0);
    final drop = size.height * 0.62 * t;
    final opacity = 1 - const Interval(0.6, 1).transform(t);
    final paint = Paint();

    for (final p in pieces) {
      final distance = reach * p.power * burst;
      final sway = math.sin(p.phase + t * 14) * 10 * t;
      canvas
        ..save()
        ..translate(
          size.width / 2 + math.cos(p.angle) * distance + sway,
          size.height / 2 - math.sin(p.angle) * distance + drop * p.fall,
        )
        ..rotate(p.phase + p.spin * t)
        ..scale(1, math.cos(p.phase + p.tumble * t));
      paint.color = p.color.withValues(alpha: opacity);
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: p.width,
        height: p.round ? p.width : p.width * 0.6,
      );
      if (p.round) {
        canvas.drawOval(rect, paint);
      } else {
        canvas.drawRect(rect, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.pieces != pieces;
}
