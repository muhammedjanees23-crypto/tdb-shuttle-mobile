import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class TicketDivider extends StatelessWidget {
  const TicketDivider({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Perforation(Theme.of(context).scaffoldBackgroundColor),
    child: const SizedBox(height: 10),
  );
}

class _Perforation extends CustomPainter {
  const _Perforation(this.paper);
  final Color paper;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final ink = Paint()..color = AppTheme.line;
    for (double x = 14; x < size.width - 14; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), ink);
    }
    for (final x in [0.0, size.width]) {
      canvas.drawCircle(Offset(x, y), 7, ink);
      canvas.drawCircle(Offset(x, y), 6, Paint()..color = paper);
    }
  }

  @override
  bool shouldRepaint(_Perforation oldDelegate) => oldDelegate.paper != paper;
}
