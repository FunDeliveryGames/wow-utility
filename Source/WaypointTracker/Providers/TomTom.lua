local _, AddonTbl = ...

---@type WaypointTracker
local WaypointTracker = AddonTbl.WaypointTracker

--#region Constants

--- Distance to the waypoint, in yards, at which TomTom removes it.
---@type number
local CLEAR_DISTANCE = 10
--#endregion

--- [TomTom](https://www.curseforge.com/wow/addons/tomtom). Waypoints last until a reload.
---@class (exact) WaypointTomTomProvider : WaypointProvider
---@field waypoints table<any, table> TomTom waypoints by `WaypointData.key`.
local Provider = {
    id = WaypointTracker.Provider.TomTom,
    name = "TomTom",
    waypoints = {}
}

---@param self WaypointTomTomProvider
---@return boolean
function Provider:IsAvailable()
    return type(TomTom) == "table" and type(TomTom.AddWaypoint) == "function"
end

---@param self WaypointTomTomProvider
---@param data WaypointData
---@return boolean
function Provider:Set(data)
    local x, y = WaypointTracker:GetPosition(data)
    if not (x and y) then
        return false
    end

    -- Without `callbacks`, TomTom adds its own. They keep the waypoint if it was set within the clear distance,
    -- or if the player flies over it.
    local waypoint = TomTom:AddWaypoint(data.mapID, x, y, {
        title = data.title,
        from = WaypointTracker:GetTitle(),
        persistent = false,
        cleardistance = CLEAR_DISTANCE
    })
    self.waypoints[data.key] = waypoint

    return waypoint ~= nil
end

---@param self WaypointTomTomProvider
---@param data WaypointData
function Provider:Clear(data)
    local waypoint = self.waypoints[data.key]
    self.waypoints[data.key] = nil

    if waypoint then
        TomTom:RemoveWaypoint(waypoint)
    end
end

---@param self WaypointTomTomProvider
---@param data WaypointData
---@return boolean
function Provider:IsActive(data)
    local waypoint = self.waypoints[data.key]
    return waypoint ~= nil and TomTom:IsValidWaypoint(waypoint)
end

---@param self WaypointTomTomProvider
---@param onChanged fun()
function Provider:Watch(onChanged)
    -- Older versions have no callbacks.
    if type(TomTom.RegisterCallback) ~= "function" then
        return
    end

    TomTom.RegisterCallback(self, "WaypointRemoved", function(_, removed)
        for key, waypoint in pairs(self.waypoints) do
            if waypoint == removed then
                self.waypoints[key] = nil
                onChanged()
                return
            end
        end
    end)
end

WaypointTracker:RegisterProvider(Provider)
