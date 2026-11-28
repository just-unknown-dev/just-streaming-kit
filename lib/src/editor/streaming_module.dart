import 'package:flutter/material.dart';
import 'package:just_editor_core/just_editor_core.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

import '../streaming_builder.dart';
import '../streaming_stats_layer.dart';

/// Streaming in the editor:
///
/// - on the Level Designer's status bar: Build Streaming for the open
///   scene, and the stats overlay ([StreamingStatsLayer]) while it plays;
/// - on a World Streaming card: Build Streaming, and how many cells the
///   level is cut into (and, playing, how many are loaded).
///
/// Build Streaming cuts the open scene into `assets/streaming/<scene>.world.json`
/// (what the game loads to stream it) and a file a cell. Build HLOD first,
/// so far cells have their proxies.
///
/// Design-time only: import `package:just_streaming_kit/editor.dart` from
/// the game's debug entry point.
class StreamingModule extends EditorModule {
  @override
  String get id => 'just_streaming_kit';

  @override
  String get name => 'Streaming';

  @override
  IconData? get icon => Icons.travel_explore_rounded;

  @override
  List<StatusBarControl> get statusControls => [
    StatusBarControl(id: 'streaming.view', order: 141, build: (context, session) => _StreamingView(scope: session.scope)),
  ];

  @override
  List<ComponentEditorExtras> get componentExtras => [
    ComponentEditorExtras(
      type: 'WorldStreamingComponent',
      summary: (c) => StreamingEditorBuild.summaryOf(c as WorldStreamingComponent),
      actions: [
        InspectorAction(
          id: 'streaming.build',
          label: 'Build Streaming',
          icon: Icons.travel_explore_rounded,
          run: (context, c) async {
            final scope = EditorScopeProvider.maybeOf(context);
            if (scope != null) await StreamingEditorBuild.build(scope);
          },
        ),
      ],
    ),
  ];
}

/// Builds the open scene for streaming from the editor (the status bar and
/// the World Streaming card share it).
abstract final class StreamingEditorBuild {
  /// Whether a build is under way, and what the last one said.
  static final ValueNotifier<bool> building = ValueNotifier(false);
  static final ValueNotifier<String?> lastResult = ValueNotifier(null);

  /// A few words for the World Streaming card's header.
  static String summaryOf(WorldStreamingComponent c) {
    if (building.value) return 'building…';
    if (c.cells.isEmpty) return 'not built';
    final s = c.state;
    if (s == null) return '${c.cells.length} cells';
    return '${s.count(StreamingCellStatus.loaded)} of ${c.cells.length} cells loaded';
  }

  /// Builds it; what came of it (also in [lastResult]).
  static Future<String> build(EditorScope scope) async {
    if (building.value) return 'already building';
    final scene = scope.sceneState.activeScene.value;
    if (scene == null) return lastResult.value = 'No scene is open.';
    building.value = true;
    try {
      final graphics = scope.engine?.graphics3D;
      final world = scope.world;
      final cut = await StreamingBuilder.build(
        world: world,
        codec: scope.codec,
        scene: scene.name,
        projectRoot: scope.projectRoot,
        header: scene.toJson(),
        rootOrder: scope.sceneState.rootOrder(world),
        spatial: graphics != null && graphics.isStarted ? graphics.sceneRenderer.spatial : null,
      );
      return lastResult.value = 'Streaming built: $cut. The game loads ${StreamingBuild.worldPathFor(scene.name)}.';
    } on Object catch (error) {
      return lastResult.value = 'Streaming build failed: $error';
    } finally {
      building.value = false;
    }
  }
}

class _StreamingView extends StatelessWidget {
  const _StreamingView({required this.scope});

  final EditorScope scope;

  @override
  Widget build(BuildContext context) {
    final engine = scope.engine;
    if (engine == null || engine.graphics3D == null) return const SizedBox.shrink();
    final text = TextStyle(color: EditorTheme.textSecondary, fontSize: 11);
    return PopupMenuButton<String>(
      tooltip: 'Streaming: cut this level into cells the game loads around the player',
      color: EditorTheme.menuBg,
      onSelected: (v) {
        switch (v) {
          case 'build':
            final messenger = ScaffoldMessenger.maybeOf(context);
            StreamingEditorBuild.build(scope).then((text) {
              messenger?.showSnackBar(SnackBar(content: Text(text)));
            });
          case 'stats':
            StreamingStatsLayer.install(engine);
            StreamingStatsLayer.visible.value = !StreamingStatsLayer.visible.value;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(value: 'build', child: Text('Build streaming for this scene', style: text)),
        CheckedPopupMenuItem(
          value: 'stats',
          checked: StreamingStatsLayer.visible.value,
          child: Text('Streaming stats while playing', style: text),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text('Streaming', style: text),
      ),
    );
  }
}
