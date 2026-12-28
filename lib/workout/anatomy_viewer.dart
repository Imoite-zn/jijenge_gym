import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import 'exercise.dart';
import 'viewer_bridge_stub.dart'
    if (dart.library.js_interop) 'viewer_bridge_web.dart';

/// The animated 3D figure. Either performs an exercise with its muscles
/// coloured by role, or stands still with every muscle sized individually.
/// Falls back to a still image where no WebView is available.
class AnatomyViewer extends StatefulWidget {
  AnatomyViewer.exercise(Exercise exercise, {super.key})
    : scene = exercise.json,
      label = '3D anatomy model performing a ${exercise.name}',
      thumbnail = exercise.thumbnail,
      sizes = null;

  /// [sizes] maps muscle id to (relative size change, highlight 0..1).
  const AnatomyViewer.figure({
    super.key,
    required Map<String, (double, double)> this.sizes,
    required this.label,
  }) : scene = _figure,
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
  final String? thumbnail;
  final Map<String, (double, double)>? sizes;

  static const background = Color(0xFFFAF9F7);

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

  void _sendSizes() {
    if (widget.sizes == null) return;
    final json = jsonEncode(_sizes);
    if (kIsWeb) {
      sendSizesToPage(json);
    } else {
      _runScript?.call('window.jijengeSizes && jijengeSizes($json)');
    }
  }

  @override
  void didUpdateWidget(AnatomyViewer old) {
    super.didUpdateWidget(old);
    if (!mapEquals(old.sizes, widget.sizes)) _sendSizes();
  }

  @override
  Widget build(BuildContext context) {
    if (!AnatomyViewer.isSupported) {
      final thumbnail = widget.thumbnail;
      return thumbnail == null
          ? const Center(child: Text('The 3D view needs a phone or browser.'))
          : Image.asset(thumbnail, semanticLabel: widget.label);
    }
    return FutureBuilder(
      future: _script,
      builder: (context, script) {
        if (!script.hasData) return const SizedBox.expand();
        final scene = widget.scene;
        return ModelViewer(
          src: '${kIsWeb ? 'assets/' : ''}assets/workout/anatomy.glb',
          alt: widget.label,
          backgroundColor: AnatomyViewer.background,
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
          innerModelViewerHtml: _controls(),
          relatedCss: _css,
          relatedJs: script.data,
          onWebViewCreated: (controller) =>
              _runScript = controller.runJavaScript,
          javascriptChannels: {
            // Sizes may have changed while the model was loading.
            JavascriptChannel(
              'ViewerReady',
              onMessageReceived: (_) => _sendSizes(),
            ),
          },
        );
      },
    );
  }

  String _controls() {
    final isFigure = widget.sizes != null;
    final data = const HtmlEscape().convert(
      jsonEncode({...widget.scene, if (isFigure) 'sizes': _sizes}),
    );
    const playback = '''
  <button data-action="play">Pause</button>
  <button data-action="speed" aria-pressed="false">Slow</button>
  <button data-action="muscles" aria-pressed="false">All muscles</button>''';
    return '''
<div class="bar" data-exercise="$data">${isFigure ? '' : playback}
  <span></span>
  <button data-action="view" data-angle="0deg">Front</button>
  <button data-action="view" data-angle="90deg">Side</button>
  <button data-action="view" data-angle="180deg">Back</button>
</div>''';
  }

  static const _css = '''
model-viewer { --progress-bar-color: #a64f49; --poster-color: #faf9f7; }
.bar { position: absolute; left: 10px; right: 10px; bottom: 8px; display: flex; flex-wrap: wrap; gap: 4px; }
.bar span { flex: 1; }
.bar button { font: 600 12px system-ui, sans-serif; min-height: 44px; padding: 0 8px; color: #2b2727;
  background: #fff; border: 1px solid #cfc8c0; border-radius: 8px; }
.bar button[aria-pressed=true] { color: #fff; background: #2b2727; border-color: #2b2727; }
.bar button:focus-visible { outline: 2px solid #5a64a8; outline-offset: 2px; }
''';
}
