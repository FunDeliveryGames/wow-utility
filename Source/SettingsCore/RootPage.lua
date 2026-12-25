local addonName, AddonTbl = ...

---@class SettingsCore
local SettingsCore = AddonTbl.SettingsCore
---@type SettingsCorePrivate
local private = SettingsCore.Private

--#region Types

---@class (exact) SettingsCoreTranslator
---@field icon string|number Flag texture.
---@field names string

---@class (exact) SettingsCoreLink
---@field name string Button text.
---@field url string
---@field tooltip string

--- Sections that are left out or empty (`""`, `list = {}`) are not created, and the next section takes their place.
---@class (exact) SettingsCoreRootPageConfig
---@field title string
---@field categoryName string? Name in the Options list. Default: `title`.
---@field slashCommands string? Text of the slash commands section.
---@field translators {title: string, list: SettingsCoreTranslator[]}?
---@field links {title: string, popupText: string, list: SettingsCoreLink[]}? `popupText`: `%s` is the link's name.
---@field onLinkButton fun(button: Button)? Called for every link button, e.g. to skin it.
---@field onCreated fun(frame: SettingsCoreRootFrame)? Called once the page is built. Add custom content here.

---@class SettingsCoreRootFrame : Frame
---@field TitlePanel Frame
---@field SlashCommands Frame?
---@field Translators SettingsCoreLayoutFrame?
---@field Links SettingsCoreLayoutFrame?

--- Frame of a Blizzard layout template.
---@class SettingsCoreLayoutFrame : Frame
---@field Layout fun(self: SettingsCoreLayoutFrame)

---@class SettingsCoreLinkButton : Button
---@field layoutIndex number
--#endregion

--#region Constants

---@type string
local LINK_POPUP_ID = addonName .. "_SettingsCoreLink"
---@type number
local SECTION_SPACING = 5
---@type number
local SLASH_COMMANDS_HEIGHT = 100
---@type number
local FLAG_SIZE = 25
--#endregion

---@param parent Frame
---@param font string
---@param justifyH string
---@param text string?
---@return FontString
local function CreateText(parent, font, justifyH, text)
    local fontString = parent:CreateFontString(nil, "OVERLAY", font)
    fontString:SetJustifyH(justifyH)
    fontString:SetText(text)
    return fontString
end

--#region Link popup

-- Popup frames and their edit boxes are shared with every other dialog, Blizzard's included.
-- So the popup is configured through its definition, never with `SetScript` or setters on the shared edit box:
-- they would stay on the frame for the next dialog that uses it, and taint it.

---@type table<EditBox, boolean>
local hookedEditBoxes = setmetatable({}, { __mode = "k" })

--- Close the popup after the URL is copied with Ctrl+C. It's a post-hook that ignores every other dialog.
local function OnEditBoxKeyUp(editBox, key)
    if key == "C" and IsControlKeyDown() and editBox:GetParent().which == LINK_POPUP_ID then
        StaticPopup_Hide(LINK_POPUP_ID)
    end
end

---@param text string
local function RegisterLinkPopup(text)
    StaticPopupDialogs[LINK_POPUP_ID] = {
        text = text,
        button1 = _G["CLOSE"],
        OnShow = function(self, url)
            local editBox = self:GetEditBox()
            if not hookedEditBoxes[editBox] then
                hookedEditBoxes[editBox] = true
                editBox:HookScript("OnKeyUp", OnEditBoxKeyUp)
            end

            editBox:SetText(url)
            editBox:HighlightText()
        end,
        EditBoxOnEscapePressed = function(editBox)
            editBox:GetParent():Hide()
        end,
        hasEditBox = true,
        maxLetters = 0,
        editBoxWidth = 350,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3
    }
end
--#endregion

--#region Sections

---@param frame SettingsCoreRootFrame
---@param title string
---@return Frame
local function CreateTitlePanel(frame, title)
    local panel = CreateFrame("Frame", nil, frame)
    panel:SetPoint("TOPLEFT")
    panel:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -10, -40)

    panel.Text = CreateText(panel, "GameFontNormalHuge2", "CENTER", title)
    panel.Text:SetPoint("TOP")
    panel.Version = CreateText(panel, "GameFontNormalSmall", "RIGHT", C_AddOns.GetAddOnMetadata(addonName, "Version"))
    panel.Version:SetPoint("TOPRIGHT")

    return panel
end

---@param section Frame
---@param previous Frame
local function PlaceBelow(section, previous)
    section:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -SECTION_SPACING)
    section:SetPoint("TOPRIGHT", previous, "BOTTOMRIGHT", 0, -SECTION_SPACING)
end

---@param frame SettingsCoreRootFrame
---@param text string
---@return Frame
local function CreateSlashCommands(frame, text)
    local section = CreateFrame("Frame", nil, frame)
    section:SetHeight(SLASH_COMMANDS_HEIGHT)

    section.Text = CreateText(section, "GameFontHighlightLarge", "LEFT", text)
    section.Text:SetPoint("TOPLEFT")
    section.Text:SetPoint("TOPRIGHT")

    return section
end

---@param frame SettingsCoreRootFrame
---@param config {title: string, list: SettingsCoreTranslator[]}
---@return SettingsCoreLayoutFrame
local function CreateTranslators(frame, config)
    local section = CreateFrame("Frame", nil, frame, "VerticalLayoutFrame")
    section.maximumWidth = 1000
    section.expand = true
    section.spacing = 5
    section.topPadding = 25 -- Room for the title, which is not a layout child.
    section.bottomPadding = 10

    section.Title = CreateText(section, "GameFontNormalLarge", "LEFT", config.title)
    section.Title:SetPoint("TOPLEFT")

    for index, translator in ipairs(config.list) do
        local row = CreateFrame("Frame", nil, section)
        row:SetSize(100, FLAG_SIZE)
        row.layoutIndex = index

        row.FlagIcon = row:CreateTexture(nil, "OVERLAY")
        row.FlagIcon:SetSize(FLAG_SIZE, FLAG_SIZE)
        row.FlagIcon:SetPoint("TOPLEFT")
        row.FlagIcon:SetTexture(translator.icon)

        row.Name = CreateText(row, "GameFontHighlightLarge", "LEFT", translator.names)
        row.Name:SetPoint("LEFT", row.FlagIcon, "RIGHT", 10, 0)
    end

    return section
end

---@param parent Frame
---@param link SettingsCoreLink
---@return SettingsCoreLinkButton
local function CreateLinkButton(parent, link)
    local button = CreateFrame("Button", nil, parent, "MagicButtonTemplate")
    button.align = "center"
    button.fitTextWidthPadding = 35
    button:SetTextToFit(link.name)

    button:SetScript("OnClick", function()
        StaticPopup_Show(LINK_POPUP_ID, link.name, nil, link.url)
    end)
    button:SetScript("OnEnter", function()
        local tooltip = GameTooltip
        tooltip:SetOwner(button, "ANCHOR_TOP")
        GameTooltip_SetTitle(tooltip, link.tooltip, HIGHLIGHT_FONT_COLOR)
        tooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        securecall(GameTooltip.Hide, GameTooltip)
    end)

    return button
end

---@param frame SettingsCoreRootFrame
---@param config SettingsCoreRootPageConfig
---@return SettingsCoreLayoutFrame
local function CreateLinks(frame, config)
    RegisterLinkPopup(config.links.popupText)

    local section = CreateFrame("Frame", nil, frame, "HorizontalLayoutFrame")
    section.fixedHeight = 50
    section.spacing = 5
    section.topPadding = 25 -- Room for the title, which is not a layout child.
    section.bottomPadding = 16
    section:SetPoint("BOTTOMLEFT")

    section.Text = CreateText(section, "GameFontNormalLarge", "LEFT", config.links.title)
    section.Text:SetPoint("TOPLEFT")

    for index, link in ipairs(config.links.list) do
        local button = CreateLinkButton(section, link)
        button.layoutIndex = index
        if config.onLinkButton then
            config.onLinkButton(button)
        end
    end

    return section
end
--#endregion

---@param section {list: table[]}?
---@return boolean
local function HasItems(section)
    return section ~= nil and section.list ~= nil and #section.list > 0
end

--- Create the addon's main page in Options. Call once, before adding other pages.
---@param config SettingsCoreRootPageConfig
---@return SettingsCorePage
function SettingsCore:CreateRootPage(config)
    assert(not private.rootCategory, "[SettingsCore] The root page already exists.")

    ---@type SettingsCoreRootFrame
    local frame = CreateFrame("Frame")
    frame:Hide()

    frame.TitlePanel = CreateTitlePanel(frame, config.title)
    local previous = frame.TitlePanel

    if config.slashCommands and config.slashCommands ~= "" then
        frame.SlashCommands = CreateSlashCommands(frame, config.slashCommands)
        PlaceBelow(frame.SlashCommands, previous)
        previous = frame.SlashCommands
    end

    if HasItems(config.translators) then
        frame.Translators = CreateTranslators(frame, config.translators)
        PlaceBelow(frame.Translators, previous)
        frame.Translators:Layout()
    end

    if HasItems(config.links) then
        frame.Links = CreateLinks(frame, config)
        frame.Links:Layout()
    end

    if config.onCreated then
        config.onCreated(frame)
    end

    local category = Settings.RegisterCanvasLayoutCategory(frame, config.categoryName or config.title)
    Settings.RegisterAddOnCategory(category)
    private.rootCategory = category

    return { category = category }
end
