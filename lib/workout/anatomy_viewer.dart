import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../theme.dart';
import 'exercise.dart';
import 'viewer_bridge_stub.dart'
    if (dart.library.js_interop) 'viewer_bridge_web.dart';

/// The animated 3D figure. Either performs an exercise with its muscles
/// coloured by role, or stands still with every muscle sized individually.
/// Falls back to a still image where no WebView is available.
class AnatomyViewer extends StatefulWidget {
  AnatomyViewer.exercise(Exercise exercise, {super.key, this.focus})
    : scene = exercise.json,
      label = '3D anatomy model performing a ${exercise.name}',
      thumbnail = exercise.id,
      sizes = null;

  /// [sizes] maps muscle id to (relative size change, highlight 0..1).
  const AnatomyViewer.figure({
    super.key,
    required Map<String, (double, double)> this.sizes,
    required this.label,
  }) : scene = _figure,
       focus = null,
       thumbnail = null;

  static const _figure = <String, dynamic>{
    'id': 'stand',
    'orbit': '25deg 84deg 4.6m',
    'target': '0m 0.86m 0m',
    'fov': '26deg',
    'primary': <String>[],
    'secondary': <String>[],
    'stabilizers': <String>[],
  };

  final Map<String, dynamic> scene;
  final String label;

  /// Clip shown as a still image where 3D is not available.
  final String? thumbnail;
  final Map<String, (double, double)>? sizes;

  /// Id of the one muscle to show, or null for every worked muscle.
  final String? focus;

  static bool get isSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  State<AnatomyViewer> createState() => _AnatomyViewerState();
}

class _AnatomyViewerState extends State<AnatomyViewer> {
  // On web the script is loaded by web/index.html instead: browsers do not
  // run scripts that arrive through innerHTML, which is how the plugin renders.
  late final Future<String> _script = kIsWeb
      ? Future.value('')
      : rootBundle.loadString('assets/workout/viewer.js');

  Future<void> Function(String script)? _runScript;

  Map<String, List<double>>? get _sizes =>
      widget.sizes?.map((id, size) => MapEntry(id, [size.$1, size.$2]));

  void _send() {
    final kind = widget.sizes == null ? 'focus' : 'sizes';
    final json = jsonEncode(widget.sizes == null ? widget.focus : _sizes);
    if (kIsWeb) {
      sendToPage(kind, json);
    } else {
      _runScript?.call(
        'window.jijengeViewer && jijengeViewer("$kind", ${jsonEncode(json)})',
      );
    }
  }

  @override
  void didUpdateWidget(AnatomyViewer old) {
    super.didUpdateWidget(old);
    if (old.focus != widget.focus || !mapEquals(old.sizes, widget.sizes)) {
      _send();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AnatomyViewer.isSupported) {
      final thumbnail = widget.thumbnail;
      return thumbnail == null
          ? const Center(child: Text('The 3D view needs a phone or browser.'))
          : Image.asset(
              thumbnailOf(thumbnail, context),
              semanticLabel: widget.label,
            );
    }
    return FutureBuilder(
      future: _script,
      builder: (context, script) {
        if (!script.hasData) return const SizedBox.expand();
        final scene = widget.scene;
        final colors = context.colors;
        final sex = FigureSex.of(context);
        return ModelViewer(
          // Changing the theme or figure reloads the viewer.
          key: ValueKey((colors.isDark, sex)),
          src:
              '${kIsWeb ? 'assets/' : ''}assets/workout/anatomy_${sex.name}.glb',
          alt: widget.label,
          backgroundColor: colors.field,
          animationName: scene['id'] as String,
          autoPlay: true,
          loading: Loading.eager,
          reveal: Reveal.manual,
          cameraControls: true,
          disablePan: true,
          disableTap: true,
          interactionPrompt: InteractionPrompt.none,
          cameraOrbit: scene['orbit'] as String,
          cameraTarget: scene['target'] as String,
          fieldOfView: scene['fov'] as String,
          minCameraOrbit: 'auto 20deg 2m',
          maxCameraOrbit: 'auto 100deg 7m',
          minFieldOfView: '12deg',
          maxFieldOfView: '40deg',
          shadowIntensity: 0.6,
          innerModelViewerHtml: _controls(colors.isDark),
          relatedCss: _css(colors),
          relatedJs: script.data,
          onWebViewCreated: (controller) =>
              _runScript = controller.runJavaScript,
          javascriptChannels: {
            // The state may have changed while the model was loading.
            JavascriptChannel('ViewerReady', onMessageReceived: (_) => _send()),
          },
        );
      },
    );
  }

  String _controls(bool dark) {
    final isFigure = widget.sizes != null;
    final data = const HtmlEscape().convert(
      jsonEncode({
        ...widget.scene,
        'dark': dark,
        if (isFigure) 'sizes': _sizes else 'focus': widget.focus,
      }),
    );
    const playback = '''
  <button data-action="play">Pause</button>
  <button data-action="speed" aria-pressed="false">Slow</button>
  <button data-action="muscles" aria-pressed="false">Skeleton</button>''';
    return '''
<div class="bar" data-exercise="$data">${isFigure ? '' : playback}
  <span></span>
  <button data-action="view" data-angle="0deg">Front</button>
  <button data-action="view" data-angle="90deg">Side</button>
  <button data-action="view" data-angle="180deg">Back</button>
</div>''';
  }

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  static String _css(AppColors c) =>
      '''
model-viewer { --progress-bar-color: ${_hex(c.ink)}; --poster-color: ${_hex(c.field)}; }
.bar { position: absolute; left: 10px; right: 10px; bottom: 8px; display: flex; flex-wrap: wrap; gap: 4px; }
.bar span { flex: 1; }
.bar button { font: 600 12px system-ui, sans-serif; min-height: 44px; padding: 0 8px; color: ${_hex(c.ink)};
  background: ${_hex(c.page)}; border: 0; border-radius: 6px; }
.bar button[aria-pressed=true] { color: ${_hex(c.page)}; background: ${_hex(c.ink)}; }
.bar button:focus-visible { outline: 2px solid ${_hex(c.ink)}; outline-offset: 2px; }
''';
}
