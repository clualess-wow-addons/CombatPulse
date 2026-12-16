local addonName, ns = ...

-- Saved settings, game events, the update driver and the slash command.
local DEFAULTS = { layout = "side", locked = false, scale = 1, hidden = false, damageHidden = false }
local TICK_EVERY = 1        -- s, fight-end check (Details' 1 s ticker)
local DAMAGE_REDRAW = 0.3   -- s, damage table redraw while a fight runs

local core = CreateFrame("Frame", "CombatPulseCoreFrame")
local handlers = {}
local tickElapsed, lastDamageDraw = 0, -math.huge

local function visible()
  return ns.db and not ns.db.hidden
end

local function refresh(part)
  if visible() then ns.Layout:Refresh(part) end
end

local function hideWindows()
  for _, w in pairs(ns.Layout.windows) do w:Hide() end
end

local function rosterChanged()
  ns.Roster:Rebuild()
  ns.Threat:MarkDirty()
end

local function threatChanged()
  ns.Threat:MarkDirty()
end

local function driver(_, elapsed)
  local now = GetTime()
  tickElapsed = tickElapsed + elapsed
  if tickElapsed >= TICK_EVERY then
    tickElapsed = 0
    ns.Fight:Tick()
  end
  if ns.Threat:OnUpdate(now) then refresh("threat") end
  if ns.Fight:State() == "running" and now - lastDamageDraw >= DAMAGE_REDRAW then
    lastDamageDraw = now
    refresh("damage")
  end
end

function handlers.ADDON_LOADED(name)
  if name ~= addonName then return end
  CombatPulseDB = CombatPulseDB or {}
  local db = CombatPulseDB
  for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
  db.positions = db.positions or {}
  ns.db = db

  ns.Roster:Rebuild()
  ns.Fight.onChange = function() refresh() end
  local hidden = db.hidden
  ns.Layout:Apply(db.layout)
  if hidden then
    db.hidden = true
    hideWindows()
  end

  core:UnregisterEvent("ADDON_LOADED")
  for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "UNIT_PET", "COMBAT_LOG_EVENT_UNFILTERED",
    "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "ENCOUNTER_END", "PLAYER_TARGET_CHANGED",
    "UNIT_THREAT_LIST_UPDATE" }) do
    core:RegisterEvent(event)
  end
  core:RegisterUnitEvent("UNIT_TARGET", "target")
  core:SetScript("OnUpdate", driver)
end

handlers.PLAYER_ENTERING_WORLD = rosterChanged
handlers.GROUP_ROSTER_UPDATE = rosterChanged
handlers.UNIT_PET = rosterChanged

function handlers.COMBAT_LOG_EVENT_UNFILTERED()
  -- C_CombatLog first: the old global only exists through Blizzard's deprecation shim
  local get = (C_CombatLog and C_CombatLog.GetCurrentEventInfo) or CombatLogGetCurrentEventInfo
  ns.Fight:HandleCombatLog(get())
end

function handlers.PLAYER_REGEN_ENABLED()
  ns.Fight:OnRegenEnabled()
  ns.Threat:MarkDirty()
end

function handlers.ENCOUNTER_END()
  ns.Fight:OnEncounterEnd()
end

handlers.PLAYER_REGEN_DISABLED = threatChanged
handlers.PLAYER_TARGET_CHANGED = threatChanged
handlers.UNIT_TARGET = threatChanged
handlers.UNIT_THREAT_LIST_UPDATE = threatChanged

core:SetScript("OnEvent", function(_, event, ...)
  local handler = handlers[event]
  if handler then handler(...) end
end)
core:RegisterEvent("ADDON_LOADED")

-- /cp: show or hide · /cp menu · /cp reset · /cp report [say | party | raid | guild]
SLASH_COMBATPULSE1 = "/cp"
SLASH_COMBATPULSE2 = "/combatpulse"
SlashCmdList.COMBATPULSE = function(msg)
  if not ns.db then return end
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  local report = msg:match("^report%s*(%a*)$")
  if report then
    local channels = { [""] = "SELF", say = "SAY", party = "PARTY", raid = "RAID", guild = "GUILD" }
    if channels[report] then
      ns.SendReport(channels[report])
    else
      DEFAULT_CHAT_FRAME:AddMessage("Combat Pulse: /cp report [say | party | raid | guild]")
    end
  elseif msg == "menu" then
    local W = ns.Layout.windows
    local owner = (W.main and W.main:IsShown() and W.main) or W.damage or W.main
    ns.ShowMenu(owner)
  elseif msg == "reset" then
    ns.Layout:ResetPositions()
  elseif ns.db.hidden then
    ns.db.hidden = false
    ns.Layout:Apply(ns.db.layout)
  else
    ns.db.hidden = true
    hideWindows()
  end
end
