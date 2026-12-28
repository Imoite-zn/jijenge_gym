import 'package:flutter/material.dart';

import '../theme.dart';

/// One end of a barbell that gains a plate for every planned exercise done
/// this week. Plates still to earn are outlined.
class LoadedBar extends StatelessWidget {
  const LoadedBar({super.key, required this.done, required this.planned});

  final int done;
  final int planned;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: done.toDouble()),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => CustomPaint(
        size: const Size(double.infinity, 56),
        painter: _BarPainter(value, planned),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.done, this.planned);

  final double done;
  final int planned;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()..color = Jijenge.onYellow;
    final outline = Paint()
      ..color = Jijenge.onYellow.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final mid = size.height / 2;
    void block(double x, double w, double h, Paint paint) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, mid - h / 2, w, h),
        Radius.circular(w / 3 < 4 ? w / 3 : 4),
      ),
      paint,
    );
    // Shaft, collar and sleeve.
    canvas.drawRect(Rect.fromLTWH(-40, mid - 3, 64, 6), ink);
    block(20, 9, 24, ink);
    canvas.drawRect(Rect.fromLTRB(29, mid - 5, size.width, mid + 5), ink);

    const first = 34.0, gap = 3.0;
    final room = size.width - first - 28;
    final step = (room / planned).clamp(4.0, 27.0);
    // Outlines first, on a cut-out so the sleeve does not show through.
    for (var i = 0; i < planned; i++) {
      final x = first + i * step;
      final loaded = (done - i).clamp(0.0, 1.0);
      if (loaded < 1) {
        block(x + .75, step - gap - 1.5, size.height - 1.5, outline);
      }
      if (loaded > 0) {
        // A plate slides on from the end of the sleeve.
        final from = size.width * (1 - loaded);
        block(x + from, step - gap, size.height, ink);
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.done != done || old.planned != planned;
}
