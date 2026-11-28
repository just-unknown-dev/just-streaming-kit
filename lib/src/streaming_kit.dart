import 'package:flutter/foundation.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/just_game_engine_3d.dart';

/// Streaming tuned for the platform a game runs on.
abstract final class StreamingKit {
  /// Whether [platform] is a phone's.
  static bool isPhone(TargetPlatform platform) => platform == TargetPlatform.android || platform == TargetPlatform.iOS;

  /// Tunes [engine]'s 3-D renderer for streaming — call it after
  /// `engine.initialize()`, before the level loads:
  ///
  /// - models nothing draws are let go of past [modelBudgetBytes] (a
  ///   phone 256 MB, elsewhere 1 GB), those unused longest first;
  /// - texture mip streaming on: maps over 128 pixels are uploaded from 128
  ///   down, their big levels read when seen big enough, within
  ///   [textureBudgetBytes] (a phone 128 MB, elsewhere 512 MB).
  ///
  /// [phone] decides which; the platform the app runs on by default.
  static void tune(Engine engine, {bool? phone, int? modelBudgetBytes, int? textureBudgetBytes}) {
    final graphics = engine.graphics3D;
    if (graphics == null || !graphics.isStarted) return;
    final small = phone ?? isPhone(defaultTargetPlatform);
    const mb = 1024 * 1024;
    graphics.models.budgetBytes = modelBudgetBytes ?? (small ? 256 * mb : 1024 * mb);
    graphics.renderer.textureStreaming
      ..enabled = true
      ..startSize = 128
      ..budgetBytes = textureBudgetBytes ?? (small ? 128 * mb : 512 * mb)
      ..loadsAtOnce = small ? 1 : 2;
  }
}
