import 'package:flutter/material.dart';

import 'package:q_smart/core/widgets/effects.dart';
import 'package:q_smart/core/widgets/portal_ui.dart';

/// صفحة تجربة فقط — لا تتصل بقاعدة البيانات ولا تضيف شيئاً.
/// التشغيل:  flutter run -t lib/confetti_demo.dart
void main() => runApp(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: _ConfettiDemo(),
      ),
    );

class _ConfettiDemo extends StatelessWidget {
  const _ConfettiDemo();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 48, 20, 28),
          children: [
            PortalGrid(
              children: [
                for (final (emoji, title) in const [
                  ('🏢', 'قسم العقارات'),
                  ('💰', 'قسم المصروفات'),
                  ('🔧', 'قسم الصيانة'),
                  ('📝', 'المهام والملاحظات'),
                ])
                  PortalTile(
                    emoji: emoji,
                    title: title,
                    onTap: () {},
                  ),
              ],
            ),
            const SizedBox(height: 48),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton(
                  onPressed: () => Fx.success(context, confetti: true),
                  child: const Text('نجاح + قصاصات'),
                ),
                OutlinedButton(
                  onPressed: () => Fx.confetti(context),
                  child: const Text('قصاصات فقط'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
