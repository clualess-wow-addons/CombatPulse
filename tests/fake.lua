-- Fake WoW client for offline tests. The fakes read F.world, which F.reset() replaces with a fresh world.
-- World layout:
--   units[token] = { guid, name, class, exists, combat, friend, reaction, assist, dead,
--                    threat = { [mobGUID] = { pct, value, tanking } } }
--   (point two tokens at the same table for aliases, e.g. units.raid3 = units.player)
--   inRaid, numGroup (party: members besides you; raid: everyone), instanceType ("none"/"party"/"raid"/...),
--   now, auras[spellId] = true (your buffs), lockdown, cvars, tooltips[guid] = line-2 text, scans,
--   frames (count of CreateFrame calls)
local F = {}

function F.reset()
  F.sent, F.printed = {}, {}
  F.world = {
    units = {}, inRaid = false, numGroup = 0, instanceType = "none", now = 100,
    auras = {}, lockdown = false, cvars = { colorblindMode = "0" }, tooltips = {}, scans = 0, frames = 0,
  }
end
F.reset()

local function u(token) return token and F.world.units[token] end

-- ---------- bit library (WoW has bit.band; Lua 5.3+ uses operators) ----------
bit = {
  band = function(a, b) return a & b end,
  bor = function(a, b) return a | b end,
}

wipe = function(t) for k in pairs(t) do t[k] = nil end return t end

-- ---------- time, units, group ----------
GetTime = function() return F.world.now end
time = function() return math.floor(F.world.now) end
UnitGUID = function(t) local x = u(t) return x and x.exists ~= false and x.guid or nil end
UnitName = function(t) local x = u(t) if x and x.exists ~= false then return x.name end end
UnitClass = function(t) local x = u(t) if x and x.exists ~= false then return x.class, x.class end end
UnitExists = function(t) local x = u(t) return x ~= nil and x.exists ~= false end
UnitIsDeadOrGhost = function(t) local x = u(t) return x ~= nil and x.dead == true end
UnitAffectingCombat = function(t) local x = u(t) return x ~= nil and x.combat == true end
InCombatLockdown = function() return F.world.lockdown == true end
UnitIsFriend = function(_, t) local x = u(t) return x ~= nil and x.friend ~= false end
UnitReaction = function(_, t) local x = u(t) if x then return x.reaction or (x.friend ~= false and 5 or 2) end end
UnitCanAssist = function(_, t) local x = u(t) return x ~= nil and x.friend ~= false and x.assist ~= false end
UnitCanAttack = function(_, t) local x = u(t) return x ~= nil and x.friend == false end
UnitIsUnit = function(a, b) local x, y = u(a), u(b) return x ~= nil and y ~= nil and x.guid == y.guid end
IsInRaid = function() return F.world.inRaid end
IsInGroup = function() return F.world.inRaid or F.world.numGroup > 0 end
GetNumGroupMembers = function() if F.world.inRaid then return F.world.numGroup end return F.world.numGroup > 0 and F.world.numGroup + 1 or 0 end
GetNumSubgroupMembers = function() return F.world.inRaid and 0 or F.world.numGroup end
IsInInstance = function() local t = F.world.instanceType return t ~= "none", t end
UnitDetailedThreatSituation = function(t, mob)
  local x, m = u(t), u(mob)
  if not x or not m or x.exists == false or m.exists == false or m.friend ~= false then return nil end
  local th = x.threat and x.threat[m.guid]
  if not th then return nil end
  return th.tanking or false, th.tanking and 3 or 0, th.pct, th.pct, th.value
end
C_UnitAuras = { GetPlayerAuraBySpellID = function(id) if F.world.auras[id] then return { spellId = id } end end }
GetCVar = function(k) return F.world.cvars[k] end

-- ---------- constants ----------
COMBATLOG_OBJECT_AFFILIATION_MINE = 0x00000001
COMBATLOG_OBJECT_AFFILIATION_PARTY = 0x00000002
COMBATLOG_OBJECT_AFFILIATION_RAID = 0x00000004
COMBATLOG_OBJECT_AFFILIATION_OUTSIDER = 0x00000008
COMBATLOG_OBJECT_REACTION_FRIENDLY = 0x00000010
COMBATLOG_OBJECT_REACTION_NEUTRAL = 0x00000020
COMBATLOG_OBJECT_REACTION_HOSTILE = 0x00000040
COMBATLOG_OBJECT_CONTROL_PLAYER = 0x00000100
COMBATLOG_OBJECT_CONTROL_NPC = 0x00000200
COMBATLOG_OBJECT_TYPE_PLAYER = 0x00000400
COMBATLOG_OBJECT_TYPE_NPC = 0x00000800
COMBATLOG_OBJECT_TYPE_PET = 0x00001000
COMBATLOG_OBJECT_TYPE_GUARDIAN = 0x00002000
COMBATLOG_OBJECT_TYPE_OBJECT = 0x00004000
UNITNAME_TITLE_PET = "%s's Pet"
UNITNAME_TITLE_COMPANION = "%s's Companion"
UNITNAME_TITLE_GUARDIAN = "%s's Guardian"
UNITNAME_TITLE_MINION = "%s's Minion"
UNITNAME_TITLE_CHARM = "%s's Minion"
UNITNAME_TITLE_CREATION = "%s's Creation"
PET_TYPE_PET = "Pet"
PET_TYPE_DEMON = "Demon"
RAID_CLASS_COLORS = {
  WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, ROGUE = { r = 1.00, g = 0.96, b = 0.41 },
  MAGE = { r = 0.25, g = 0.78, b = 0.92 }, WARLOCK = { r = 0.53, g = 0.53, b = 0.93 },
  HUNTER = { r = 0.67, g = 0.83, b = 0.45 }, PRIEST = { r = 1.00, g = 1.00, b = 1.00 },
  PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, DRUID = { r = 1.00, g = 0.49, b = 0.04 },
  SHAMAN = { r = 0.00, g = 0.44, b = 0.87 },
}

CreateColor = function(r, g, b, a)
  return { r = r, g = g, b = b, a = a or 1, GetRGBA = function(c) return c.r, c.g, c.b, c.a end }
end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

SlashCmdList = {}
-- the combat-log payload the next COMBAT_LOG_EVENT_UNFILTERED returns
F.cleu = {}
CombatLogGetCurrentEventInfo = function() return table.unpack(F.cleu, 1, F.cleu.n or #F.cleu) end
-- context menus: F.menu is the recorded root of the last menu opened
local function menuNode(kind, text, a, b)
  local node = { kind = kind, text = text, a = a, b = b, children = {} }
  for _, k in ipairs({ "Title", "Checkbox", "Radio", "Button", "Divider" }) do
    node["Create" .. k] = function(self, t, x, y)
      local child = menuNode(k, t, x, y)
      self.children[#self.children + 1] = child
      return child
    end
  end
  return node
end
MenuUtil = { CreateContextMenu = function(owner, generator)
  F.menu = menuNode("Root")
  generator(owner, F.menu)
end }
function F.findMenu(node, text)
  if node.text == text then return node end
  for _, c in ipairs(node.children) do local hit = F.findMenu(c, text) if hit then return hit end end
end

-- chat: F.sent = { {text, channel}, ... }, F.printed = { text, ... }
F.sent, F.printed = {}, {}
SendChatMessage = function(text, channel) F.sent[#F.sent + 1] = { text, channel } end
IsInGuild = function() return F.world.guild == true end

-- ---------- frames ----------
-- Generic recorder: SetX(...) stores the arguments, GetX() returns them; Show/Hide/IsShown keep state;
-- CreateTexture/CreateFontString/CreateAnimationGroup return new fake objects; everything else is a no-op.
local frameMeta
local function newObject(kind, name, parent)
  local o = { _kind = kind, _shown = true, _parent = parent, _scripts = {}, _events = {} }
  setmetatable(o, frameMeta)
  if name then _G[name] = o end
  return o
end
frameMeta = { __index = function(self, k)
  if k == "Show" then return function(s) s._shown = true end end
  if k == "Hide" then return function(s) s._shown = false end end
  if k == "SetShown" then return function(s, v) s._shown = v and true or false end end
  if k == "IsShown" then return function(s) return s._shown end end
  if k == "IsVisible" then return function(s)
    local p = s
    while p do if not p._shown then return false end p = p._parent end
    return true
  end end
  if k == "GetParent" then return function(s) return s._parent end end
  if k == "SetParent" then return function(s, p) s._parent = p end end
  if k == "SetScript" then return function(s, ev, fn) s._scripts[ev] = fn end end
  if k == "GetScript" then return function(s, ev) return s._scripts[ev] end end
  if k == "HookScript" then return function(s, ev, fn) local old = s._scripts[ev]
    s._scripts[ev] = function(...) if old then old(...) end fn(...) end end end
  if k == "RegisterEvent" or k == "RegisterUnitEvent" then return function(s, ev) s._events[ev] = true end end
  if k == "UnregisterEvent" then return function(s, ev) s._events[ev] = nil end end
  if k == "IsEventRegistered" then return function(s, ev) return s._events[ev] == true end end
  if k == "CreateTexture" or k == "CreateFontString" or k == "CreateAnimationGroup" or k == "CreateMaskTexture" then
    return function(s, name) return newObject(k:sub(7), name, s) end
  end
  if k == "GetName" then return function(s) return s._name end end
  if type(k) == "string" and k:sub(1, 3) == "Set" then
    local field = "_" .. k:sub(4)
    return function(s, ...) rawset(s, field, { ... }) end
  end
  if type(k) == "string" and k:sub(1, 3) == "Get" then
    local field = "_" .. k:sub(4)
    return function(s) local v = rawget(s, field) if v then return table.unpack(v) end end
  end
  if type(k) == "string" and k:sub(1, 1) ~= "_" then return function() end end
end }
F.newObject = newObject

CreateFrame = function(kind, name, parent, template)
  F.world.frames = F.world.frames + 1
  local o = newObject(kind, name, parent)
  o._name = name
  o._template = template
  if F.onCreateFrame then F.onCreateFrame(o, kind, name, parent, template) end
  return o
end
UIParent = newObject("Frame", "UIParent")
DEFAULT_CHAT_FRAME = newObject("ScrollingMessageFrame", "DEFAULT_CHAT_FRAME")
rawset(DEFAULT_CHAT_FRAME, "AddMessage", function(_, text) F.printed[#F.printed + 1] = text end)
WorldFrame = newObject("Frame", "WorldFrame")

-- ---------- scan tooltip ----------
-- A GameTooltip's TextLeftN lines read F.world.tooltips[guid] (line 2) for the last "unit:<guid>" hyperlink.
F.onCreateFrame = function(o, kind, name)
  if kind ~= "GameTooltip" or not name then return end
  for i = 1, 4 do
    local line = newObject("FontString", name .. "TextLeft" .. i, o)
    rawset(line, "GetText", function()
      local guid = o._link and o._link:match("^unit:(.+)$")
      if i == 1 then return guid and "Unit" or nil end
      if i == 2 then return guid and F.world.tooltips[guid] or nil end
    end)
  end
  rawset(o, "SetHyperlink", function(self, link) F.world.scans = F.world.scans + 1 self._link = link end)
  rawset(o, "ClearLines", function(self) self._link = nil end)
end

-- ---------- test helpers ----------
-- F.unit("party1", "Player-2", "Grom", "WARRIOR", { combat = true }) puts a unit in the world.
function F.unit(token, guid, name, class, opts)
  local x = { guid = guid, name = name, class = class }
  for k, v in pairs(opts or {}) do x[k] = v end
  F.world.units[token] = x
  return x
end

-- ---------- loading the addon ----------
function F.load(...)
  local ns = {}
  for i = 1, select("#", ...) do
    local file = select(i, ...)
    local chunk = assert(loadfile(file))
    chunk("CombatPulse", ns)
  end
  return ns
end

return F
