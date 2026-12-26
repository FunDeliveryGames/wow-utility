local _, AddonTbl = ...

--- WaypointTracker: sets, clears and checks waypoints through Blizzard's SuperTrack, TomTom or MapPinEnhanced.
--- Shared by several addons.
---
--- This folder must never reference the host addon (its namespace, saved variables, logger, config). Everything
--- addon-specific is injected through `Init` or passed with the waypoint data. See `README.md`.

--#region Constants

---@type string
local LOG_PREFIX = "[WaypointTracker] "
--#endregion

--#region Types

--- Stable id of a provider (`WaypointTracker.Provider`).
---@alias WaypointProviderId number

--- Fields shared by both kinds of waypoints.
---@class WaypointBase
---@field key any Identifies the waypoint within the addon. The same place must always use the same key.
---@field title string Shown by the provider. Must be unique within the addon: MapPinEnhanced pins are found by it after a reload.
---@field mapID number? [uiMapID](https://warcraft.wiki.gg/wiki/UiMapID) the target is on. Required for coordinates, and for a POI in every provider but SuperTrack.
---@field atlas string? Icon, for the providers which support one.

--- Waypoint to an area POI.
---@class WaypointPoiData : WaypointBase
---@field poiID number [areaPoiID](https://wago.tools/db2/areapoi) on `mapID`.

--- Waypoint to a point on a map.
---@class WaypointCoordinatesData : WaypointBase
---@field x number Between 0 and 1.
---@field y number Between 0 and 1.

--- A waypoint has exactly one target: a POI or coordinates. Every provider supports both.
---@alias WaypointData WaypointPoiData|WaypointCoordinatesData

--- Contract implemented by each provider (`Providers`). `data` is already validated, and errors are caught and logged.
---@class WaypointProvider
---@field id WaypointProviderId
---@field name string
---@field IsAvailable fun(self: WaypointProvider): boolean The addon is loaded and exposes the API the provider needs.
---@field Set fun(self: WaypointProvider, data: WaypointData): boolean Returns whether the waypoint was set. Called only when it isn't active.
---@field Clear fun(self: WaypointProvider, data: WaypointData) Called only when the waypoint is active.
---@field IsActive fun(self: WaypointProvider, data: WaypointData): boolean Whether this waypoint is set now. Must not have side effects.
---@field Watch fun(self: WaypointProvider, onChanged: fun())? Report changes made outside the addon (the player reaches or removes the waypoint). Called once.

--- Injected by the host addon on `Init`.
---@class WaypointTrackerOptions
---@field title string Name of the addon shown by the providers. At most 32 characters.
---@field icon string|number? Icon of the addon (texture path or file ID), for the providers which support one.
---@field provider WaypointProviderId? Default: SuperTrack.
---@field changeEvent string? `EventRegistry` event triggered when a waypoint may have changed. No payload.
---@field log fun(message: string)? Debug output. Messages are already formatted. Default: none.
--#endregion

--#region Private data

---@class (exact) WaypointTrackerPrivate
---@field providers table<WaypointProviderId, WaypointProvider>
---@field watched table<WaypointProviderId, boolean> Providers with `Watch` already called.
---@field selected WaypointProvider?
---@field title string
---@field icon string|number?
---@field changeEvent string?
---@field log fun(message: string)?
local private = {
    providers = {},
    watched = {},
    selected = nil,
    title = "",
    icon = nil,
    changeEvent = nil,
    log = nil
}

---@param message string Format string.
---@param ... any
local function Log(message, ...)
    local log = private.log
    if not log then
        return
    end

    local ok, formatted = pcall(string.format, message, ...)
    pcall(log, LOG_PREFIX .. (ok and formatted or tostring(message)))
end

local function NotifyChanged()
    if private.changeEvent then
        EventRegistry:TriggerEvent(private.changeEvent)
    end
end

--- Call a provider method. Providers depend on other addons, so an error there must not break the caller.
---@param provider WaypointProvider
---@param method string
---@param ... any
---@return any result `nil` if the method failed.
local function Call(provider, method, ...)
    local ok, result = pcall(provider[method], provider, ...)
    if not ok then
        Log("%s: `%s` failed: %s", provider.name, method, tostring(result))
        return nil
    end

    return result
end

--- The selected provider. Raises an error if the data is invalid.
---@param data WaypointData
---@return WaypointProvider
local function Prepare(data)
    assert(private.selected, "WaypointTracker: call `Init` first")
    assert(type(data) == "table", "WaypointTracker: `data` must be a table")
    assert(data.key ~= nil, "WaypointTracker: `data.key` is required")
    assert(type(data.title) == "string", "WaypointTracker: `data.title` must be a string")

    if data.poiID ~= nil then
        assert(data.x == nil and data.y == nil, "WaypointTracker: `data` must have either `poiID` or `x, y`, not both")
    else
        assert(type(data.x) == "number" and type(data.y) == "number",
            "WaypointTracker: `data` must have either `poiID` or `x, y`")
        assert(type(data.mapID) == "number", "WaypointTracker: `data.mapID` is required for coordinates")
    end

    return private.selected
end
--#endregion

--- Public interface. Exported as `AddonTbl.WaypointTracker`: private to the addon, so every addon has its own copy.
---@class (exact) WaypointTracker
---@field Provider table<string, WaypointProviderId>
local WaypointTracker = {
    --- Addons store these values in their saves: never change them.
    Provider = {
        SuperTrack = 1,
        TomTom = 2,
        MapPinEnhanced = 3
    }
}
AddonTbl.WaypointTracker = WaypointTracker

--#region Providers

---@param self WaypointTracker
---@param provider WaypointProvider
function WaypointTracker:RegisterProvider(provider)
    private.providers[provider.id] = provider
end

--- Whether a provider can be used. Can be called before `Init`, once the optional dependencies are loaded.
---@param self WaypointTracker
---@param id WaypointProviderId
---@return boolean
function WaypointTracker:IsAvailable(id)
    local provider = private.providers[id]
    return provider ~= nil and Call(provider, "IsAvailable") == true
end

--- Select the provider used from now on. Waypoints set with the previous one stay in it.
---@param self WaypointTracker
---@param id WaypointProviderId? SuperTrack is used if the provider is not available.
function WaypointTracker:SetProvider(id)
    if not (id and self:IsAvailable(id)) then
        id = self.Provider.SuperTrack
    end

    local provider = private.providers[id]
    if provider == private.selected then
        return
    end
    private.selected = provider

    if provider.Watch and not private.watched[id] then
        private.watched[id] = true
        Call(provider, "Watch", function()
            if private.selected == provider then
                NotifyChanged()
            end
        end)
    end

    NotifyChanged()
end

---@param self WaypointTracker
---@return WaypointProviderId?
function WaypointTracker:GetProvider()
    return private.selected and private.selected.id
end

--- Call once on ADDON_LOADED or later.
---@param self WaypointTracker
---@param options WaypointTrackerOptions
function WaypointTracker:Init(options)
    assert(type(options) == "table" and type(options.title) == "string",
        "WaypointTracker:Init: `options.title` must be a string")

    private.title = options.title
    private.icon = options.icon
    private.changeEvent = options.changeEvent
    private.log = type(options.log) == "function" and options.log or nil

    self:SetProvider(options.provider)
end
--#endregion

--#region Waypoints

--- Whether the waypoint is set in the selected provider.
---@param self WaypointTracker
---@param data WaypointData
---@return boolean
function WaypointTracker:IsActive(data)
    return Call(Prepare(data), "IsActive", data) == true
end

---@param self WaypointTracker
---@param data WaypointData
---@return boolean isSet `false` if it could not be set, e.g. the POI is not on the map.
function WaypointTracker:Set(data)
    local provider = Prepare(data)
    if self:IsActive(data) then
        return true
    end

    if Call(provider, "Set", data) ~= true then
        Log("%s: could not set a waypoint to `%s`", provider.name, data.title)
        return false
    end

    NotifyChanged()
    return true
end

--- Does nothing if the waypoint is not active, so a waypoint to another place is never removed.
---@param self WaypointTracker
---@param data WaypointData
function WaypointTracker:Clear(data)
    local provider = Prepare(data)
    if not self:IsActive(data) then
        return
    end

    Call(provider, "Clear", data)
    NotifyChanged()
end

---@param self WaypointTracker
---@param data WaypointData
function WaypointTracker:Toggle(data)
    if self:IsActive(data) then
        self:Clear(data)
    else
        self:Set(data)
    end
end
--#endregion

--#region Helpers for providers

--- Position of the target, for the providers which only support coordinates.
---@param self WaypointTracker
---@param data WaypointData
---@return number? x Between 0 and 1. `nil` if the POI is not on the map.
---@return number? y
function WaypointTracker:GetPosition(data)
    if data.poiID == nil then
        return data.x, data.y
    end

    local poiInfo = data.mapID and C_AreaPoiInfo.GetAreaPOIInfo(data.mapID, data.poiID)
    local position = poiInfo and poiInfo.position
    if not position then
        return nil
    end

    return position.x, position.y
end

--- Name of the host addon.
---@param self WaypointTracker
---@return string
function WaypointTracker:GetTitle()
    return private.title
end

--- Icon of the host addon.
---@param self WaypointTracker
---@return string|number? icon Texture path or file ID.
function WaypointTracker:GetIcon()
    return private.icon
end
--#endregion
