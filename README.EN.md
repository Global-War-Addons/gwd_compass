Русский: [README.md](README.md)

# gwd_compass — Tactical Compass

A GlobalWar addon: a compass tape at the top of the screen. The directions (N, NE, E, SE, S, SW, W, NW) and the marks move when the camera turns. Settings — the tab "Tactical compass".

Idea: Tactical Compass (ModDB, Anomaly). No code was taken, this is a clean implementation.

## Features

- **Marks on the tape:** task targets, stashes, own marks (the addon `gwd_waypoints`), icons of unique NPCs (trader, barman, mechanic, medic, guide, leader, quest NPC - as on the PDA map), by an option small NPC relation triangles (green friend, yellow neutral, red enemy) and grey ones on bodies (off by default).
- **Distance:** the mark in the middle of the tape (±4°) shows its exact distance under the tape.
- **Fade by distance:** the farther, the more transparent. The range by kind: tasks 800 m, stashes 150 m (options), own marks 2000 m, unique NPCs 300 m, relation 120 m, bodies 60 m (`configs/gwd_compass/spots.ltx`).
- **Edge arrow:** a mark more than 90° from the view sticks to the edge of the tape as an arrow.
- **Hiding:** in the inventory, the PDA and dialogs (option) and when the HUD is off (`hud_draw`).
- The tape shows 180° (90° each side of the camera direction). The azimuth is taken from `device().cam_dir`, `game.world2ui` is not needed.

## Options (the tab "Tactical compass", order 995)

Show the compass, hide in windows, the distance of the middle mark, fade by distance, edge arrows, task / stash / own marks, unique NPCs (on), NPC relation marks (off), bodies (off), vertical position (64, not above 56: under the wave text) and width (700) in UI points of 1024x768, the task / stash range (800 / 150 m).

## How it works

- `addons.register_hud_widget`: the windows of the tape are created once per level (`create`), `visible()` and `update()` are called every 40 ms. `update` makes no tables or strings: a position, a colour and a text are set only when they changed.
- The list of marks (`gwd_compass_sources.rebuild`) is rebuilt once per second and at the next update after the events `map_spot_on_added` / `map_spot_on_removed` (the engine sends them on the next logic frame). The tape shows up to 32 nearest marks.
- The sources and the white list of the spot types — `configs/gwd_compass/spots.ltx` (categories `task`, `treasure`, `player`, the roles of unique NPCs `trader` ... `quest_npc`, the relations `friend` / `neutral` / `enemy`, `deadbody`: spot types, shape or texture, colour, size, range, option key; one mark per object - the first category of the list wins). A map spot of another type is not shown.
- The north of the compass is the +Z axis of the level. If the directions do not match the PDA map, fix `north_offset_deg` in `spots.ltx`.

## Reduced mode on the old engine

The full set of marks is given by `level.map_spots([type])` (and the event `map_spot_on_added`) — only in the new engine build. Without `level.map_spots` the addon works but shows less:

| Source | New engine | Old engine |
|---|---|---|
| Base tasks (`task_manager`) and addon tasks (`addons.tasks`) | all task map spots by the white list | the target of a taken native task; the turn-in point of an addon task in the status "ready" (the task registry gives no other targets) |
| Stashes | all `treasure` spots | boxes with the `treasure` spot within the range (online only) |
| Own marks | the `gwd_waypoint_*` spots (or the export `gwd_waypoints_core.each`) | the export `gwd_waypoints_core.each` (when the addon is loaded) |
| Unique NPCs, NPC relation marks, bodies | by an option | none |
| Events `map_spot_on_added` | change the list at the next update (the event comes on the next logic frame) | never come, the list is refreshed every second |

## Textures (temporary)

Drawn by a script (Pillow), no artist: `gamedata/textures/ui/ui_gwd_compass_bar.dds` (the tape: a bottom line and a light shade, uncompressed), `ui_gwd_compass_mark_diamond / mark_ring / mark_flag.dds` (task / stash / own marks), `ui_gwd_compass_arrow_l / arrow_r.dds` (edge arrows), `ui_gwd_compass_center.dds` (the middle pointer). DXT5. Replace them with your own files of the same names.

## Test plan

1. Enable the addon, enter a level: the tape with the direction letters is at the top; it moves smoothly when the camera turns.
2. Take a task with a map mark: a yellow diamond on the tape; it moves smoothly, the distance is shown under the middle, it decreases while approaching.
3. A mark behind you: an arrow at the edge of the tape.
4. A stash marked on the map within 150 m: an orange ring.
5. Place an own mark (`gwd_waypoints`): a cyan flag.
6. Open the inventory / PDA / a dialog — the tape is hidden; turn the HUD off (`hud_draw off`) — hidden.
7. Come to a trader or a mechanic of your faction: the tape shows the PDA icon. Turn on "NPC relation marks" (new engine): small triangles - green friends, yellow neutrals, red enemies; "Bodies" - grey.
8. Change the position and the width in the options: the tape re-lays out on the fly.
9. `addons.hud_widgets()` shows no `failed`; no FPS drop with 30+ marks.
10. Save / load, change the level — no duplicates, the marks are rebuilt.
11. `addon_reload gwd_compass` — no duplicated window or subscriptions.
