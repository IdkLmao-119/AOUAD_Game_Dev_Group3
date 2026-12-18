# All of Us Are Dead: School Escape

A 2D survival action-platformer built in **Godot 4.6** (`Mobile` renderer) spanning **3 Acts, 9 Chapters (`Ch.1`–`Ch.9`), 12 Main Quests, 9 Side Quests, 4 Playable Classes, Crafting Workbenches, Multi-Wave Lockdowns, and Safe-Room Checkpoints**.

## Playable Classes
- **Lee Su-hyeok (Brawler)**: 120 HP, 12 DMG, 80 Stamina — *Iron Grip* (2x weapon durability)
- **Nam On-jo (Medic)**: 90 HP, 7 DMG, 100 Stamina — *Field Dressing* (2x pickup healing, +35% crafted medkits)
- **Lee Cheong-san (Scavenger)**: 100 HP, 9 DMG, 90 Stamina — *Scrap Sense* (+3 Scrap per crate)
- **Choi Nam-ra (Halfbie)**: 105 HP, 11 DMG, 95 Stamina — *Halfbie Blood* (50% less Hambie Serum infection)

## Controls
| Action | Keyboard | Gamepad |
|---|---|---|
| Move | `A` / `D` or `Left` / `Right` | Left Stick / D-Pad Left-Right |
| Jump / Wall-Jump / Double Jump | `Space` / `W` / `Up` | `A` |
| Melee Attack | `J` / `Z` / `Enter` | `X` |
| Heavy Break (Ch.7+) | `U` / `V` | `RB` |
| Dodge Roll | `Shift` / `K` / `C` | `B` |
| Parry | `L` / `X` | `LB` |
| Interact / Doors / Bench / Lure | `E` / `F` | `Y` |
| Use Medkit / Throw Noise Lure | `1` / `2` | `D-Pad Up` / `D-Pad Down` |
| Quest Log / Fast Travel | `Q` / `Tab` / `M` | `L-Stick Press` / `R-Stick Press` |
| Mentor Hint / Pause | `H` / `Esc` | `Back` / `Start` |

## Running the Game
1. Open the repository in **Godot 4.6+** (`project.godot`).
2. Press **F5** to launch `MainMenu.tscn`.

## Running Automated Tests
Run all 5 test suites (Unit, Integration, Full QA Headless, Full QA Windowed, and Live Scene-Transition Flow) from the repo root:
```powershell
& .\tests\run_all.ps1
```
Pass `-GodotPath "C:\path\to\Godot_v4.6.2-stable_win64_console.exe"` if Godot is installed elsewhere.

## Exporting for Windows
A preconfigured **Windows Desktop** preset is provided in `export_presets.cfg` (including `*.txt` story scripts) targeting `build/AllOfUsAreDeadSchoolEscape.exe`.
