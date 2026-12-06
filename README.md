# Forever Compass

A minimal exploration ribbon and independent navigation arrow for World of Warcraft: Forever (interface 16001). **0.1.0-alpha — experimental, not yet tested inside the game.**

## Installation

Download the repository ZIP from the green **Code → Download ZIP** button. Extract only the inner **ForeverCompass** directory into:

    World of Warcraft/_forever_/Interface/AddOns/ForeverCompass/

The TOC file must be directly inside that folder. Restart WoW or reload the UI if the addon is already installed. Enable Forever Compass on the character selection AddOns screen. PathLab is optional; TomTom is not required.

## Try it

- /fc demo — toggle a synthetic demo of the compass and arrow.
- /fc unlock — drag either display; /fc lock — make both click-through again.
- /fc status — show available provider status.
- /fc source Questie off (or on) — toggle a source without changing its settings.
- /fc source HBD off — disable shared minimap reading.
- /fc source PathLab off — disable PathLab route display.
- /fc explore — toggle nearby marker display.
- /fc arrow — toggle the arrow.
- /fc radius 250 — exploration range in yards (25–1000).
- /fc width 360 — ribbon width (240–600).
- /fc scale 1 — UI scale (0.6–1.8).
- /fc off / /fc on — disable/enable the display; /fc reset — reset settings.

## Current implementation

PathLab supplies the first current leg and ordered waypoints through its documented public API. The ribbon and arrow point toward a nearby route point, rather than the final destination. This first alpha uses a short distance threshold and does not implement a full route-progress or floor tracker. It displays a transport/transition state rather than directing the player across continents. Without an active PathLab route, a native user waypoint can be displayed as a direct waypoint. The addon never calculates, changes, or starts a PathLab route.

Exploration uses a read-only snapshot of currently visible, unambiguous single-texture minimap pins from the shared HereBeDragons-Pins registry and Questie's private instance. These adapters are experimental and may omit pins or fail gracefully when a library changes. Shared HBD owners are identified heuristically; the HBD master switch is always available. Original source filtering, visibility and alpha are preserved where exposed; the compass adds its own range and collision limits. Minimap zoom limits coverage. Composite icons are deliberately omitted until tested. No database or external assets are copied.

| Integration | Status |
| --- | --- |
| PathLab | Public API adapter implemented; client test pending |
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

1. Enable Lua errors, enable the addon, and reload. Test demo mode and both movable frames.
2. Start a PathLab route that turns around a wall. Check that the arrow follows the bend, not the destination; clear the route and check the arrow disappears.
3. Test transport and a loading screen. Check stale markers are cleared.
4. Enable and disable Questie and HBD source filters with the world map closed; compare compass markers to visible minimap markers.
5. Test a dense gathering zone, map changes, combat restrictions, and other addons missing. Report BugSack errors and client version with reproductions.
