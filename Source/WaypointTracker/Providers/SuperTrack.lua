local _, AddonTbl = ...

---@type WaypointTracker
local WaypointTracker = AddonTbl.WaypointTracker

--#region Constants

--- The game may round the coordinates of the user waypoint.
---@type number
local COORDINATES_TOLERANCE = 0.0005
--#endregion

--- Blizzard's own navigation. Always available.
--- A POI is tracked directly. Coordinates use the user waypoint (the player's map pin): there is only one in the game,
--- so a new one replaces it.
---@class (exact) WaypointSuperTrackProvider : WaypointProvider
local Provider = {
    id = WaypointTracker.Provider.SuperTrack,
    name = "SuperTrack"
}

---@param self WaypointSuperTrackProvider
function Provider:IsAvailable()
    return true
end

---@param self WaypointSuperTrackProvider
---@param data WaypointData
---@return boolean
function Provider:Set(data)
    if data.poiID then
        C_SuperTrack.SetSuperTrackedMapPin(Enum.SuperTrackingMapPinType.AreaPOI, data.poiID)
        return true
    end

    if not C_Map.CanSetUserWaypointOnMap(data.mapID) then
        return false
    end

    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(data.mapID, data.x, data.y))
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    return true
end

---@param self WaypointSuperTrackProvider
---@param data WaypointData
function Provider:Clear(data)
    if data.poiID then
        C_SuperTrack.ClearSuperTrackedMapPin()
    else
        C_SuperTrack.SetSuperTrackedUserWaypoint(false)
        C_Map.ClearUserWaypoint()
    end
end

---@param self WaypointSuperTrackProvider
---@param data WaypointData
---@return boolean
function Provider:IsActive(data)
    if data.poiID then
        local pinType, pinID = C_SuperTrack.GetSuperTrackedMapPin()
        return pinType == Enum.SuperTrackingMapPinType.AreaPOI and pinID == data.poiID
    end

    local point = C_SuperTrack.IsSuperTrackingUserWaypoint() and C_Map.GetUserWaypoint()
    if not point then
        return false
    end

    return point.uiMapID == data.mapID
        and math.abs(point.position.x - data.x) < COORDINATES_TOLERANCE
        and math.abs(point.position.y - data.y) < COORDINATES_TOLERANCE
end

---@param self WaypointSuperTrackProvider
---@param onChanged fun()
function Provider:Watch(onChanged)
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("SUPER_TRACKING_CHANGED")
    frame:SetScript("OnEvent", function()
        onChanged()
    end)
end

WaypointTracker:RegisterProvider(Provider)
