import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Shows a short message above the bottom bar. Newer messages stack on top of
/// older ones, a swipe down dismisses, and touching or pointing at the stack
/// pauses its timers. The behaviour follows the Sonner web library.
void showToast(
  BuildContext context,
  String title, {
  String? detail,
  String? action,
  VoidCallback? onAction,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  var host = _hosts[overlay];
  if (host == null) {
    final key = GlobalKey<_ToastHostState>();
    host = _hosts[overlay] = key;
    overlay.insert(OverlayEntry(builder: (_) => _ToastHost(key: key)));
  }
  final toast = _Toast(title, detail, action, onAction);
  final state = host.currentState;
  if (state != null) {
    state.add(toast);
  } else {
    // The host builds in the coming frame.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => host?.currentState?.add(toast),
    );
  }
}

final _hosts = Expando<GlobalKey<_ToastHostState>>();

class _Toast {
  _Toast(this.title, this.detail, this.action, this.onAction);

  final String title;
  final String? detail;
  final String? action;
  final VoidCallback? onAction;
  final key = UniqueKey();

  /// Time on screen left, in seconds. Longer when there is something to press.
  late double left = action == null ? 4 : 6;
}

class _ToastHost extends StatefulWidget {
  const _ToastHost({super.key});

  @override
  State<_ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<_ToastHost> {
  static const _shown = 3;
  static const _tick = Duration(milliseconds: 200);

  /// Newest first.
  final _toasts = <_Toast>[];
  Timer? _timer;
  bool _held = false;

  void add(_Toast toast) {
    setState(() {
      _toasts.insert(0, toast);
      if (_toasts.length > _shown) _toasts.removeLast();
    });
    _timer ??= Timer.periodic(_tick, (_) => _count());
  }

  void _count() {
    // With a screen reader on, messages stay until they are dismissed.
    if (_held || MediaQuery.accessibleNavigationOf(context)) return;
    for (final toast in _toasts) {
      toast.left -= _tick.inMilliseconds / 1000;
    }
    if (_toasts.any((t) => t.left <= 0)) {
      setState(() => _toasts.removeWhere((t) => t.left <= 0));
    }
    _stopWhenEmpty();
  }

  void _stopWhenEmpty() {
    if (_toasts.isNotEmpty) return;
    _timer?.cancel();
    _timer = null;
    _held = false;
  }

  void _remove(_Toast toast) {
    setState(() => _toasts.remove(toast));
    _stopWhenEmpty();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : const Duration(milliseconds: 260);
    return Positioned(
      left: 16,
      right: 16,
      bottom: max(MediaQuery.paddingOf(context).bottom, 0) + 92,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: MouseRegion(
            onEnter: (_) => _held = true,
            onExit: (_) => _held = false,
            child: Listener(
              onPointerDown: (_) => _held = true,
              onPointerUp: (_) => _held = false,
              onPointerCancel: (_) => _held = false,
              child: Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: [
                  for (final (i, toast) in _toasts.indexed.toList().reversed)
                    AnimatedSlide(
                      key: toast.key,
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      // Older messages peek out above the newest.
                      offset: Offset(0, -0.18 * i),
                      child: AnimatedScale(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        scale: 1 - 0.05 * i,
                        child: _enter(toast, duration, front: i == 0),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _enter(_Toast toast, Duration duration, {required bool front}) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 40 * (1 - t)),
          child: child,
        ),
      ),
      child: ExcludeSemantics(
        excluding: !front,
        child: Dismissible(
          key: toast.key,
          direction: DismissDirection.down,
          resizeDuration: null,
          dismissThresholds: const {DismissDirection.down: 0.4},
          onDismissed: (_) => _remove(toast),
          child: _card(toast),
        ),
      ),
    );
  }

  Widget _card(_Toast toast) {
    // Always dark, so it stands clear of the page in the light theme.
    return Theme(
      data: Jijenge.dark,
      child: Builder(
        builder: (context) {
          final text = Theme.of(context).textTheme;
          return Semantics(
            liveRegion: true,
            container: true,
            onDismiss: () => _remove(toast),
            child: Material(
              color: context.colors.field,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
                side: BorderSide(color: context.colors.line),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(toast.title, style: text.titleMedium),
                            if (toast.detail != null)
                              Text(toast.detail!, style: text.bodySmall),
                          ],
                        ),
                      ),
                      if (toast.action != null)
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: Jijenge.yellow,
                          ),
                          onPressed: () {
                            _remove(toast);
                            toast.onAction?.call();
                          },
                          child: Text(toast.action!),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
