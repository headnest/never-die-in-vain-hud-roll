# Never Die in Vain - HUD Roll-Stabilized Pitch Ladder Mod

> **Code Mod Notice**: This mod contains GDScript source code loaded via Godot's `override.cfg` `[autoload]` mechanism (flagged as `CODE MOD` by NDIV). It does **not** modify `.pck` archives, bypass `mods/` checks, access external files, or use the network.

## What It Does
Targets *Never Die in Vain* `0.8.x-alpha` (Godot 4.7.2) in **LORE** HUD style. **STANDARD** and **RING SIGHT** HUD styles, as well as the game's original center reticle, ring, rangefinder, and hit indicators, are left untouched.

- **Roll-Stabilized LORE Pitch Ladder**: Draws a roll-rotated pitch ladder (`+10`..`+80` solid rungs, `0` horizon bars, `-10`..`-80` dashed rungs) with dark outlines, matched to the active screen camera FOV (`pilot_cam.fov` in 1st-person, `zoom.cam.fov` in full-screen optical zoom) and circularly culled around the center reticle ring.
- *(Optional `x_gun` branch)*: Adds an F-16 DGFT / Gripen-inspired Attitude Awareness Arc, dotless `X` gun reticle with `◇` target/assist symbology, km rangefinder, and inner `○` hit indicator.

## Files
- `hud_roll.gd`: Autoload watcher that attaches `hud_roll_sub.gd` to `Main.hud` on each sortie while preserving all existing HUD state variables.
- `hud_roll_sub.gd`: Subclass of `res://scripts/hud.gd` implementing the roll-stabilized LORE pitch ladder and circular culling.

## Installation
1. Copy `hud_roll.gd` and `hud_roll_sub.gd` into the game folder next to `NDIV.exe`.
2. Add the following lines to `override.cfg` in the same folder (keep existing `[rendering]` / `[ndiv]` entries intact):
   ```ini
   [autoload]

   HudRoll="*res://hud_roll.gd"
   ```
3. To disable or uninstall, remove the `HudRoll=...` line from `override.cfg` and delete the two `.gd` files.
