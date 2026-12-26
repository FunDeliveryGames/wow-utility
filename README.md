# wow-utility

Components shared between Fun Delivery Games addons for World of Warcraft.

| Component | Purpose |
|---|---|
| [SettingsCore](Source/SettingsCore) | Saved variables and Blizzard Options integration |
| [UISkin](Source/UISkin) | Restyles addon frames to match a supported UI suite (ElvUI, EllesmereUI) |
| [Timing](Source/Timing) | Restartable, cancellable timers and countdowns |
| [ActionWidget](Source/ActionWidget) | Game entity icon with its native tooltip, a label and an optional click action |
| [ScrollHelper](Source/ScrollHelper) | Scrolling setups missing from Blizzard's `ScrollUtil`, e.g. a horizontal `ScrollFrame` |
| [WaypointTracker](Source/WaypointTracker) | Waypoints to POIs and coordinates through SuperTrack, TomTom or MapPinEnhanced |
| [SharedAnnotations](Source/.annotations/SharedAnnotations.lua) | LuaLS annotations of Blizzard templates, mixins and tables, plus common utility types. Editor only: never load it from the TOC. Packagers skip it because its folder starts with a dot |
| [Flags](Images/Flags) | Language flags, e.g. for the translators on the root page. Texture path: `Interface\AddOns\<Addon>\Libs\wow-utility\Images\Flags\lang_flag_<language>` |

## Use in an addon

Add the repository as a submodule, then load only the components you need from the TOC:

```
git submodule add https://github.com/FunDeliveryGames/wow-utility.git Libs/wow-utility
```

- **Clone** an addon with its submodules: `git clone --recurse-submodules <url>`. In an existing clone: `git submodule update --init`.
- **Update** an addon to the latest version: `git submodule update --remote Libs/wow-utility`, then commit the new pointer in the addon.
- **Change** a component: commit and push it here first, then update the addons. An addon must never point to a commit that isn't pushed.

Exclude `.git` (a file in submodules) and `.gitmodules` from the addon's package.
