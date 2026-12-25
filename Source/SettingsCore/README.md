# SettingsCore

Saved variables and Blizzard Options integration for an addon: saves, `Get`/`Set` with change events, the root page, and pages with setting rows.

It is not a library: no LibStub and no globals. Each addon gets a private copy through its addon table (`AddonTbl.SettingsCore`).

**Never reference a host addon from here** (namespace, saves, logger, config, localization). Inject what is needed instead.

## Integration

1. **TOC:** declare the saves, and load the core before the addon's own files.

    ```
    ## SavedVariables: MyAddonAccountData
    ## SavedVariablesPerCharacter: MyAddonCharacterData

    Libs\wow-utility\Source\SettingsCore\Include.xml
    ```

2. **Row templates:** declare one for each row type the addon uses. The prefix must be the addon's folder name. They live in the addon because template names are global, and they are required: see [Taint rules](#taint-rules).

    ```xml
    <Frame name="MyAddonSettingsListSectionHeaderTemplate" inherits="SettingsListSectionHeaderTemplate" virtual="true" />
    <Frame name="MyAddonSettingsCheckboxControlTemplate" inherits="SettingsCheckboxControlTemplate" virtual="true" />
    <Frame name="MyAddonSettingsCheckboxWithButtonControlTemplate" inherits="SettingsCheckboxWithButtonControlTemplate" virtual="true" />
    <Frame name="MyAddonSettingsDropdownControlTemplate" inherits="SettingsDropdownControlTemplate" virtual="true" />
    <Frame name="MyAddonSettingsSliderControlTemplate" inherits="SettingsSliderControlTemplate" virtual="true" />
    ```

3. **`ADDON_LOADED`:** initialize the saves before anything reads a setting.

    ```lua
    local Core = AddonTbl.SettingsCore

    Core:InitSaves({
        changeEvent = "MyAddon.SettingChange",
        account = {
            global = "MyAddonAccountData",
            defaults = { iconEnabled = true, scale = 1 },
            migrate = function(save) end -- Optional: adjust loaded values.
        },
        character = { global = "MyAddonCharacterData", defaults = { iconData = {} } }
    })
    ```

    New keys get a copy of their default. Keys without a default are removed. A key can't be in both saves.

4. **`PLAYER_LOGIN`:** create the pages.

    ```lua
    Core:CreateRootPage({
        title = "My Addon",
        links = {
            title = "Links",
            popupText = "Ctrl + C to copy the %s URL.",
            list = { { name = "GitHub", url = "https://...", tooltip = "Click to copy" } }
        }
    })

    Core:AddOptionsPage(function(page)
        page:Section("Account")
        page:Checkbox("iconEnabled", { name = "Icon", tooltip = "Show the icon." })
        page:Slider("scale", { name = "Scale", min = 0.5, max = 3, step = 0.1, parent = "iconEnabled" })
    end)
    ```

## Settings

| Member | Purpose |
|---|---|
| `Get(key)` | Current value. An unknown key is an error. Tables are returned by reference: replace them with `Set`. |
| `Set(key, value)` | Change a value. Updates the Options row and triggers `changeEvent` once. The type must match the default. |
| `ResetToDefault(key)` / `GetDefault(key)` | Defaults are always copied. |

`changeEvent` is triggered through `EventRegistry` with `key, value, scope` (`"account"` or `"character"`), whether the change comes from `Set` or from the Options window. Never write the save tables directly: listeners would not know.

## Pages

| Member | Purpose |
|---|---|
| `CreateRootPage(config)` | Main page: title and version, then `slashCommands`, `translators` and `links`. Sections that are left out or empty (`""`, `list = {}`) are not created, title included, and the next section takes their place. `onLinkButton(button)` and `onCreated(frame)` allow custom touches. |
| `AddOptionsPage(build)` / `AddPage(name, build)` | Page with setting rows. |
| `AddCanvasPage(name, frame)` | Page with the addon's own frame. |
| `Open(page?)` / `IsPageShown(page)` | Pages are the objects returned above. |

Rows: `Section(name)`, `Checkbox`, `CheckboxWithButton`, `Dropdown`, `Slider`, each `(key, options)`. All take `name`, `tooltip`, and `parent` (key of a row above: indents the row and disables it while the parent is off; `isEnabled` replaces that check). See `Rows.lua` for the rest.

## Taint rules

A careless row makes Blizzard's own Social options fail with `ADDON_ACTION_FORBIDDEN: IsUserOAuthed()`, blamed on the addon. The reasons are explained in `Rows.lua`. In short:

- Never use `Settings.CreateCheckbox`, `CreateDropdown`, `CreateSlider`, `CreateSettingsListSectionHeaderInitializer` or `CreateSettingsCheckboxWithButtonInitializer`.
- Never call `AddSearchTags` or `SetParentInitializer`.
- A new row type needs a private template in each addon using it, a suffix in `TEMPLATE_SUFFIX`, and a method in `Rows.lua`.
