local addonName, AddonTbl = ...

---@type WaypointTracker
local WaypointTracker = AddonTbl.WaypointTracker

--#region Constants

--- Id of the addon's group. The addon's folder name: unique, and stable between sessions.
---@type string
local GROUP_ID = addonName

--- MapPinEnhanced saves changes with a delay (0.5 s after the last one, then in batches).
--- Until then its saved data is outdated.
---@type number
local SAVE_DELAY_SEC = 2
--#endregion

--- A change made by this provider, which may not be saved by MapPinEnhanced yet.
---@class (exact) WaypointMPEChange
---@field pinID string? `nil`: the pin was deleted.
---@field expires number `GetTime()` from which the saved data is up to date.

--- [MapPinEnhanced](https://www.curseforge.com/wow/addons/mappinenhanced) 4.0 or newer.
---
--- Pins are kept in the addon's own group, the only place where its API can delete them. They are saved by
--- MapPinEnhanced, so they stay after a reload.
---
--- The API can't tell whether a pin exists. It's read from the saved data of the group instead.
---@class (exact) WaypointMPEProvider : WaypointProvider
---@field changes table<any, WaypointMPEChange> Recent changes by `WaypointData.key`.
local Provider = {
    id = WaypointTracker.Provider.MapPinEnhanced,
    name = "MapPinEnhanced",
    changes = {}
}

--- The addon's group. Registered every time: that returns the existing group, or a new one if the player deleted it.
--- An existing group keeps its icon: MapPinEnhanced uses `icon` only for a new group, and the player can change it.
---@return table group
local function GetGroup()
    return MapPinEnhanced.RegisterGroup({
        groupID = GROUP_ID,
        source = addonName,
        name = WaypointTracker:GetTitle(),
        icon = WaypointTracker:GetIcon()
    })
end

--- Find a pin in the saved data of the addon's group.
---@param title string
---@return string? pinID
local function FindSavedPin(title)
    local groups = type(MapPinEnhancedDB) == "table" and MapPinEnhancedDB.groups
    local group = type(groups) == "table" and groups[GROUP_ID]
    if type(group) ~= "table" then
        return nil
    end

    for _, pin in ipairs(group.pins or {}) do
        if pin.title == title then
            return pin.pinID
        end
    end

    -- Pins of a group hidden by the player. The archive also has pins which were cleared but can be restored.
    for pinID, archived in pairs(group.pinArchive or {}) do
        if archived.state == "hidden" and archived.data and archived.data.title == title then
            return pinID
        end
    end

    return nil
end

---@param self WaypointMPEProvider
---@param data WaypointData
---@return string? pinID
function Provider:FindPin(data)
    local change = self.changes[data.key]
    if change then
        if GetTime() < change.expires then
            return change.pinID
        end
        self.changes[data.key] = nil
    end

    return FindSavedPin(data.title)
end

---@param self WaypointMPEProvider
---@param key any
---@param pinID string?
function Provider:RememberChange(key, pinID)
    self.changes[key] = { pinID = pinID, expires = GetTime() + SAVE_DELAY_SEC }
end

---@param self WaypointMPEProvider
---@return boolean
function Provider:IsAvailable()
    return type(MapPinEnhanced) == "table" and type(MapPinEnhanced.RegisterGroup) == "function"
end

---@param self WaypointMPEProvider
---@param data WaypointData
---@return boolean
function Provider:Set(data)
    local x, y = WaypointTracker:GetPosition(data)
    if not (x and y) then
        return false
    end

    local pinID = GetGroup():AddPin({
        mapID = data.mapID,
        x = x,
        y = y,
        title = data.title,
        texture = data.atlas,
        usesAtlas = data.atlas ~= nil or nil,
        setTracked = true
    })
    if not pinID then
        return false
    end

    self:RememberChange(data.key, pinID)
    return true
end

---@param self WaypointMPEProvider
---@param data WaypointData
function Provider:Clear(data)
    local pinID = self:FindPin(data)
    if pinID and GetGroup():DeletePin(pinID) then
        self:RememberChange(data.key, nil)
    end
end

---@param self WaypointMPEProvider
---@param data WaypointData
---@return boolean
function Provider:IsActive(data)
    return self:FindPin(data) ~= nil
end

--- MapPinEnhanced has no public callbacks. Its tracked pin is shown with SuperTrack, so reaching or removing it changes
--- the super tracking. Removing a pin which isn't tracked is noticed only on the next `IsActive`.
---@param self WaypointMPEProvider
---@param onChanged fun()
function Provider:Watch(onChanged)
    local isPending = false

    local frame = CreateFrame("Frame")
    frame:RegisterEvent("SUPER_TRACKING_CHANGED")
    frame:SetScript("OnEvent", function()
        if isPending then
            return
        end

        isPending = true
        C_Timer.After(SAVE_DELAY_SEC, function()
            isPending = false
            onChanged()
        end)
    end)
end

WaypointTracker:RegisterProvider(Provider)
