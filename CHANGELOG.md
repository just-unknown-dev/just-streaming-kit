# Changelog

## 0.1.1-beta.1

### Changed

- Build Streaming writes a level's cells side by side. One after another, each wait for the disk was a wait for the next frame the editor drew: a 4 km city of 1,215 cells took four and a half minutes, nearly all of it waiting.

## 0.1.0-beta.1

### Added

- `StreamingBuilder` (`package:just_streaming_kit/editor.dart`): builds the open level for streaming — each top-level hierarchy encoded as Save writes it, placed by what the renderer draws for it, cut by the engine's `StreamingBuild.cut`, written to `assets/streaming/` (the always-loaded part and a file a cell) with the folder listed in the project's pubspec (`PubspecAssets`).
- `StreamingBuilder` refuses to build a level whose world's origin has shifted (a level is built where it truly is).
- `StreamingModule`: Build Streaming on the Level Designer's status bar and on a World Streaming card (how many cells, how many loaded), and the stats overlay while the game plays.
- `StreamingStatsLayer`: cells loaded, being read, made and removed; entities made and removed; the streaming work a frame.
- `StreamingKit.tune`: model memory budget (a phone 256 MB, elsewhere 1 GB) and texture mip streaming (maps from 128 pixels, big levels within 128 MB on a phone, 512 MB elsewhere).
