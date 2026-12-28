import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// A number with minus and plus buttons. Holding a button keeps counting,
/// faster the longer it is held.
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    this.min = 1,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  Timer? _hold;

  void _step(int by) {
    final next = widget.value + by;
    if (next < widget.min || next > widget.max) return _release();
    widget.onChanged(next);
  }

  void _repeat(int by, [int count = 0]) {
    _step(by);
    if (count > 0 && _hold == null) return; // reached the limit
    _hold = Timer(
      Duration(milliseconds: max(50, 260 - 25 * count)),
      () => _repeat(by, count + 1),
    );
  }

  void _release() {
    _hold?.cancel();
    _hold = null;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  Widget _button(IconData icon, String tooltip, int by, bool enabled) {
    return GestureDetector(
      onLongPressStart: enabled ? (_) => _repeat(by) : null,
      onLongPressEnd: (_) => _release(),
      onLongPressCancel: _release,
      child: IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: enabled ? () => _step(by) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    // A long press counts, so it must not open the tooltip instead.
    return TooltipTheme(
      data: const TooltipThemeData(triggerMode: TooltipTriggerMode.manual),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          _button(
            LucideIcons.minus,
            'Fewer: $label',
            -1,
            widget.value > widget.min,
          ),
          SizedBox(
            width: 34,
            child: Text(
              '${widget.value}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          _button(
            LucideIcons.plus,
            'More: $label',
            1,
            widget.value < widget.max,
          ),
        ],
      ),
    );
  }
}
