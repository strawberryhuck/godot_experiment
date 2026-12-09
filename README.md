# Heightwalk World
Godot 4 project. Import project.godot and press F5. WASD/arrows, Shift run, Space jump, R reset.

## Bitmap map
Edit maps/world.png in a pixel editor. Each pixel is one 32x32 world tile. Use exact RGB, no antialiasing, no alpha. Black is water/void. PNG import should remain lossless. White marks spawn (first white pixel); it is also land.

| RGB | Tile | Support heights |
|---|---|---|
| #000000 | Ocean | none |
| #52785c | Land | 0 |
| #88aa79 | Platform | 0,64 |
| #d0c49a | Tower | 0,64,128 |
| #b58b58 | Bridge | 64 |
| #d9a76a | High bridge | 64,128 |
| #709c9b | Deck | 64 |
| #ffffff | Spawn | 0 |

Five islands with different combinations of structures. Bridges are one-way surfaces: jump onto them from land, fall into water if you miss. Water resets the player after falling. Map is 100x64 pixels (3200x2048 world units).

## Camera and sky
Root inspector exposes map_path, camera_zoom (1.5), follow_rate, horizon_y, sky colors and movement physics. The horizon is screen-fixed, not a world north boundary; world north is y=0. Ocean waves scroll in two layers with camera motion and time. Sky mountains scroll horizontally at 0.15 and 0.40. World drawing is masked above the horizon.

## Sprite
Place art/player.png (192x512, 4 columns of 48x64, 8 rows S SW W NW N NE E SE). Placeholder otherwise.

## Limitations
Point support and one-way platforms remain; elevation-layer occlusion is preliminary, not full wall collision or per-object depth sorting. Runtime validation is pending.

## Milestone 1 testing
Open tests/movement_test.tscn and press F6 for a deterministic two-island course with a bridge and tower. F5 still launches the original bitmap world. Diagonal movement preserves the half-cell grid and uses constant Euclidean speed. Animation advances one frame per 14 world units traveled, freezes in air, and uses frame zero at idle. Run from the project directory:

```sh
godot --headless --path . --editor --import
godot --headless --path . --script tests/test_elevation.gd
```
