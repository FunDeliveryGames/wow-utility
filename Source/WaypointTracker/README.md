# WaypointTracker

Sets, clears and checks waypoints through the navigation the player prefers: Blizzard's **SuperTrack**, **TomTom** or **MapPinEnhanced**. Icons, tooltips and click handling stay in the addon.

It is not a library: no LibStub and no globals. Each addon gets a private copy through its addon table (`AddonTbl.WaypointTracker`).

**Never reference a host addon from here.** Anything addon-specific is injected through `Init` or passed with the waypoint data.

## Integration

1. **TOC:** add the supported addons as optional dependencies so they load first, and load the component before the addon's own files.

    ```
    ## OptionalDeps: TomTom, MapPinEnhanced

    Libs\wow-utility\Source\WaypointTracker\Include.xml
    ```

2. On `ADDON_LOADED`, once the saved variables are ready:

    ```lua
    WaypointTracker:Init({
        title = "My Addon",                       -- Shown by the providers. At most 32 characters.
        icon = "interface/icons/my_icon",         -- Optional texture path or file ID. Used for a new MapPinEnhanced group.
        provider = savedProvider,                 -- A WaypointTracker.Provider value. Default: SuperTrack.
        changeEvent = "MyAddon.WaypointChanged",  -- Optional EventRegistry event.
        log = function(message) print(message) end -- Optional debug output.
    })
    ```

3. Call `SetProvider(id)` when the player changes the setting.

## Waypoints

A waypoint is a plain table. Its target is **either a POI or coordinates**. Both are supported by every provider, and one is never replaced with the other: the addon decides which one a place needs.

```lua
local poi = { key = 2269, title = "Earthcrawl Mines", mapID = 2248, poiID = 7863 }
local coordinates = { key = 2348, title = "Zekvir's Lair", mapID = 2255, x = 0.3274, y = 0.7687 }

WaypointTracker:Toggle(poi)
```

| Field | Purpose |
|---|---|
| `key` | Identifies the waypoint within the addon. The same place must always use the same key. |
| `title` | Shown by the provider. Must be unique within the addon, and at most 64 characters (MapPinEnhanced). |
| `mapID` | uiMapID the target is on. |
| `poiID` | Target: an area POI. |
| `x`, `y` | Target: coordinates between 0 and 1. |
| `atlas` | Optional icon (MapPinEnhanced). |

Passing both targets, or none, raises an error.

| Provider | POI | Coordinates | Kept after a reload |
|---|---|---|---|
| SuperTrack | Tracks the POI | Places and tracks the user waypoint. It replaces the player's own map pin, as the game has only one. | Up to the game |
| TomTom | At the POI's position | At the coordinates | No |
| MapPinEnhanced 4.0+ | At the POI's position | At the coordinates | Yes |

## Public interface

| Member | Purpose |
|---|---|
| `Provider` | Provider ids: `SuperTrack`, `TomTom`, `MapPinEnhanced`. Safe to store in saved variables. |
| `IsAvailable(id)` | Whether a provider can be used. Works before `Init`. |
| `Init(options)` | See above. |
| `SetProvider(id)` / `GetProvider()` | The provider in use. SuperTrack replaces an unavailable one. Waypoints already set stay in the previous provider. |
| `IsActive(data)` | Whether the waypoint is set. Always asks the provider, nothing is cached. |
| `Set(data)` | Returns `false` if the waypoint could not be set, e.g. the POI isn't on the map. |
| `Clear(data)` | Does nothing if the waypoint isn't active, so waypoints to other places are safe. |
| `Toggle(data)` | `Clear` if active, `Set` otherwise. |

`changeEvent` has no payload: call `IsActive` again. It fires after `Set`, `Clear` and `SetProvider`, and when the player reaches or removes a waypoint. It can also fire when nothing changed for the addon's waypoints. Not noticed: removals in TomTom versions without `RegisterCallback`, and MapPinEnhanced pins removed while they aren't tracked.

MapPinEnhanced also adds its own pin for every Blizzard user waypoint. So with it installed, a SuperTrack waypoint to coordinates shows up in its list too, and `Clear` doesn't remove that pin.

Errors in a provider are caught and logged, and never reach the addon.

## Extending

To add a provider, add its id to `WaypointTracker.Provider` (never change the existing values), then add `Providers/<Name>.lua` and list it in `Include.xml`. It implements the `WaypointProvider` contract (`WaypointTracker.lua`) and calls `RegisterProvider`:

| Method | Purpose |
|---|---|
| `IsAvailable()` | The addon is loaded and has the needed API. |
| `Set(data)` | Set the waypoint, return whether it worked. `WaypointTracker:GetPosition(data)` returns the position of both kinds of targets. |
| `Clear(data)` | Remove the waypoint. |
| `IsActive(data)` | Whether this very waypoint is set. |
| `Watch(onChanged)` | Optional. Call `onChanged` when a waypoint may have changed outside the addon. |
