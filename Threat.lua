local addonName, ns = ...

-- Threat on the mob you're looking at, ranked like ThreatClassic2 2.80 (core/core.lua): mob choice
-- (UpdatePlayerTarget), units (CheckStatus), per-unit values (UpdateThreatData), order (Compare),
-- 0.2 s update frequency. Keeps the last non-empty list for a dead mob and for the frozen view after a fight.
local Threat = {}
ns.Threat = Threat

local UPDATE_EVERY = 0.2

local live, livePool, liveN = {}, {}, 0      -- current list (entries reused from livePool)
local last, lastPool = {}, {}                -- copy of the last non-empty list
local liveGUID, liveName                     -- the mob of the live list
local lastGUID, lastName                     -- the mob of the last non-empty list
local frozen                                 -- { list = {...}, name = "..." } after a fight
local dirty, lastUpdate = true, -math.huge

local function hostile(unit)
  return UnitExists(unit) and (not UnitIsFriend("player", unit)
    or ((UnitReaction("player", unit) or 0) <= 4 and not UnitCanAssist("player", unit)))
end

function Threat:PickMob()
  if hostile("target") then return "target" end
  if hostile("targettarget") then return "targettarget" end
  return "target"
end

-- ThreatClassic2's Compare: threat % descending, equal % by raw threat value descending
local function compare(a, b)
  if a.pct == b.pct then return a.value > b.value end
  return a.pct > b.pct
end

local function copyEntry(dst, src)
  dst.guid, dst.name, dst.class, dst.pct, dst.value, dst.isPlayer =
    src.guid, src.name, src.class, src.pct, src.value, src.isPlayer
  return dst
end

local function recompute()
  local mob = Threat:PickMob()
  wipe(live)
  liveN = 0
  liveGUID, liveName = nil, nil
  if not hostile(mob) or UnitIsDeadOrGhost(mob) then return end
  liveGUID, liveName = UnitGUID(mob), UnitName(mob)
  for _, unit in ipairs(ns.Roster:ThreatUnits()) do
    if UnitExists(unit) then
      local isTanking, _, pct, _, value = UnitDetailedThreatSituation(unit, mob)
      if value then
        liveN = liveN + 1
        local e = livePool[liveN]
        if not e then e = {} livePool[liveN] = e end
        local _, class = UnitClass(unit)
        e.guid, e.name, e.class = UnitGUID(unit), UnitName(unit), class
        e.pct, e.value, e.isPlayer = isTanking and 100 or pct or 0, value, UnitIsUnit(unit, "player")
        live[liveN] = e
      end
    end
  end
  table.sort(live, compare)
  if liveN > 0 then
    wipe(last)
    for i = 1, liveN do
      local e = lastPool[i]
      if not e then e = {} lastPool[i] = e end
      last[i] = copyEntry(e, live[i])
    end
    lastGUID, lastName = liveGUID, liveName
  end
end

function Threat:MarkDirty()
  dirty = true
end

-- Returns true when the list was recomputed.
function Threat:OnUpdate(now)
  if now - lastUpdate < UPDATE_EVERY then return false end
  local poll = self:PickMob() == "targettarget" and UnitAffectingCombat("player")
  if not dirty and not poll then return false end
  dirty, lastUpdate = false, now
  recompute()
  return true
end

-- list, mob name, dimmed
function Threat:Display()
  if frozen then return frozen.list, frozen.name, false end
  if liveGUID and (liveN > 0 or liveGUID ~= lastGUID) then return live, liveName, false end
  if #last > 0 then
    local mob = self:PickMob()
    local name = lastName
    if UnitGUID(mob) == lastGUID and UnitIsDeadOrGhost(mob) then name = lastName .. " (dead)" end
    return last, name, true
  end
  return live, liveName, false
end

function Threat:OnFightStart()
  frozen = nil
  wipe(last)
  lastGUID, lastName = nil, nil
  dirty = true
end

function Threat:Freeze()
  local list = {}
  for i = 1, #last do list[i] = copyEntry({}, last[i]) end
  frozen = { list = list, name = lastName }
end

function Threat:IsFrozen()
  return frozen ~= nil
end

function Threat:SaveFrozen()
  return frozen
end

function Threat:RestoreFrozen(t)
  frozen = t
end
