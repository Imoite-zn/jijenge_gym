import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import 'exercise.dart';

/// The animated 3D figure performing [exercise], with its muscles coloured by
/// role. Falls back to a still image where no WebView is available.
class AnatomyViewer extends StatefulWidget {
  const AnatomyViewer({super.key, required this.exercise});

  final Exercise exercise;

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

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    if (!AnatomyViewer.isSupported) {
      return Image.asset(exercise.thumbnail, semanticLabel: exercise.name);
    }
    return FutureBuilder(
      future: _script,
      builder: (context, script) {
        if (!script.hasData) return const SizedBox.expand();
        return ModelViewer(
          src: '${kIsWeb ? 'assets/' : ''}assets/workout/anatomy.glb',
          alt: '3D anatomy model performing a ${exercise.name}',
          backgroundColor: AnatomyViewer.background,
          animationName: exercise.id,
          autoPlay: true,
          loading: Loading.eager,
          reveal: Reveal.manual,
          cameraControls: true,
          disablePan: true,
          disableTap: true,
          interactionPrompt: InteractionPrompt.none,
          cameraOrbit: exercise.json['orbit'] as String,
          cameraTarget: exercise.json['target'] as String,
          fieldOfView: exercise.json['fov'] as String,
          minCameraOrbit: 'auto 20deg 2m',
          maxCameraOrbit: 'auto 100deg 7m',
          minFieldOfView: '12deg',
          maxFieldOfView: '40deg',
          shadowIntensity: 0.6,
          innerModelViewerHtml: _controls(exercise),
          relatedCss: _css,
          relatedJs: script.data,
        );
      },
    );
  }

  static String _controls(Exercise exercise) {
    final data = const HtmlEscape().convert(jsonEncode(exercise.json));
    return '''
<div class="bar" data-exercise="$data">
  <button data-action="play">Pause</button>
  <button data-action="speed" aria-pressed="false">Slow</button>
  <button data-action="muscles" aria-pressed="false">All muscles</button>
  <span></span>
  <button data-action="view" data-angle="0deg">Front</button>
  <button data-action="view" data-angle="90deg">Side</button>
  <button data-action="view" data-angle="180deg">Back</button>
</div>''';
  }

  static const _css = '''
model-viewer { --progress-bar-color: #a94340; --poster-color: #faf9f7; }
.bar { position: absolute; left: 10px; right: 10px; bottom: 8px; display: flex; flex-wrap: wrap; gap: 4px; }
.bar span { flex: 1; }
.bar button { font: 600 12px system-ui, sans-serif; min-height: 44px; padding: 0 8px; color: #2b2727;
  background: #fff; border: 1px solid #cfc8c0; border-radius: 8px; }
.bar button[aria-pressed=true] { color: #fff; background: #2b2727; border-color: #2b2727; }
.bar button:focus-visible { outline: 2px solid #4b57a6; outline-offset: 2px; }
''';
}
