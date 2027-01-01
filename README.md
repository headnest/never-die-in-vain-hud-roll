# Never Die in Vain - HUD Roll & Attitude Awareness Arc Mod

> **Code Mod Notice**: This mod contains GDScript source code loaded via Godot's `override.cfg` `[autoload]` mechanism (flagged as `CODE MOD` by NDIV). It does **not** modify `.pck` archives, bypass `mods/` checks, access external files, or use the network.

## What It Does
Targets *Never Die in Vain* `0.8.0-alpha` (Godot 4.7.2) in **LORE** (and **RING SIGHT**) HUD styles. **STANDARD** HUD is left untouched.

- **Roll-Stabilized LORE Pitch Ladder**: Draws a roll-rotated pitch ladder (`+10`..`+80` solid rungs, `0` horizon bars, `-10`..`-80` dashed rungs) matched to the active screen camera FOV (`pilot_cam.fov` in 1st-person) with circular culling around the reticle/awareness arc.
- **Attitude Awareness Arc (F-16 DGFT / Gripen-inspired)**:
  - Driven by view pitch (`0°` = 180° lower semicircle, `+90°` = 0°, `-90°` = 360° full circle) and TSF hull roll (`p.render_basis()`).
  - Outward end-cap ticks aligned with fixed horizontal 9/3 o'clock reference ticks, fixed 6 o'clock outward chevron, and roll-following arc-center inward chevron.
  - Preserves the game's original center gun reticle, BETA target-assist highlight, and rangefinder readout.

## Files
- `hud_roll.gd`: Autoload watcher that attaches `hud_roll_sub.gd` to `Main.hud` on each sortie while preserving all existing HUD state variables.
- `hud_roll_sub.gd`: Subclass of `res://scripts/hud.gd` implementing the pitch ladder, circular culling, and attitude awareness arc.

## Installation
1. Copy `hud_roll.gd` and `hud_roll_sub.gd` into the game folder next to `NDIV.exe`.
2. Add the following lines to `override.cfg` in the same folder (keep existing `[rendering]` / `[ndiv]` entries intact):
   ```ini
   [autoload]

   HudRoll="*res://hud_roll.gd"
   ```
3. To disable or uninstall, remove the `HudRoll=...` line from `override.cfg` and delete the two `.gd` files.
