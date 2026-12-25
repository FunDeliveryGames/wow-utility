local addonName, AddonTbl = ...

---@type SettingsCore
local SettingsCore = AddonTbl.SettingsCore
---@type SettingsCorePrivate
local private = SettingsCore.Private

-- Taint rules. Addon code must not leave taint where Blizzard's Settings code reads it: rows of Blizzard's Social page
-- then get their `C_Discord.IsUserOAuthed()` calls blocked (ADDON_ACTION_FORBIDDEN), blamed on the addon. Two leaks:
-- 1. The Settings search reads every row's `searchTags` and each matched row's `parentInitializer` without a taint
--    guard. So never call `AddSearchTags`, `SetParentInitializer` or `CreateSettingsCheckboxWithButtonInitializer`.
-- 2. Row frames are pooled by template. Setting up an addon row leaves tainted values on its frame (e.g. the
--    dropdown's selection text), which a Blizzard row reusing the frame reads. So never use `Settings.CreateCheckbox`,
--    `Settings.CreateDropdown`, `Settings.CreateSlider` or `CreateSettingsListSectionHeaderInitializer`: rows here are
--    built from the addon's own templates, which get their own pools.

--#region Types

---@class SettingsCoreRowOptions
---@field name string|fun(): string
---@field tooltip string|fun(): string|nil
---@field parent string? Key of a row above. This row is indented, and disabled while the parent's value is false.
---@field isEnabled (fun(): boolean)? With `parent`: replaces the default check of the parent's value.

---@class SettingsCoreCheckboxWithButtonOptions : SettingsCoreRowOptions
---@field buttonText string
---@field onButtonClick fun()
---@field buttonRequiresSet boolean? The button is enabled only while the checkbox is checked.

---@class (exact) SettingsCoreDropdownOption
---@field value any
---@field name string
---@field tooltip string?

---@class SettingsCoreDropdownOptions : SettingsCoreRowOptions
---@field options SettingsCoreDropdownOption[]|fun(): SettingsCoreDropdownOption[] A function is called each time the list is needed.

---@class SettingsCoreSliderOptions : SettingsCoreRowOptions
---@field min number
---@field max number
---@field step number
---@field format (fun(value: number): string)? Text of the value label. Default: the value itself.
--#endregion

--- Name suffixes of the templates each addon declares (see `README.md`).
local TEMPLATE_SUFFIX = {
    section = "SettingsListSectionHeaderTemplate",
    checkbox = "SettingsCheckboxControlTemplate",
    checkboxWithButton = "SettingsCheckboxWithButtonControlTemplate",
    dropdown = "SettingsDropdownControlTemplate",
    slider = "SettingsSliderControlTemplate"
}

---@param rowType string
---@return string
local function GetTemplate(rowType)
    local template = addonName .. TEMPLATE_SUFFIX[rowType]
    if not C_XMLUtil.GetTemplateInfo(template) then
        error(string.format("[SettingsCore] Template `%s` is missing. Declare it in the addon's XML.", template), 4)
    end
    return template
end

--- Content of an Options page. Rows are displayed in the order they are added.
---@class SettingsCorePage
---@field category table
local PageMixin = {}
private.PageMixin = PageMixin

---@param page SettingsCorePage
---@param key string
---@param name string|fun(): string
---@param valueType string
---@return table setting
local function RegisterSetting(page, key, name, valueType)
    local default = SettingsCore:GetDefault(key)
    if valueType ~= "any" and type(default) ~= valueType then
        error(string.format("[SettingsCore] `%s` must be a %s for this row.", key, valueType), 3)
    end
    assert(not private.settings[key], "[SettingsCore] Setting has two rows: " .. key)

    local save = private.saves[private.scopes[key]]
    local setting = Settings.RegisterAddOnSetting(page.category, addonName .. "_" .. key, key, save,
        type(default), name, default)
    setting:SetValueChangedCallback(function(_, value)
        private.Broadcast(key, value)
    end)
    private.settings[key] = setting

    return setting
end

---@param page SettingsCorePage
---@param initializer table
---@param options SettingsCoreRowOptions
---@return table initializer
local function AddRow(page, initializer, options)
    local parentKey = options.parent
    if parentKey then
        local parentSetting = private.settings[parentKey]
        assert(parentSetting, "[SettingsCore] Parent row must be added first: " .. parentKey)

        -- Same as `SetParentInitializer`, without its taint.
        initializer:Indent()
        initializer:AddModifyPredicate(options.isEnabled or function()
            return SettingsCore:Get(parentKey)
        end)
        initializer:AddEvaluateStateCVar(parentSetting:GetVariable())
    end

    Settings.RegisterInitializer(page.category, initializer)
    return initializer
end

---@param name string
---@return table initializer
function PageMixin:Section(name)
    local initializer = Settings.CreateElementInitializer(GetTemplate("section"), { name = name })
    Settings.RegisterInitializer(self.category, initializer)
    return initializer
end

---@param key string
---@param options SettingsCoreRowOptions
---@return table initializer
function PageMixin:Checkbox(key, options)
    local template = GetTemplate("checkbox")
    local setting = RegisterSetting(self, key, options.name, "boolean")
    return AddRow(self, Settings.CreateControlInitializer(template, setting, nil, options.tooltip), options)
end

--- The button's text is not searchable, the setting's name is.
---@param key string
---@param options SettingsCoreCheckboxWithButtonOptions
---@return table initializer
function PageMixin:CheckboxWithButton(key, options)
    local template = GetTemplate("checkboxWithButton")
    local setting = RegisterSetting(self, key, options.name, "boolean")

    local data = Settings.CreateSettingInitializerData(setting, nil, options.tooltip)
    data.buttonText = options.buttonText
    data.OnButtonClick = options.onButtonClick
    data.clickRequiresSet = options.buttonRequiresSet == true

    return AddRow(self, Settings.CreateSettingInitializer(template, data), options)
end

---@param key string
---@param options SettingsCoreDropdownOptions
---@return table initializer
function PageMixin:Dropdown(key, options)
    assert(options.options, "[SettingsCore] Dropdown requires `options`: " .. key)
    local template = GetTemplate("dropdown")
    local setting = RegisterSetting(self, key, options.name, "any")

    local function GetOptions()
        local list = options.options
        if type(list) == "function" then
            list = list()
        end

        local container = Settings.CreateControlTextContainer()
        for _, option in ipairs(list) do
            container:Add(option.value, option.name, option.tooltip)
        end
        return container:GetData()
    end

    return AddRow(self, Settings.CreateControlInitializer(template, setting, GetOptions, options.tooltip), options)
end

---@param key string
---@param options SettingsCoreSliderOptions
---@return table initializer
function PageMixin:Slider(key, options)
    local template = GetTemplate("slider")
    local setting = RegisterSetting(self, key, options.name, "number")

    local sliderOptions = Settings.CreateSliderOptions(options.min, options.max, options.step)
    sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, options.format)

    return AddRow(self, Settings.CreateControlInitializer(template, setting, sliderOptions, options.tooltip), options)
end
