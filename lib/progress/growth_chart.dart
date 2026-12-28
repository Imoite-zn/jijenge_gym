import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import '../workout/exercise.dart';
import 'growth.dart';

/// Expected growth of one muscle over the year. Drag to move through the
/// weeks, or use the arrow keys (with Shift for 4 weeks), Page Up and Page
/// Down (13 weeks), Home and End. Logged weeks are solid, the forecast is dashed,
/// and the band covers where most people land.
class GrowthChart extends StatelessWidget {
  const GrowthChart({
    super.key,
    required this.gains,
    required this.top,
    required this.currentWeek,
    required this.week,
    required this.valueLabel,
    required this.onWeek,
  });

  /// Relative gain for each week.
  final List<double> gains;

  /// Upper end of the vertical axis.
  final double top;
  final int currentWeek;
  final int week;

  /// Reading at [week], for screen readers.
  final String valueLabel;
  final ValueChanged<int> onWeek;

  static const _height = 168.0;

  int get _last => gains.length - 1;

  void _go(int to) => onWeek(to.clamp(0, _last));

  @override
  Widget build(BuildContext context) {
    return Semantics(
      slider: true,
      label: 'Growth timeline',
      value: 'Week $week, $valueLabel',
      increasedValue: 'Week ${min(week + 1, _last)}',
      decreasedValue: 'Week ${max(week - 1, 0)}',
      onIncrease: () => _go(week + 1),
      onDecrease: () => _go(week - 1),
      child: Focus(
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          final stride = HardwareKeyboard.instance.isShiftPressed ? 4 : 1;
          final to = switch (event.logicalKey) {
            LogicalKeyboardKey.arrowRight => week + stride,
            LogicalKeyboardKey.arrowLeft => week - stride,
            LogicalKeyboardKey.pageUp => week + 13,
            LogicalKeyboardKey.pageDown => week - 13,
            LogicalKeyboardKey.home => 0,
            LogicalKeyboardKey.end => _last,
            _ => null,
          };
          if (to == null) return KeyEventResult.ignored;
          _go(to);
          return KeyEventResult.handled;
        },
        child: Builder(
          builder: (context) => LayoutBuilder(
            builder: (context, size) {
              void seek(Offset at) {
                final plot = _ChartPainter.plotOf(Size(size.maxWidth, _height));
                _go(((at.dx - plot.left) / plot.width * _last).round());
              }

              return GestureDetector(
                onTapDown: (d) => seek(d.localPosition),
                onHorizontalDragStart: (d) => seek(d.localPosition),
                onHorizontalDragUpdate: (d) => seek(d.localPosition),
                child: CustomPaint(
                  size: Size(size.maxWidth, _height),
                  painter: _ChartPainter(
                    this,
                    colors: context.colors,
                    red: MuscleRole.primary.color(context),
                    focused: Focus.of(context).hasPrimaryFocus,
                    scaler: MediaQuery.textScalerOf(context),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(
    this.chart, {
    required this.colors,
    required this.red,
    required this.focused,
    required this.scaler,
  });

  final GrowthChart chart;
  final AppColors colors;
  final Color red;
  final bool focused;
  final TextScaler scaler;

  static Rect plotOf(Size size) =>
      Rect.fromLTRB(40, 12, size.width - 12, size.height - 26);

  @override
  void paint(Canvas canvas, Size size) {
    final plot = plotOf(size);
    final last = chart.gains.length - 1;
    double x(num week) => plot.left + plot.width * week / last;
    double y(double gain) =>
        plot.bottom - plot.height * min(gain / chart.top, 1);

    void label(String text, Offset at, {bool centre = false}) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Archivo',
            fontSize: 12,
            color: colors.muted,
          ),
        ),
        textScaler: scaler.clamp(maxScaleFactor: 1.3),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        at - Offset(centre ? painter.width / 2 : 0, painter.height / 2),
      );
      painter.dispose();
    }

    final grid = Paint()
      ..color = colors.line
      ..strokeWidth = 1;
    for (final part in [0.0, 0.5, 1.0]) {
      final gain = chart.top * part;
      canvas.drawLine(
        Offset(plot.left, y(gain)),
        Offset(plot.right, y(gain)),
        grid,
      );
      label('${(gain * 100).round()}%', Offset(0, y(gain)));
    }
    for (final week in [0, 13, 26, 39, 52]) {
      label(
        week == 0 ? 'Start' : 'Wk $week',
        Offset(x(week), size.height - 9),
        centre: true,
      );
    }

    final band = Path()
      ..moveTo(x(0), y(chart.gains[0] * GrowthModel.highResponse));
    for (var w = 1; w <= last; w++) {
      band.lineTo(x(w), y(chart.gains[w] * GrowthModel.highResponse));
    }
    for (var w = last; w >= 0; w--) {
      band.lineTo(x(w), y(chart.gains[w] * GrowthModel.lowResponse));
    }
    canvas.drawPath(
      band..close(),
      Paint()..color = red.withValues(alpha: 0.16),
    );

    final line = Paint()
      ..color = red
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var w = 0; w < last; w++) {
      final from = Offset(x(w), y(chart.gains[w]));
      final to = Offset(x(w + 1), y(chart.gains[w + 1]));
      if (w < chart.currentWeek || w.isEven) canvas.drawLine(from, to, line);
    }

    final at = Offset(x(chart.week), y(chart.gains[chart.week]));
    canvas
      ..drawLine(
        Offset(at.dx, plot.top),
        Offset(at.dx, plot.bottom),
        Paint()
          ..color = colors.ink
          ..strokeWidth = 1.5,
      )
      ..drawCircle(at, focused ? 13 : 11, Paint()..color = colors.page)
      ..drawCircle(at, focused ? 11 : 9, Paint()..color = colors.ink)
      ..drawCircle(at, 3, Paint()..color = colors.page);
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}
