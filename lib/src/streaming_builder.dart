import 'dart:convert';
import 'dart:io';

import 'package:just_editor_core/just_editor_core.dart' show SceneCodec;
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart' show AabbTreeSpatialIndex;

import 'pubspec_assets.dart';

/// Builds a level for streaming from the world it is open in: each
/// top-level hierarchy encoded as Save writes it, placed by what it draws
/// (the renderer's spatial index) or where its root is, cut by
/// [StreamingBuild.cut] and written beside the project's other assets —
/// `assets/streaming/<scene>.world.json`, what the game loads, and a file a
/// cell — with `assets/streaming/` listed in the project's pubspec.
abstract final class StreamingBuilder {
  /// Builds [scene] from [world] (its top-level entities in [rootOrder]),
  /// encoding through [codec] (the world's definitions by default), placing
  /// by [spatial] (the 3-D renderer's;
  /// roots' positions alone without it), into [projectRoot]. [header] is
  /// what the scene file holds besides its entities (its name and mode).
  /// The old cells of [scene] go first.
  static Future<StreamingCut> build({
    required World world,
    SceneCodec? codec,
    required String scene,
    required String projectRoot,
    Map<String, dynamic> header = const {},
    List<EntityId>? rootOrder,
    AabbTreeSpatialIndex? spatial,
    StreamingRules rules = const StreamingRules(),
  }) async {
    // Cells keep true coordinates; Save writes the world's.
    final origin = world.floatingOrigin.offset;
    if (origin.x != 0 || origin.y != 0 || origin.z != 0) {
      throw StateError('Build streaming with the level where it truly is: its origin has shifted by $origin.');
    }
    final scenes = codec ?? SceneCodec(world.context.definitions, prefabs: (path) => world.context.prefabLibrary.loaded(path));
    final groups = StreamingBuilder.groupsOf(world, scenes, rootOrder: rootOrder, spatial: spatial);
    final cut = StreamingBuild.cut(
      scene: scene,
      header: {...header, 'name': header['name'] ?? scene},
      groups: groups,
      codecs: scenes.definitions,
      rules: rules,
    );
    await write(cut, scene: scene, projectRoot: projectRoot);
    return cut;
  }

  /// [world]'s top-level hierarchies, each encoded as Save writes it and
  /// placed.
  static List<StreamingGroup> groupsOf(
    World world,
    SceneCodec codec, {
    List<EntityId>? rootOrder,
    AabbTreeSpatialIndex? spatial,
  }) {
    final ordered = SceneCodec.inTreeOrder(world.entities.where((e) => e.isAlive).toList(), rootOrder: rootOrder);
    final groups = <StreamingGroup>[];
    var start = 0;
    for (var i = 1; i <= ordered.length; i++) {
      if (i < ordered.length && ordered[i].getComponent<ParentComponent>()?.parentId != null) continue;
      final tree = ordered.sublist(start, i);
      start = i;
      if (tree.isEmpty) continue;
      final box = Aabb3()..setEmpty();
      if (spatial != null) {
        for (final e in tree) {
          final b = spatial.boundsOf(e);
          if (b != null && !b.isEmpty) box.addBox(b);
        }
      }
      final root = tree.first.getComponent<TransformComponent>()?.position;
      groups.add(
        StreamingGroup(
          codec.encodeEntities(tree, rootOrder: [tree.first.id]),
          bounds: box.isEmpty ? null : box,
          position: root == null ? null : Vector3.copy(root),
        ),
      );
    }
    return groups;
  }

  /// Writes [cut] into [projectRoot] (the old cells of [scene] removed
  /// first) and lists its folder in the pubspec.
  static Future<void> write(StreamingCut cut, {required String scene, required String projectRoot}) async {
    final folder = Directory('$projectRoot/${StreamingBuild.directory}');
    await folder.create(recursive: true);
    bool isCell(File f) {
      final name = f.uri.pathSegments.last;
      return name.startsWith('$scene.') && name.endsWith('.cell.json');
    }

    await _sideBySide(folder.listSync().whereType<File>().where(isCell), (f) => f.delete());
    const pretty = JsonEncoder.withIndent('  ');
    await File('$projectRoot/${StreamingBuild.worldPathFor(scene)}').writeAsString(pretty.convert(cut.world), flush: true);
    // Cells compact: they are read while the game runs.
    await _sideBySide(
      cut.cells.entries,
      (cell) => File('$projectRoot/${cell.key}').writeAsString(jsonEncode(cell.value), flush: true),
    );
    await PubspecAssets.ensure(projectRoot, '${StreamingBuild.directory}/');
  }

  /// [work] on each of [items], some dozens at a time: an editor draws the
  /// level meanwhile, and each wait for the disk is a wait for its next
  /// frame, minutes for a big level's cells one after another.
  static Future<void> _sideBySide<T>(Iterable<T> items, Future<Object?> Function(T item) work) async {
    const most = 64;
    final batch = <Future<Object?>>[];
    for (final item in items) {
      batch.add(work(item));
      if (batch.length < most) continue;
      await Future.wait(batch);
      batch.clear();
    }
    await Future.wait(batch);
  }
}
