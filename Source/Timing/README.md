# Timing

Delays that can be restarted and cancelled, so a stale callback never runs. Use it instead of `C_Timer.After` whenever something may change before the delay ends: a frame hides, the event fires again, the player cancels.

It is not a library: no LibStub and no globals. Each addon gets a private copy through its addon table (`AddonTbl.Timing`).

**Never reference a host addon from here.**

## Integration

Load it in the TOC before the addon's own files:

```
Libs\wow-utility\Source\Timing\Include.xml
```

## Timer

One restartable delay. Create it once and keep it.

```lua
local timer = Timing.NewTimer(0.5, function(...) end)
```

| Method | Purpose |
|---|---|
| `Start(...)` | Start the delay, or start it over. The pending run is dropped. The callback gets the arguments of the last `Start`. |
| `Cancel()` | Drop the pending run. Does nothing when idle. |
| `IsActive()` | Whether a run is pending. |

Common uses:

| Need | How |
|---|---|
| Merge a burst of events | `timer:Start()` on every event. The callback runs once, after the last one. |
| Cooldown | `timer:Start()`, then check `timer:IsActive()`. The callback can be empty. |
| Ignore repeats while waiting | `if not timer:IsActive() then timer:Start() end` |
| Drop the work of a hidden frame | `timer:Cancel()` in `OnHide` |

- Only the last `Start` counts. When every call matters (e.g. events with different payloads), filter before starting, or use one timer per kind of event.
- Events that keep coming faster than the delay postpone the callback until they stop.

## Countdown

Reports the remaining time, then finishes.

```lua
local countdown = Timing.NewCountdown(1, function(remainingSec, ...)
    -- On start, then after every tick while time remains.
end, function(...)
    -- Once, when the time is up.
end)

countdown:Start(5, ...) -- Extra arguments go to both callbacks.
```

`Start` during a countdown starts it over. `Cancel()` stops it without calling anything, and can be used inside the tick callback. The duration must be positive, and is rounded up to whole ticks.
