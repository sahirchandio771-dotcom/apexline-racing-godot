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

## Game Modes
- **RACE** — 6-car Monza GP race (`Red McLaren 765LT` vs 5 AI rivals) with visible solid full-circuit guardrails so cars stay strictly on the asphalt road, 5-light starting gantry countdown, leaderboard, and lap times.
- **OPEN WORLD (Free Roam)** — Instant open driving around Monza park, pit lane, and circuit with no countdown, no AI blocking, live **Zone Name**, and **KM Driven** counter!
- **GARAGE** — Interactive showroom with 360° orbit camera and custom clearcoat paint switcher.

## Android Mobile / AAB Export & Touch Controls
- **BIG Steering Buttons (`◀` `▶`, 148×132 px)** on bottom-left right beneath the raised Minimap.
- **Clean 2-Pedal Layout** on bottom-right: **BIG `GAS` pedal** + **SMALLER `BRAKE` pedal** (no nitro/drift button clutter!).
- To test mobile controls on Laptop: **Settings → MOBILE TOUCH: ALWAYS ON** (or click `TOUCH: AUTO` at the bottom-right of Main Menu).
- To export **Android AAB / APK**: in Godot open **Project → Export → Add → Android** (enable *Use Gradle Build* & *Export Format: AAB* for Google Play). Mobile renderer + ETC2/ASTC texture compression are already configured!