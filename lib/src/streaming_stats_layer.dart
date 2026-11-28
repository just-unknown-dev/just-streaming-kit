import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:just_game_engine/just_game_engine.dart';

/// What streaming has loaded, over the game: cells loaded, being read,
/// made and removed of all of them, entities made and removed, places
/// waited on, and how long a frame's streaming work took (the last and the
/// longest). Shown while [visible] is on; read four times a second.
class StreamingStatsLayer extends GameLayer {
  const StreamingStatsLayer();

  /// Whether it is shown (one switch for every engine's).
  static final ValueNotifier<bool> visible = ValueNotifier(false);

  /// Registers it on [engine].
  static void install(Engine engine) {
    if (engine.layers.byId('streaming_stats') == null) engine.layers.register(const StreamingStatsLayer());
  }

  /// The lines it shows for [world]: empty when nothing streams.
  static String describe(World world) {
    final c = world.query(const [WorldStreamingComponent]).firstOrNull?.getComponent<WorldStreamingComponent>();
    final s = c?.state;
    if (c == null || s == null) return '';
    int n(StreamingCellStatus status) => s.count(status);
    return [
      'cells ${n(StreamingCellStatus.loaded)} loaded of ${s.cells.length}'
          ' · ${n(StreamingCellStatus.reading)} reading · ${n(StreamingCellStatus.building)} making'
          ' · ${n(StreamingCellStatus.unloading)} going',
      'entities ${s.made} made · ${s.removed} removed · ${s.loads} loads · ${s.unloads} unloads',
      'frame ${s.lastFrameMs.toStringAsFixed(2)} ms · longest ${s.longestFrameMs.toStringAsFixed(2)} ms'
          '${s.pins.isEmpty ? '' : ' · ${s.pins.length} waiting'}',
    ].join('\n');
  }

  @override
  String get id => 'streaming_stats';

  @override
  int get order => 51;

  @override
  GameLayerController createController(Engine engine) => _StatsView(engine);
}

class _StatsView extends GameLayerController {
  _StatsView(this.engine);

  final Engine engine;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: StreamingStatsLayer.visible,
    builder: (context, on, _) => on ? _StatsPanel(engine: engine) : const SizedBox.shrink(),
  );
}

class _StatsPanel extends StatefulWidget {
  const _StatsPanel({required this.engine});

  final Engine engine;

  @override
  State<_StatsPanel> createState() => _StatsPanelState();
}

class _StatsPanelState extends State<_StatsPanel> {
  Timer? _tick;
  String _text = '';

  @override
  void initState() {
    super.initState();
    _read();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _read());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _read() {
    final text = StreamingStatsLayer.describe(widget.engine.world);
    if (text != _text && mounted) setState(() => _text = text);
  }

  @override
  Widget build(BuildContext context) => _text.isEmpty
      ? const SizedBox.shrink()
      : Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12, right: 12),
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xCC07070F),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0x33F2F2F2)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Text(
                    _text,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: Color(0xFFF2F2F2),
                      fontSize: 11,
                      height: 1.45,
                      decoration: TextDecoration.none,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
}
