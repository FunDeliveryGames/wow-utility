local addonName, AddonTbl = ...

--- SettingsCore: saved variables and Blizzard Options integration, shared by several addons.
---
--- This folder must never reference the host addon (its namespace, saves, logger, config, localization).
--- Everything addon-specific is injected. See `README.md`.

--#region Types

---@alias SettingsCoreScope "account"|"character"

---@class (exact) SettingsCoreSaveOptions
---@field global string Name of the SavedVariables table declared in the TOC.
---@field defaults table<string, any> Default value of every key. Keys missing here are removed from the save.
---@field migrate fun(save: table)? Called once the save has all its keys. Adjust loaded values here.

---@class (exact) SettingsCoreOptions
---@field account SettingsCoreSaveOptions?
---@field character SettingsCoreSaveOptions?
---@field changeEvent string EventRegistry event triggered on every change. Payload: `key, value, scope`.

--- State shared by the files of this folder. Not for the host addon.
---@class (exact) SettingsCorePrivate
---@field addonName string
---@field changeEvent string?
---@field saves table<SettingsCoreScope, table>
---@field defaults table<SettingsCoreScope, table>
---@field scopes table<string, SettingsCoreScope> Scope of every key.
---@field settings table<string, table> Blizzard setting objects of the keys displayed in Options.
---@field rootCategory table?
---@field Broadcast fun(key: string, value: any)
---@field PageMixin SettingsCorePage Set in `Rows.lua`.
--#endregion

local private = {
    addonName = addonName,
    changeEvent = nil,
    saves = {},
    defaults = {},
    scopes = {},
    settings = {},
    rootCategory = nil
}

--- Public interface. Exported as `AddonTbl.SettingsCore`: private to the addon, so every addon has its own copy.
---@class SettingsCore
---@field Private SettingsCorePrivate Shared by the files of this folder. Not for the host addon.
local SettingsCore = { Private = private }
AddonTbl.SettingsCore = SettingsCore

---@param value any
---@return any # Tables are copied deeply, so a save never shares a table with its defaults.
local function Copy(value)
    if type(value) ~= "table" then
        return value
    end

    local copy = {}
    for key, child in pairs(value) do
        copy[key] = Copy(child)
    end
    return copy
end

---@param key string
---@return SettingsCoreScope
local function GetScope(key)
    local scope = private.scopes[key]
    if not scope then
        error(string.format("[SettingsCore] %s: unknown setting `%s`, or saves are not initialized.",
            addonName, tostring(key)), 3)
    end
    return scope
end

---@param scope SettingsCoreScope
---@param options SettingsCoreSaveOptions
local function InitSave(scope, options)
    local defaults = options.defaults

    for key in pairs(defaults) do
        if private.scopes[key] then
            error(string.format("[SettingsCore] %s: key `%s` is used in both saves.", addonName, tostring(key)), 3)
        end
        private.scopes[key] = scope
    end

    local save = _G[options.global]
    if type(save) ~= "table" then
        save = {}
        _G[options.global] = save
    end

    for key, value in pairs(defaults) do
        if save[key] == nil then
            save[key] = Copy(value)
        end
    end
    for key in pairs(save) do
        if defaults[key] == nil then
            save[key] = nil
        end
    end

    private.saves[scope] = save
    private.defaults[scope] = defaults

    if options.migrate then
        options.migrate(save)
    end
end

--- Create or update the saves. Call once on ADDON_LOADED, before anything reads a setting.
---@param options SettingsCoreOptions
function SettingsCore:InitSaves(options)
    assert(not private.changeEvent, "[SettingsCore] InitSaves is called twice.")
    assert(type(options.changeEvent) == "string", "[SettingsCore] `changeEvent` is required.")

    private.changeEvent = options.changeEvent
    if options.account then
        InitSave("account", options.account)
    end
    if options.character then
        InitSave("character", options.character)
    end
end

--- Notify the addon about a change. The only place that does it.
---@param key string
---@param value any
function private.Broadcast(key, value)
    EventRegistry:TriggerEvent(private.changeEvent, key, value, private.scopes[key])
end

--- Current value. Tables are returned by reference: replace them with `Set`, so listeners are notified.
---@param key string
---@return any
function SettingsCore:Get(key)
    return private.saves[GetScope(key)][key]
end

--- A fresh copy of the default value.
---@param key string
---@return any
function SettingsCore:GetDefault(key)
    return Copy(private.defaults[GetScope(key)][key])
end

--- Change a value and notify listeners once. Does nothing if the value is the same (tables always count as changed).
---@param key string
---@param value any
function SettingsCore:Set(key, value)
    local scope = GetScope(key)
    local expectedType = type(private.defaults[scope][key])
    if type(value) ~= expectedType then
        error(string.format("[SettingsCore] %s: `%s` requires %s, got %s.",
            addonName, key, expectedType, type(value)), 2)
    end

    local save = private.saves[scope]
    if expectedType ~= "table" and save[key] == value then
        return
    end

    local setting = private.settings[key]
    if setting then
        setting:SetValue(value) -- Writes the save, updates the Options row, and broadcasts from its callback.
    else
        save[key] = value
        private.Broadcast(key, value)
    end
end

---@param key string
function SettingsCore:ResetToDefault(key)
    self:Set(key, self:GetDefault(key))
end
