# just_streaming_kit

Streaming for `just_game_engine`'s big 3-D levels: the editor's **Build Streaming** cuts a level into an always-loaded part and cells the game loads around the player, a few milliseconds a frame; a stats overlay shows what is loaded; `StreamingKit.tune` sets memory budgets for the platform.

The engine streams on its own (`WorldStreamingSystem`, one of its default systems): cells of a built level, sub-levels in `StreamingVolumeComponent`s, models kept within a memory budget, and texture mip levels read as they are needed. This kit builds levels and tunes the engine.

## In the editor

```dart
// lib/editor/editor_wiring.dart
import 'package:just_streaming_kit/editor.dart';
...
modules: [..., StreamingModule()],
```

- **Build Streaming** — on the Level Designer's status bar (Streaming), or on a World Streaming card: the open scene is written as `assets/streaming/<scene>.world.json` (what the game loads) and a file a cell, and `assets/streaming/` is listed in the project's `pubspec.yaml`. Each top-level hierarchy goes whole to the cell its middle is in: small things (under 8 m) in 64 m cells loaded within 160 m, big ones in 256 m cells loaded within 640 m. Cameras, the sun, the sky, characters, vehicles, bodies that move, streaming sources and volumes, the HLOD — and anything wider than two cells (a ground, a terrain) — stay always loaded.
- A `StreamingComponent` on an entity says otherwise: always loaded, streamed whatever it is, which grid it goes in, and **Keep changes** (`persist`): what the game does to it — moved, broken, destroyed — is kept while its cell is unloaded.
- A `WorldStreamingComponent` in the scene sets the grids (cell sizes, load and unload ranges) and the frame budget; the build fills in its cells.
- A `StreamingVolumeComponent` makes a box that loads a scene of its own (a building's inside, a cave, a hand-made piece of the level) while the player is in it, placed where it was made or as the volume is.
- Build HLOD first (just_lod_kit): cells not loaded are drawn by their HLOD proxies.

## In the game

```dart
await engine.initialize();
StreamingKit.tune(engine);             // memory budgets for the platform, mip streaming on
StreamingStatsLayer.install(engine);   // what is loaded, shown with StreamingStatsLayer.visible
await SceneLoader.loadAsset(engine.world, StreamingBuild.worldPathFor('level_01'));
engine.start();
// behind a loading screen: the cells around the start, made without the frame budget
await WorldStreamingSystem.of(engine.world)!.store.loadAround(playerStart, fast: true);
```

Put a `StreamingSourceComponent` on the player (or on anything the world must be there for); with none, the camera is the source. Save `store.toJson()` with a saved game to keep what persists between sessions, and `store.restore(json)` it before the level loads.

## What it costs

On a 2 km level of 6,400 of the racing game's Kenney models, its HLOD baked (Windows; the camera flown across at 40 m/s): with the whole level loaded, frames took 41.5 ms on average (p99 56.4 ms) with 6,405 entities in the world; streamed, 29.5 ms (p99 41.3 ms) with at most 249 entities and 36 of its 1,010 cells loaded at once, the streaming work 0.38 ms a frame at the 99th percentile (1.23 ms at most, within its 2 ms budget). Waiting for the start to load (a loading screen) took 385 ms. The frames looked the same: HLOD proxies stand in for cells not loaded.

## Licence

BSD 3-clause.
