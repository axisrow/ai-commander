-- AI Commander Mode (github.com/axisrow/ai-commander), the interface's part (lua/order.lua): the order mode and what
-- one click in it does.
-- Ctrl-G (hook/lua/keymap) toggles the mode. In it a left click on the ground is one order: the point goes to the
-- simulation by SimCallback, and the Commander of the player's army is moved there (hook/lua/SimCallbacks.lua). The
-- game's own attack ping marks the point. A click leaves the mode on for the next order; Ctrl-G or Esc ends it, as does
-- anything else that ends a command mode (a change of the selection). Nothing is selected by this: the Commander goes
-- although the player selected none of it.
local CommandMode = import('/lua/ui/game/commandmode.lua')
local Text = import('/lua/maui/text.lua').Text
local UIUtil = import('/lua/ui/uiutil.lua')

local line = 'AI Commander: click on the ground and the Commander goes there. Ctrl-G or Esc ends the order mode.'
local on = false
local banner = false

local function ShowBanner(show)
    if banner then
        banner:Destroy()
        banner = false
    end
    if not show then return end
    local frame = GetFrame(0)
    banner = Text(frame)
    banner:SetText(line)
    banner:SetFont(UIUtil.bodyFont, 14)
    -- under the top bar's middle buttons, in the middle of the screen
    banner.Top:Set(function() return frame.Top() + 64 end)
    banner.Left:Set(function() return frame.Left() + (frame.Width() - banner.Width()) / 2 end)
end

local function StartOrderMode()
    -- pingLocation and pingtype are the MFD's own ping mode's fields: its end behavior draws the game's attack ping at
    -- the click. aiCommander tells this mod's end behavior that the click is its order.
    CommandMode.StartCommandMode('ping', { aiCommander = true, pingLocation = true, pingtype = 'attack' })
end

-- One click in the order mode: the mouse still stands where it was clicked.
local function OnEnd(mode, data)
    if mode ~= 'ping' or not data or not data.aiCommander then return end
    if data.isCancel then
        on = false
        ShowBanner(false)
        return
    end
    local p = GetMouseWorldPos()
    SimCallback({ Func = 'AICommanderOrder', Args = { Position = { p[1], p[2], p[3] } } })
    if on then
        ForkThread(function()
            WaitFrames(1)
            StartOrderMode()
        end)
    end
end
CommandMode.AddEndBehavior(OnEnd)

function IsOn()
    return on
end

function Banner()
    return banner
end

function Toggle()
    on = not on
    if on then
        StartOrderMode()
        ShowBanner(true)
    else
        CommandMode.EndCommandMode(true)
        ShowBanner(false)
    end
end
