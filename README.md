# Forever Compass

A minimal exploration ribbon and a gold, independently movable navigation arrow for World of Warcraft: Forever (interface 16001). **0.2.0-alpha.** The Lua tests run outside the game.

## Installation

Download the installable ZIP from [GitHub Releases](https://github.com/Syntax555/forever-compass/releases). Extract its **ForeverCompass** directory into:

    World of Warcraft/_forever_/Interface/AddOns/ForeverCompass/

The TOC file must be directly inside that folder. Restart WoW or reload the UI if the addon is already installed. Enable Forever Compass on the character selection AddOns screen. Install PathLab for routed navigation. The ribbon and native waypoint arrow also work on their own.

## Try it

- /fc demo — toggle a synthetic demo of the compass and arrow.
- /fc unlock — drag either display; /fc lock — make both click-through again.
- /fc arrowattach — place the arrow below the ribbon again after moving it separately.
- /fc status — show available provider status.
- /fc source Questie off (or on) — toggle a source without changing its settings.
- /fc source HBD off — disable shared minimap reading.
- /fc source PathLab off — disable PathLab route display.
- /fc explore — toggle nearby marker display.
- /fc arrow — toggle the arrow.
- /fc units m or /fc units yd — switch the arrow distances between metres and yards.
- /fc radius 250 — exploration range in yards (25–1000).
- /fc width 360 — ribbon width (240–600).
- /fc scale 1 — UI scale (0.6–1.8).
- /fc off / /fc on — disable/enable the display; /fc reset — reset settings.

## Current implementation

The arrow starts below the ribbon. It turns relative to the player's heading and shows the distance to the next route point. A second number, when available, shows the remaining distance on PathLab's current leg. PathLab supplies that leg and the points ahead through its public API. Jump, drop and lift labels appear where PathLab's action marker matches the selected point. The arrow switches to a transport or transition message when appropriate.

PathLab owns route calculation and progress. When PathLab reports no route or retained itinerary, the arrow can point directly at the game's user waypoint. The PathLab adapter was exercised against the [2.2.1 release's](https://www.curseforge.com/wow/addons/pathlab-precision-pathfinding/files/10074088) public API with simulated routes.

Exploration uses a read-only snapshot of currently visible, unambiguous single-texture minimap pins from the shared HereBeDragons-Pins registry and Questie's private instance. These adapters are experimental and may omit pins or fail gracefully when a library changes. Shared HBD owners are identified heuristically; the HBD master switch is always available. Original source filtering, visibility and alpha are preserved where exposed; the compass adds its own range and collision limits. Minimap zoom limits coverage. Composite icons are deliberately omitted until tested. No database or external assets are copied.

| Integration | Status |
| --- | --- |
| PathLab | Tested with the 2.2.1 public API in a Lua harness. Client test pending. |
| Blizzard user waypoint | Implemented; client test pending |
| Shared HBD (HandyNotes, RareScanner, GatherLite, TomTom candidates) | Experimental; specific sources not verified in-game |
| Questie | Experimental private HBD adapter; client test pending |
| Forever Nodes, OpenMap, Polestar Guides, DungeonJournal, HiddenMaps, GatherMate2 | Not implemented yet; require provider/adapter verification |

The current display uses slash controls rather than a full settings panel. It polls navigation and marker sources four times per second while enabled and renders up to twenty times per second. Eight exploration textures are pooled. Idle optimization, profiling, fully stable deduplication, richer transport cues, and the settings UI remain future work.

## Provider API (v1, experimental)

Call after Forever Compass has loaded:

    ForeverCompassAPI.RegisterProvider("Example", function(context, emit)
        -- Only emit markers allowed by this addon's existing filters.
        -- Coordinates: UnitPosition-style world x/y in yards; map is world instance ID.
        emit({id="stable-id", map=context.map, x=context.x+30, y=context.y,
              texture="Interface\\Icons\\INV_Misc_Herb_01", alpha=1})
        return "ready"
    end)

Use ForeverCompassAPI.UnregisterProvider("Example") when removing a provider. The context includes x, y, map and facing. Marker fields: stable id, map, x, y, optional atlas or texture, optional 4/8-value coords, r/g/b and alpha. Provider calls are isolated with pcall. Do not retain context or emit asynchronously. No source frames are modified. A provider should supply its already-filtered output, not raw database entries.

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
4. Enable and disable Questie and HBD source filters with the world map closed; compare compass markers to visible minimap markers.
5. Test a dense gathering zone, map changes, combat restrictions, and other addons missing. Report BugSack errors and client version with reproductions.
