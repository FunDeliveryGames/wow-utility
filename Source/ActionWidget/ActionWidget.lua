local _, AddonTbl = ...

--- ActionWidget: an icon of a game entity (item, spell, currency, achievement, toy) with its native tooltip.
--- Optionally shows a label, and reacts to clicks or runs a macro. Shared by several addons.
---
--- This folder must never reference the host addon. The addon declares the XML template and may extend the mixin.
--- See `README.md`.

--#region Constants

---@type number
local DEFAULT_LABEL_OFFSET_X = -5
---@type number
local DEFAULT_LABEL_OFFSET_Y = 0
---@type FramePoint
local DEFAULT_LABEL_ANCHOR = "LEFT"
---@type TooltipAnchor
local DEFAULT_TOOLTIP_ANCHOR = "ANCHOR_TOP"
---@type string Shown until the entity is set, and when it has no icon.
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

--- Label position relative to the icon (`labelRelPoint`): the label's own point attached there, and the
--- justification that keeps a fixed-width label next to the icon.
---@type table<FramePoint, { point: FramePoint, justify: JustifyHorizontal }>
local LABEL_ANCHORS = {
    TOPLEFT = { point = "TOPRIGHT", justify = "RIGHT" },
    LEFT = { point = "RIGHT", justify = "RIGHT" },
    BOTTOMLEFT = { point = "BOTTOMRIGHT", justify = "RIGHT" },
    TOPRIGHT = { point = "TOPLEFT", justify = "LEFT" },
    RIGHT = { point = "LEFT", justify = "LEFT" },
    BOTTOMRIGHT = { point = "BOTTOMLEFT", justify = "LEFT" },
    TOP = { point = "BOTTOM", justify = "CENTER" },
    BOTTOM = { point = "TOP", justify = "CENTER" },
    CENTER = { point = "CENTER", justify = "CENTER" }
}
--#endregion

--- Public interface. Exported as `AddonTbl.ActionWidget`: private to the addon, so every addon has its own copy.
---@class ActionWidget
local ActionWidget = {}
AddonTbl.ActionWidget = ActionWidget

--- Game entity ID type used to retrieve its data from the Blizzard API. Primarily used for displaying tooltips of the corresponding type.
---@class (exact) CodeType
---@field Item string Alias for `item`.
---@field Spell string Alias for `spell`.
---@field Currency string Alias for `currency`.
---@field Achievement string Alias for `achievement`.
---@field Toy string Alias for `toy`.
ActionWidget.CodeType = {
    Item = "item",
    Spell = "spell",
    Currency = "currency",
    Achievement = "achievement",
    Toy = "toy"
}
setmetatable(ActionWidget.CodeType, {
    __tostring = function()
        return "CodeType"
    end
})

--#region Entities

--- How the widget handles one `CodeType`. To support a new type, add it to `CodeType` and here.
---@class (exact) ActionWidgetEntity
---@field getIcon fun(code: number): string|number|nil
---@field setTooltip fun(tooltip: GameTooltip, code: number)
---@field isItem boolean? The code is an item ID, so the entity can have an item cooldown.

local CodeType = ActionWidget.CodeType

---@type table<string, ActionWidgetEntity>
local ENTITIES = {
    [CodeType.Item] = {
        getIcon = function(code)
            return C_Item.GetItemIconByID(code)
        end,
        setTooltip = function(tooltip, code)
            tooltip:SetItemByID(code)
        end,
        isItem = true
    },
    [CodeType.Spell] = {
        getIcon = function(code)
            return (C_Spell.GetSpellTexture(code))
        end,
        setTooltip = function(tooltip, code)
            tooltip:SetSpellByID(code)
        end
    },
    [CodeType.Currency] = {
        getIcon = function(code)
            local info = C_CurrencyInfo.GetCurrencyInfo(code)
            return info and info.iconFileID
        end,
        setTooltip = function(tooltip, code)
            tooltip:SetCurrencyByID(code)
        end
    },
    [CodeType.Achievement] = {
        getIcon = function(code)
            return (select(10, GetAchievementInfo(code)))
        end,
        setTooltip = function(tooltip, code)
            local link = GetAchievementLink(code)
            if link then
                tooltip:SetHyperlink(link)
            end
        end
    },
    [CodeType.Toy] = {
        -- A toy code is an item ID. Unlike C_ToyBox.GetToyInfo, this doesn't need the item to be loaded.
        getIcon = function(code)
            return C_Item.GetItemIconByID(code)
        end,
        setTooltip = function(tooltip, code)
            tooltip:SetToyByItemID(code)
        end,
        isItem = true
    }
}

--- The displayed entity's handler, or `nil` if the entity isn't set or its type is unknown.
---@param widget CustomActionWidget
---@return ActionWidgetEntity?
local function GetEntity(widget)
    if not (widget.frameType and widget.frameCode) then
        return nil
    end

    return ENTITIES[widget.frameType]
end
--#endregion

--#region Layout

--- Create the widget's regions. They are built here and not in XML, so the addons share one layout.
---
--- The buttons are the exception. They need `propagateMouseInput`, which is safe in XML, while
--- `SetPropagateMouseMotion` is protected: it's blocked when a widget is created in combat.
---@param widget CustomActionWidget
local function CreateLayout(widget)
    local icon = widget:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(UNKNOWN_ICON)
    icon:SetPoint("CENTER")
    icon:SetSize(widget.iconSizeX, widget.iconSizeY)
    widget.Icon = icon

    local iconBorder = widget:CreateTexture(nil, "BORDER")
    iconBorder:SetTexture("Interface\\Common\\WhiteIconFrame")
    iconBorder:SetAllPoints(icon)
    iconBorder:Hide()
    widget.IconBorder = iconBorder

    local mask = widget:CreateMaskTexture(nil, "OVERLAY", nil, 0)
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetPoint("TOPLEFT", widget, "CENTER", -15, 15)
    mask:SetPoint("BOTTOMRIGHT", widget, "CENTER", 15, -15)
    mask:Hide()
    widget.CircleMask = mask

    local label = widget:CreateFontString(nil, "OVERLAY", "GameFontHighlightMed2")
    label:SetJustifyH("RIGHT")
    label:SetText("{??}")
    widget.Label = label

    local blockedOverlay = widget:CreateTexture(nil, "OVERLAY", nil, 1)
    blockedOverlay:SetColorTexture(0, 0, 0, 0.7)
    blockedOverlay:SetAllPoints(icon)
    blockedOverlay:Hide()
    widget.InteractionBlockedOverlay = blockedOverlay

    local cooldown = CreateFrame("Cooldown", nil, widget, "CooldownFrameTemplate")
    cooldown:ClearAllPoints()
    cooldown:SetAllPoints(icon)
    cooldown:SetSwipeTexture("Interface\\Cooldown\\cooldown2", 0, 0, 0, 0.64)
    cooldown:SetEdgeTexture("Interface\\Cooldown\\edge", 1, 1, 1, 1)
    cooldown:SetBlingTexture("Interface\\Cooldown\\star4", 0.3, 0.6, 1, 0.8)
    widget.Cooldown = cooldown
end

--- Region the label and the buttons are placed against.
---@param widget CustomActionWidget
---@param default Region|Frame Used without a mask.
---@return Region|Frame
local function GetAnchorRegion(widget, default)
    return widget.useMask and widget.CircleMask or default
end

---@param widget CustomActionWidget
local function SetupLabel(widget)
    local label = widget.Label

    if widget.fontOverride then
        label:SetFontObject(widget.fontOverride)
    end

    local relPoint = widget.labelRelPoint
    if not LABEL_ANCHORS[relPoint] then
        relPoint = DEFAULT_LABEL_ANCHOR
    end
    local anchor = LABEL_ANCHORS[relPoint]

    label:ClearAllPoints()
    label:SetPoint(anchor.point, GetAnchorRegion(widget, widget.Icon), relPoint,
        widget.labelOffsetX or DEFAULT_LABEL_OFFSET_X,
        widget.labelOffsetY or DEFAULT_LABEL_OFFSET_Y)

    if relPoint == "RIGHT" then
        label:SetJustifyH("LEFT")
    end

    -- Without a width limit the label is always as wide as its text, so there is nothing to scale to
    if widget.useAutoScaling and widget.labelMaxWidth then
        Mixin(label, AutoScalingFontStringMixin)
        label:SetJustifyH(anchor.justify)
        label:SetWidth(widget.labelMaxWidth)
        label:SetWordWrap(false)
        label:SetMaxLines(1) -- Otherwise the limit wraps the text instead of shrinking it
    end
end
--#endregion

--- Mixin of the addon's widget template. The addon exposes it (or a mixin created from it) as a global, because
--- XML finds mixins by their global name.
---@class (exact) CustomActionWidget : CustomActionWidgetXml
---@field iconSizeX number
---@field iconSizeY number
---@field displayLabel boolean
---@field frameType CodeType
---@field frameCode number
---@field useAutoScaling boolean Shrink the label's text to fit `labelMaxWidth`. No effect without it.
---@field labelMaxWidth number?
---@field atlasTexture string? Shown instead of the entity's icon.
---@field useMask boolean?
---@field maskSizeOffset number?
---@field tooltipAnchor TooltipAnchor?
---@field labelRelPoint FramePoint?
---@field labelOffsetX number?
---@field labelOffsetY number?
---@field fontOverride string?
local WidgetMixin = {}
ActionWidget.Mixin = WidgetMixin

--#region Scripts

--- Creates the layout, so an overriding `OnLoad` must call this one before it uses any region.
---@param self CustomActionWidget
function WidgetMixin:OnLoad()
    CreateLayout(self)

    if self.useMask then
        -- TODO: DOESN'T WORK IN MIDNIGHT for some reason???

        -- self.CircleMask:ClearAllPoints()
        -- self.CircleMask:SetPoint("TOPLEFT", self, "CENTER", self.maskSizeOffset, -self.maskSizeOffset)
        -- self.CircleMask:SetPoint("BOTTOMRIGHT", self, "CENTER", -self.maskSizeOffset, self.maskSizeOffset)
        -- self.CircleMask:Show()
        -- self.Icon:AddMaskTexture(self.CircleMask)

        -- self.Cooldown:SetAllPoints(self.CircleMask)
        -- self.InteractionBlockedOverlay:SetAllPoints(self.CircleMask)
    end

    SetupLabel(self)
    self:DisableInteraction()
end

---@param self CustomActionWidget
function WidgetMixin:OnShow()
    self:RefreshWidget()
end

--- Does nothing. Exists so that overriding mixins can always call the base script.
---@param self CustomActionWidget
function WidgetMixin:OnHide()
end

---@param self CustomActionWidget
function WidgetMixin:OnEnter()
    local entity = GetEntity(self)
    if not entity then
        return
    end

    local tooltip = GameTooltip
    tooltip:SetOwner(self, self.tooltipAnchor or DEFAULT_TOOLTIP_ANCHOR)
    entity.setTooltip(tooltip, self.frameCode)
    tooltip:Show()
end

---@param self CustomActionWidget
function WidgetMixin:OnLeave()
    GameTooltip:Hide()
end
--#endregion

--#region Entity

--- Set what kind of game entity this Frame displays. Used to display a proper tooltip.
---@param self CustomActionWidget
---@param frameType string Game entity type from [CodeType](lua://CodeType).
---@param frameCode number Corresponding in-game ID (e.g., `Item` ID).
function WidgetMixin:SetFrameInfo(frameType, frameCode)
    if not (frameType and ENTITIES[frameType] and frameCode) then
        return
    end

    self.frameType = frameType
    self.frameCode = frameCode

    self:RefreshWidget()
end

---@param self CustomActionWidget
function WidgetMixin:RefreshWidget()
    self.Label:SetShown(self.displayLabel)
    self:UpdateIcon()
    self:UpdateCooldown()
end

---@param self CustomActionWidget
function WidgetMixin:UpdateIcon()
    if self.atlasTexture then
        self.Icon:SetAtlas(self.atlasTexture)
        return
    end

    local entity = GetEntity(self)
    self.Icon:SetTexture(entity and entity.getIcon(self.frameCode) or UNKNOWN_ICON)
end

--- Show the item's cooldown. Other entities have none: their codes aren't item IDs.
---@param self CustomActionWidget
function WidgetMixin:UpdateCooldown()
    local entity = GetEntity(self)
    if entity and entity.isItem then
        CooldownFrame_Set(self.Cooldown, C_Item.GetItemCooldown(self.frameCode))
    else
        CooldownFrame_Clear(self.Cooldown)
    end
end
--#endregion

--#region Interaction

--- Set `OnClick` script. Replaces the insecure action.
---@param self CustomActionWidget
---@param func function
function WidgetMixin:SetOnClick(func)
    if func == nil then
        return
    end

    self.ClickCatcher:SetAllPoints(GetAnchorRegion(self, self))
    self.ClickCatcher:SetScript("OnClick", func)

    self.InsecureAction:SetEnabled(false)
    self.ClickCatcher:SetEnabled(true)
end

--- Set InsecureAction button attributes. Replaces the `OnClick` script. The action doesn't run in combat.
---@param self CustomActionWidget
---@param attributes { [string]: string }
function WidgetMixin:SetInsecureAction(attributes)
    self.InsecureAction:SetAllPoints(GetAnchorRegion(self, self))

    for name, value in pairs(attributes) do
        self.InsecureAction:SetAttribute(name, value)
    end

    self.ClickCatcher:SetEnabled(false)
    self.InsecureAction:SetEnabled(true)
end

---@param self CustomActionWidget
function WidgetMixin:DisableInteraction()
    self.ClickCatcher:SetEnabled(false)
    self.InsecureAction:SetEnabled(false)
end
--#endregion

--#region Look

---@param self CustomActionWidget
---@param desaturated boolean
function WidgetMixin:SetDesaturated(desaturated)
    self.Icon:SetDesaturated(desaturated)
end

---@param self CustomActionWidget
---@param text string|integer|number
function WidgetMixin:SetLabelText(text)
    if text then
        self.Label:SetText(tostring(text))
    end
end

---@param self CustomActionWidget
---@param colorData ItemQualityColorData? Hides the border if `nil`.
function WidgetMixin:DisplayBorderForQuality(colorData)
    if colorData then
        self.IconBorder:SetVertexColor(colorData.r, colorData.g, colorData.b)
        self.IconBorder:Show()
    else
        self.IconBorder:Hide()
    end
end
--#endregion

--#region Xml annotations

--- The addon's widget template. The buttons are declared in XML, the rest is created by `Mixin.OnLoad`.
---@class (exact) CustomActionWidgetXml : Frame
---@field Icon Texture
---@field IconBorder Texture
---@field CircleMask MaskTexture
---@field InteractionBlockedOverlay Texture
---@field Label FontString
---@field ClickCatcher Button
---@field InsecureAction Button
---@field Cooldown Cooldown
--#endregion
