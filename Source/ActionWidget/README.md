# ActionWidget

An icon of a game entity (item, spell, currency, achievement, toy) with its native tooltip. Optionally it shows a label and a quality border, reacts to clicks, or runs a macro. Set it up from XML, extend it with a mixin.

It is not a library: no LibStub and no globals. Each addon gets a private copy through its addon table (`AddonTbl.ActionWidget`).

**Never reference a host addon from here.**

## Integration

1. **TOC:** load it before the addon's own files:

    ```
    Libs\wow-utility\Source\ActionWidget\Include.xml
    ```

2. **Template:** declare it in the addon, with the addon's own names:

    ```xml
    <Frame name="MyAddonCustomActionWidgetTemplate" mixin="MyAddon_CustomActionWidgetMixin" virtual="true">
        <KeyValues>
            <KeyValue key="iconSizeX" value="24" type="number" />
            <KeyValue key="iconSizeY" value="24" type="number" />
            <KeyValue key="displayLabel" value="true" type="boolean" />
            <KeyValue key="useAutoScaling" value="false" type="boolean" />
        </KeyValues>
        <Frames>
            <Button parentKey="ClickCatcher" registerForClicks="LeftButtonUp"
                propagateMouseInput="Motion" />
            <Button parentKey="InsecureAction" inherits="InsecureActionButtonTemplate"
                registerForClicks="LeftButtonUp, LeftButtonDown" propagateMouseInput="Motion" />
        </Frames>
        <Scripts>
            <OnLoad method="OnLoad" />
            <OnShow method="OnShow" />
            <OnHide method="OnHide" />
            <OnEnter method="OnEnter" />
            <OnLeave method="OnLeave" />
        </Scripts>
    </Frame>
    ```

    It can't be shipped here. Template and mixin names are global, so two addons with the same template raise an "already exists" error and share one copy of it.

3. **Mixin:** expose it under the name used by the template:

    ```lua
    local _, AddonTbl = ...

    MyAddon_CustomActionWidgetMixin = CreateFromMixins(AddonTbl.ActionWidget.Mixin)
    ```

## Use

```xml
<Frame parentKey="Keys" inherits="MyAddonCustomActionWidgetTemplate">
    <Size x="40" y="26" />
    <KeyValues>
        <KeyValue key="iconSizeX" value="26" type="number" />
        <KeyValue key="iconSizeY" value="26" type="number" />
        <KeyValue key="tooltipAnchor" value="ANCHOR_RIGHT" type="string" />
    </KeyValues>
</Frame>
```

```lua
frame.Keys:SetFrameInfo(AddonTbl.ActionWidget.CodeType.Currency, currencyID)
frame.Keys:SetLabelText(5)
```

| KeyValue | Type | Purpose |
|---|---|---|
| `iconSizeX`, `iconSizeY` | number | Icon size. Required (the template sets a default). |
| `frameType`, `frameCode` | string, number | The entity: a `CodeType` value and its ID. Usually set with `SetFrameInfo`. |
| `atlasTexture` | string | Atlas shown instead of the entity's icon. |
| `tooltipAnchor` | string | Default: `ANCHOR_TOP`. |
| `displayLabel` | boolean | Whether the label is shown. |
| `labelRelPoint` | string | Side of the icon the label is on. Default: `LEFT`. |
| `labelOffsetX`, `labelOffsetY` | number | Label offset. Default: -5, 0. |
| `fontOverride` | string | Font object of the label. |
| `useAutoScaling`, `labelMaxWidth` | boolean, number | Shrink the label's text to fit the width, on one line. Both are needed. Below a line height of 10 the text is truncated instead. |
| `useMask`, `maskSizeOffset` | boolean, number | Circle mask. **Doesn't work at the moment.** |

| Method | Purpose |
|---|---|
| `SetFrameInfo(frameType, frameCode)` | Set the entity. Ignored if the type is unknown or the code is missing. |
| `SetLabelText(text)` | |
| `SetDesaturated(desaturated)` | |
| `DisplayBorderForQuality(colorData)` | Color and show the quality border. `nil` hides it. |
| `SetOnClick(func)` | React to a left click. Replaces the macro. |
| `SetInsecureAction(attributes)` | Run a secure action on a left click, e.g. `{ type1 = "macro", macrotext = "/use item:123" }`. Replaces `SetOnClick`. |
| `DisableInteraction()` | Turn both off. |
| `RefreshWidget()`, `UpdateIcon()`, `UpdateCooldown()` | Update the widget. Called on show and by `SetFrameInfo`. Item cooldowns aren't tracked while the widget is shown: call `UpdateCooldown` on `SPELL_UPDATE_COOLDOWN` if needed. |

## Extending

- **For all widgets of an addon:** override methods of the addon's mixin.
- **For one kind of widget:** declare a template which inherits the addon's one, with its own mixin and scripts.

In both cases call the base method, and in `OnLoad` call it first: it creates the regions.

```lua
function MyAddon_CustomActionWidgetMixin:OnLoad()
    AddonTbl.ActionWidget.Mixin.OnLoad(self)
    -- Icon, Label etc. exist from here.
end
```

- **New entity type:** add it to `CodeType` and `ENTITIES` in `ActionWidget.lua`.

## Limits

- `SetInsecureAction` does nothing in combat. This is how Blizzard's `InsecureActionButtonTemplate` works. In return, the widget isn't protected, so it can be shown, hidden and changed in combat.
- `Icon`, `IconBorder`, `Label`, `Cooldown`, `InteractionBlockedOverlay` and `CircleMask` are created on load, so XML can't anchor to them. Anchor to the widget, or do it from Lua.
