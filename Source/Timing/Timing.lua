local _, AddonTbl = ...

--- Timing: delays that can be restarted and cancelled, so a stale callback never runs. Shared by several addons.
---
--- This folder must never reference the host addon. See `README.md`.

--- Public interface. Exported as `AddonTbl.Timing`: private to the addon, so every addon has its own copy.
---@class Timing
local Timing = {}
AddonTbl.Timing = Timing

--#region Timer

--- One restartable delay. At most one run is pending at any time.
---@class (exact) TimingTimer
---@field private delaySec number
---@field private onElapsed fun() Built once, so `Start` doesn't create a closure.
---@field private handle table? Pending C_Timer handle. `nil` when idle.
---@field private args table? Arguments of the pending run, with their count in `n`.
---@field Start fun(self: TimingTimer, ...: any)
---@field Cancel fun(self: TimingTimer)
---@field IsActive fun(self: TimingTimer): boolean
local TimerMixin = {}
local TimerMeta = { __index = TimerMixin }

--- Start the delay. If it's already running, the pending run is dropped and the delay starts over.
---@param self TimingTimer
---@param ... any Passed to the callback.
function TimerMixin:Start(...)
    self:Cancel()

    self.args = { n = select("#", ...), ... }
    self.handle = C_Timer.NewTimer(self.delaySec, self.onElapsed)
end

--- Drop the pending run, if any.
---@param self TimingTimer
function TimerMixin:Cancel()
    if self.handle then
        self.handle:Cancel()
    end
    self.handle = nil
    self.args = nil
end

--- Whether a run is pending. `false` inside the callback, unless it has restarted the timer.
---@param self TimingTimer
---@return boolean
function TimerMixin:IsActive()
    return self.handle ~= nil
end

--- Create an idle timer.
---@param delaySec number
---@param callback fun(...: any) Receives the arguments of the last `Start`.
---@return TimingTimer
function Timing.NewTimer(delaySec, callback)
    assert(type(delaySec) == "number", "Timing.NewTimer: `delaySec` must be a number")
    assert(type(callback) == "function", "Timing.NewTimer: `callback` must be a function")

    local timer = setmetatable({ delaySec = delaySec }, TimerMeta)
    timer.onElapsed = function()
        local args = timer.args
        -- Cleared first: the callback may restart the timer, and its error must not leave the timer active.
        timer.handle = nil
        timer.args = nil

        callback(unpack(args, 1, args.n))
    end

    return timer
end
--#endregion

--#region Countdown

--- A cancellable countdown that reports the remaining time.
---@class (exact) TimingCountdown
---@field private remainingSec number
---@field private timer TimingTimer Runs one tick at a time.
---@field private onTick fun(remainingSec: number, ...: any)
---@field Start fun(self: TimingCountdown, durationSec: number, ...: any)
---@field Cancel fun(self: TimingCountdown)
---@field IsActive fun(self: TimingCountdown): boolean
local CountdownMixin = {}
local CountdownMeta = { __index = CountdownMixin }

--- Start the countdown. If it's already running, it starts over. `onTick` is called right away with the full duration.
---@param self TimingCountdown
---@param durationSec number Must be positive. Rounded up to whole ticks.
---@param ... any Passed to both callbacks.
function CountdownMixin:Start(durationSec, ...)
    assert(type(durationSec) == "number" and durationSec > 0, "Timing: countdown `durationSec` must be a positive number")

    self.remainingSec = durationSec
    -- The next tick is scheduled before `onTick`, so `onTick` can cancel it.
    self.timer:Start(...)
    self.onTick(durationSec, ...)
end

--- Stop the countdown. Neither callback is called.
---@param self TimingCountdown
function CountdownMixin:Cancel()
    self.timer:Cancel()
end

--- `false` inside `onFinish`.
---@param self TimingCountdown
---@return boolean
function CountdownMixin:IsActive()
    return self.timer:IsActive()
end

--- Create an idle countdown.
---@param tickSec number
---@param onTick fun(remainingSec: number, ...: any) Called on start and after every tick while time remains.
---@param onFinish fun(...: any) Called once when the time is up.
---@return TimingCountdown
function Timing.NewCountdown(tickSec, onTick, onFinish)
    assert(type(tickSec) == "number" and tickSec > 0, "Timing.NewCountdown: `tickSec` must be a positive number")
    assert(type(onTick) == "function", "Timing.NewCountdown: `onTick` must be a function")
    assert(type(onFinish) == "function", "Timing.NewCountdown: `onFinish` must be a function")

    local countdown = setmetatable({ remainingSec = 0, onTick = onTick }, CountdownMeta)
    countdown.timer = Timing.NewTimer(tickSec, function(...)
        local remainingSec = countdown.remainingSec - tickSec
        if remainingSec > 0 then
            countdown:Start(remainingSec, ...)
        else
            onFinish(...)
        end
    end)

    return countdown
end
--#endregion
