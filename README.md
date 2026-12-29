# APEXLINE — Pinewood Ring (Godot 4.3 Racing Game)

High-graphics Forza-style circuit racing game built in **Godot Engine 4.3+** featuring your **Red McLaren 765LT**, 5 AI rival supercars (**Ferrari 488 GT3**, **Porsche 911 GT3**, **Lamborghini Huracán**), the full **5.88 km Monza 1998 GP circuit**, procedural **orange-roofed Grandstands**, **Start/Finish Gantry Arch with 5 live starting lights**, **Bonus Garage Showroom**, and **Laptop + Mobile Touch controls**!

## Project Contents
- `scenes/MainMenu.tscn` — Live 3D showcase main menu (`APEXLINE` / `PINEWOOD RING`, Red McLaren hero, `RACE / GARAGE / SETTINGS / CONTROLS / QUIT`)
- `scenes/RaceWorld.tscn` — Full 6-car Monza GP race with 3-2-1-GO starting gantry light animation, Forza-style arcade-sim physics, tire smoke, V8 procedural engine audio, raised Minimap, circular Tachometer/Speedometer, Leaderboard, and Mobile Touch controls
- `scenes/GarageShowroom.tscn` — Interactive Showroom using `garage_showroom.glb` with live paint switcher
- `assets/models/` — Cleaned, Godot-4-ready `.glb` files (Monza track decompressed from `EXT_meshopt_compression` and Pine Trees converted to metallic-roughness PBR so zero import errors occur!)
- `data/track_waypoints.json` — 180 exact racing-line waypoints around the Monza GP circuit

## How to Open & Play (PC / Laptop)
1. Install **Godot Engine 4.3** (or newer) from https://godotengine.org/download
2. Open Godot → click **Import** → select `project.godot` inside this folder.
3. Wait 15–30 seconds on the first open while Godot imports the `.glb` models & textures.
4. Press **F5** (Play) to launch **APEXLINE**!

### Laptop / Keyboard Controls
| Key | Action |
|---|---|
| `W` / `Up Arrow` | Accelerate |
| `S` / `Down Arrow` | Brake / Reverse |
| `A` / `D` or `Left` / `Right` | Steer |
| `Space` | Handbrake / Drift |
| `Left Shift` | Nitro Boost |
| `C` | Switch Camera (4 angles: Close Hero, Tight Chase, Hood, Bumper) |
| `Mouse Drag / Wheel` | Move Camera 360° Around Car & Zoom In/Out |
| `V` | Recenter Camera Behind Car |
| `R` | Reset Car to Track |
| `Esc` | Pause Menu |

## Android Mobile Export & Touch Controls
- **Touch Controls** are built in and automatically appear on Android/touch screens!
- To test mobile controls on Laptop: go to **Settings → MOBILE TOUCH: ALWAYS ON** (or click `TOUCH: AUTO` at the bottom-right of the Main Menu).
- Minimap is positioned higher on the left side right above the `<` `>` steering buttons so nothing overlaps.
- To export an APK: in Godot open **Project → Export → Add → Android** and use the **Mobile** renderer (already configured with ETC2/ASTC texture compression).