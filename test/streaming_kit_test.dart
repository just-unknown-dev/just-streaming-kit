// Build Streaming, end to end on the null GPU: a level of shapes over a
// kilometre, its sun and camera, built from the live world (each hierarchy
// placed by what the renderer draws for it), written beside the project's
// assets with the folder listed in its pubspec; then a fresh game loads
// the always-loaded part and streams the cells as the camera moves.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_editor_core/just_editor_core.dart' show SceneCodec;
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';
import 'package:just_graphics_engine/just_graphics_engine.dart' show NullGpuDevice, rendererNullShaders;
import 'package:just_streaming_kit/editor.dart';
import 'package:just_streaming_kit/just_streaming_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the pubspec lists the folder', () {
    test('after the other assets', () {
      const before = 'name: g\nflutter:\n  uses-material-design: true\n  assets:\n    - assets/scenes/\n    - assets/models/\n\n# end\n';
      final after = PubspecAssets.withFolder(before, 'assets/streaming/');
      expect(after, contains('    - assets/models/\n    - assets/streaming/\n'));
      expect(PubspecAssets.withFolder(after, 'assets/streaming/'), after, reason: 'listed once');
    });
    test('with an assets list made for it', () {
      final after = PubspecAssets.withFolder('name: g\nflutter:\n  uses-material-design: true\n', 'assets/streaming');
      expect(after, contains('flutter:\n  assets:\n    - assets/streaming/\n  uses-material-design: true'));
    });
    test('written as a path entry already', () {
      const text = 'flutter:\n  assets:\n    - path: assets/streaming/\n';
      expect(PubspecAssets.withFolder(text, 'assets/streaming/'), text);
    });
  });

  test('built from the live world, then streamed in a fresh game', () async {
    final root = Directory.systemTemp.createTempSync('streaming_kit');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: g\nflutter:\n  assets:\n    - assets/scenes/\n');

    Future<(Engine, Graphics3D)> start() async {
      final g = Graphics3D(device: NullGpuDevice(shaders: rendererNullShaders));
      final e = Engine(config: EngineConfig(services: [g]));
      await e.initialize();
      return (e, g);
    }

    // The level: a sun, a camera, a pillar every 40 m along x over 1 km
    // with a ball on top of it, a hall 30 m across at 500.
    final (editor, graphics) = await start();
    final world = editor.world;
    world.createEntityWithComponents([
      TransformComponent(),
      Light3DComponent(kind: Light3DKind.directional),
    ], name: 'Sun');
    world.createEntityWithComponents([TransformComponent(), VirtualCameraComponent()], name: 'Camera');
    for (var i = 0; i < 26; i++) {
      final pillar = world.createEntityWithComponents([
        TransformComponent(position: Vector3(i * 40.0, -2, 0)),
        Cube3DComponent(width: 1, height: 4, depth: 1, color: const Color(0xFF90A4AE)),
      ], name: 'Pillar $i');
      final ball = world.createEntityWithComponents([
        TransformComponent(position: Vector3(i * 40.0, -4.5, 0)),
        Sphere3DComponent(radius: 0.5, color: const Color(0xFF66BB6A)),
        ParentComponent(parentId: pillar.id),
      ], name: 'Ball $i');
      pillar.addComponent(ChildrenComponent()..addChild(ball.id));
    }
    world.createEntityWithComponents([
      TransformComponent(position: Vector3(500, -5, 40)),
      Cube3DComponent(width: 30, height: 10, depth: 20, color: const Color(0xFF8D6E63)),
    ], name: 'Hall');
    world.transformHierarchy.propagate();

    // drawn once, so the renderer knows what each draws
    final view = FrameView()
      ..viewportSize = const Size(640, 360)
      ..isPlanar = false;
    view.projection.setPerspectiveYDown(math.pi / 3, 16 / 9, 0.1, 5000);
    view.viewProjection.setProduct(view.projection, view.view);
    graphics.sceneRenderer.update(view);
    final recorder = ui.PictureRecorder();
    graphics.sceneRenderer.render(ui.Canvas(recorder), view);
    recorder.endRecording();
    await graphics.sceneRenderer.lastFrame;

    final codec = SceneCodec(world.context.definitions);
    final cut = await StreamingBuilder.build(
      world: world,
      codec: codec,
      scene: 'plain',
      projectRoot: root.path,
      header: const {'name': 'plain', 'mode': '3d'},
      spatial: graphics.sceneRenderer.spatial,
    );
    // ignore: avoid_print
    print('BUILT $cut');
    expect(File('${root.path}/${StreamingBuild.worldPathFor('plain')}').existsSync(), isTrue);
    expect(File('${root.path}/pubspec.yaml').readAsStringSync(), contains('- assets/streaming/'));
    final hall = cut.info.singleWhere((c) => c.layer == 1);
    expect(hall.bounds.max.x - hall.bounds.min.x, closeTo(30, 0.01), reason: 'placed by what it draws');
    expect(cut.info.where((c) => c.layer == 0).length, greaterThanOrEqualTo(15));
    final pillarCell = cut.cells.values.firstWhere((f) => (f['entities'] as List).any((e) => e['name'] == 'Pillar 0'));
    expect(pillarCell['groups'], everyElement(2), reason: 'each pillar and its ball together');
    editor.dispose();

    // A fresh game streams it.
    final (game, _) = await start();
    final eye = Vector3.zero();
    game.world.addSystem(
      WorldStreamingSystem(read: (path) => File('${root.path}/$path').readAsString(), camera: () => eye),
    );
    SceneLoader.loadString(
      game.world,
      File('${root.path}/${StreamingBuild.worldPathFor('plain')}').readAsStringSync(),
    );
    bool has(String name) => game.world.findEntityByName(name) != null;
    Future<void> run(int frames) async {
      for (var i = 0; i < frames; i++) {
        game.world.update(1 / 60);
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    }

    await run(30);
    expect(has('Sun') && has('Camera'), isTrue);
    expect(has('Pillar 0') && has('Ball 0'), isTrue);
    expect(has('Pillar 20'), isFalse, reason: '800 m off');
    expect(has('Hall'), isTrue, reason: 'big: in range at 500 m');
    eye.setValues(800, 0, 0);
    await run(60);
    expect(has('Pillar 0'), isFalse);
    expect(has('Pillar 20') && has('Ball 20'), isTrue);
    final ball = game.world.findEntityByName('Ball 20')!;
    expect(ball.getComponent<ParentComponent>()?.parentId, game.world.findEntityByName('Pillar 20')!.id);
    // ignore: avoid_print
    print('STATS\n${StreamingStatsLayer.describe(game.world)}');
    game.dispose();
  });
}
