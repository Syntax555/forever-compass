# Forever Compass

A transparent exploration ribbon and an independently movable navigation arrow for World of Warcraft: Forever. **0.3.3-alpha** targets interface 16001.

## Installation

Open the newest version on [GitHub Releases](https://github.com/Syntax555/forever-compass/releases) and download the `ForeverCompass-v…zip` installation package under **Assets**. Extract its **ForeverCompass** directory into:

    World of Warcraft/_forever_/Interface/AddOns/ForeverCompass/

The TOC file must be directly inside that folder. Restart WoW or reload the UI if the addon is already installed. Enable Forever Compass on the character selection AddOns screen. The ribbon and native waypoint arrow work on their own. Installed navigation sources are detected automatically.

## Try it

- /fc demo — preview the ribbon and native arrow. The preview pauses live source reads.
- /fc unlock — drag either display; /fc lock — make both click-through again.
- /fc arrowattach — place the arrow below the ribbon again after moving it separately.
- /fc status — show source status, markers in range, and how many fit the current view of the ribbon.
- /fc source Questie off (or on) — toggle a source without changing its settings.
- /fc source HBD off — disable shared minimap reading.
- /fc source PathLab off — disable PathLab route display. ShortestPathForever, Polestar and Blizzard have independent switches.
- /fc explore — toggle nearby marker display. Use /fc explore on or /fc explore off to set it explicitly.
- /fc arrow — toggle the arrow.
- /fc units m or /fc units yd — switch displayed distances between metres and yards.
- /fc radius 250 — exploration range in yards (25–1000).
- /fc width 360 — ribbon width (240–600).
- /fc scale 1 — UI scale (0.6–1.8).
- /fc iconsize 100 — exploration icon scale (50–150 percent).
- /fc background 0 — transparent ribbon, the default. Choose a value from 1 to 100 for the optional dark backdrop.
- /fc off / /fc on — disable/enable the display; /fc reset — reset settings.

## Current implementation

The compass uses the icon references supplied by source add-ons or the Blizzard UI. It reuses their original crop, color and opacity where available. Nearby icons grow as you approach and fade at the range limit. The current route gets its space first. Pins that overlap share the available screen space and the chosen icon keeps its own coordinates.

Face a named marker near the center of the ribbon to see its source name and distance. When the source supplies normalized coordinates, the compass also shows its map position. Questie names and points come from the pins it already chose to place. A point may be a known spawn, an objective, an NPC service or an entrance. Questie's data gives no live position for a moving mob. Markers assigned to a different known floor are omitted.

The first active navigation source wins in this order: **Shortest Path Forever, PathLab, Polestar, native waypoint**. Shortest Path Forever supplies the actual guidance point. PathLab supplies the next point and can report the remaining length of its current leg. Polestar supplies a current leg stop or its published destination. Each source controls its own route, and the compass reads it while the world map is closed.

| Integration | Coverage |
| --- | --- |
| Questie and QuestieDB | Currently visible Questie minimap pins, including name and original point when exported by the pin. Questie applies the quest, phase and category filters. |
| HandyNotes, RareScanner, GatherLite, TomTom | Visible shared HereBeDragons-Pins markers, including original main art. Coverage follows the minimap zoom and source visibility. |
| OpenMap | Experimental saved pins reader for the audited world-map module layout. Obeys its enabled and pin visibility settings. |
| Shortest Path Forever, PathLab, Polestar Guides, Blizzard | Optional navigation sources and native user waypoint. |
| OpenMap Minimap | Native mode uses visible HBD pins. In the audited 0.1.14.5 custom layout, visible Questie copies retain their source coordinates and original art. |
| Forever Nodes, OpenMap Tweaks, DungeonJournal, HiddenMaps, GatherMate2 | Pending a filtered, precise provider for the closed-world-map case. |

Visual updates run up to 60 times a second during movement, with a short easing on turns. Source refreshes keep their quarter-second interval. When the display settles, the per-frame update detaches and unchanged snapshots skip repainting. A steady heading reuses the compass scale. Pooled marker textures retain their original artwork until the source changes it. Disabling the compass cancels the ticker.

## Provider API (v1, experimental)

Call after Forever Compass has loaded:

    ForeverCompassAPI.RegisterProvider("Example", function(context, emit)
        -- Only emit markers allowed by this addon's existing filters.
        -- Coordinates: UnitPosition-style world x/y in yards.
        local node = GetMyFilteredNodeNearPlayer(context) -- Your own source function.
        if not node then return end
        emit({id=node.id, map=node.worldInstance, x=node.worldX, y=node.worldY,
              texture=node.iconFile, alpha=node.alpha, title=node.name})
        return "ready"
    end)

Use ForeverCompassAPI.UnregisterProvider("Example") when removing a provider. The context includes `x`, `y`, `map` (world instance ID) and `facing`. A marker needs a world `map/x/y` and an original `atlas` or `texture`. Add a stable `id`, a `title`, and optionally `uiMapID/mapX/mapY` with 0–1 fractions, crop `coords` (four or eight values), `r/g/b` and `alpha`. An explicit `dedupeKey` can link identical markers from multiple sources. Use `ForeverCompassAPI.InvalidateProvider(owner)` after a source filter changes. Provider calls are synchronous and isolated. Supply already-filtered output and keep ownership of your add-on's frames and settings.

## Development

- `Providers.lua`, `OpenMapMinimap.lua` and `MapSources.lua` read filtered source markers. `Markers.lua` validates, deduplicates and ranks them.
- `NavigationSources.lua` adapts each route engine. `Navigation.lua` chooses the current guidance point.
- `Runtime.lua` handles events and refresh timing. `Display.lua` positions the ribbon, arrow and reused textures. `Settings.lua` handles presentation and source switches.
- Run `lua5.1 tests/smoke.lua` for the regression suite and `python3 tools/package.py` to build the installable ZIP and SHA-256 checksum. Version tags publish both files as release assets.

## References

- [Forever addon developer guide](https://wowforeverguides.com/addons/developers)
- [PathLab public API](https://www.curseforge.com/wow/addons/pathlab-precision-pathfinding)
- [Shortest Path Forever exploration issue](https://github.com/cjber/shortest-path-forever/issues/1478)
- [HereBeDragons-Pins registry reference](https://github.com/Nevcairiel/HereBeDragons/blob/90a7b2d8c065010dfb866e2b6bd56f5bc930029b/HereBeDragons-Pins-2.0.lua)
- [Questie private HBD reference](https://github.com/Questie/Questie/blob/d62ad02350221a94aa748285a8141340513e0cf0/Libs/HereBeDragons/HereBeDragons-Pins-2.0.lua)

Original implementation; no third-party code or database vendored. License selection deferred to repository owner.

## Client test checklist

1. Enable Lua errors, enable the addon, and reload. Test demo mode, both movable frames and `/fc arrowattach`.
2. Start a PathLab route that turns around a wall. Check turns in both directions, the next-point distance and the remaining leg distance. Clear the route and check that the arrow hides or switches to a separately set native waypoint.
3. Test a PathLab jump, drop or lift, a transport and a loading screen. Check that the arrow shows the current cue and clears the previous one.
4. With the world map closed and `/fc explore on`, face a nearby Questie icon. Check its icon, NPC name and coordinates. Try native Minimap and OpenMap MiniMap's custom view, including with a route pointing toward the quest pin. Toggle its visibility in Questie. Check a HandyNotes pin and an OpenMap saved pin.
5. Test a dense gathering zone, map changes, combat restrictions, and other addons missing. Report BugSack errors and client version with reproductions.
