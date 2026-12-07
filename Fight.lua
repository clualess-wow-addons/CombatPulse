local addonName, ns = ...

-- The current fight: when it starts and ends (Details' rules: core/parser.lua 936-980, 5760-5766, 6427-6431;
-- functions/util.lua 1842-1953; core/control.lua 784), its duration, and the combat-log handler that feeds
-- the damage table.
local Fight = {}
ns.Fight = Fight

local band = bit.band
local GROUP = COMBATLOG_OBJECT_AFFILIATION_MINE + COMBATLOG_OBJECT_AFFILIATION_PARTY + COMBATLOG_OBJECT_AFFILIATION_RAID
local MINE = COMBATLOG_OBJECT_AFFILIATION_MINE
local VANISH_RANK1, VANISH_RANK2 = 11327, 11329
local MIN_INSTANCE_FIGHT = 5  -- seconds; shorter instance fights are discarded (Details minimum_combat_time)
local PERIODIC_RESTART = 10   -- seconds since the last fight before your own periodic tick may start one

local state = "empty"          -- "empty" | "running" | "frozen"
local startTime, endTime = 0, 0
local lastEnd = -math.huge
local previous                 -- the frozen fight before the running one, for the too-short rule

local function changed()
  if Fight.onChange then Fight.onChange() end
end

function Fight:State()
  return state
end

function Fight:Duration()
  if state == "running" then return math.max(GetTime() - startTime, 0.1) end
  if state == "frozen" then return math.max(endTime - startTime, 0.1) end
  return 0.1
end

-- a group member (or a member's pet) whose unit is in combat
local function memberInCombat(guid, flags)
  if not guid or not flags or band(flags, GROUP) == 0 then return false end
  local R = ns.Roster
  local unit = R:UnitOf(guid)
  if not unit then
    local owner = R:OwnerOf(guid, nil, flags)
    unit = owner and R:UnitOf(owner)
  end
  return unit ~= nil and UnitAffectingCombat(unit) == true
end

local function vanished()
  return C_UnitAuras.GetPlayerAuraBySpellID(VANISH_RANK1) ~= nil
    or C_UnitAuras.GetPlayerAuraBySpellID(VANISH_RANK2) ~= nil
end

function Fight:TryStart(isPeriodic, srcGUID, srcFlags, dstGUID, dstFlags)
  if state == "running" then return true end
  local start
  if isPeriodic then
    start = srcGUID == UnitGUID("player") and GetTime() - lastEnd > PERIODIC_RESTART
  else
    start = memberInCombat(srcGUID, srcFlags) or memberInCombat(dstGUID, dstFlags)
      or (not IsInGroup() and srcFlags ~= nil and band(srcFlags, MINE) ~= 0)
  end
  if not start then return false end

  if state == "frozen" then
    previous = {
      damage = ns.Damage:Snapshot(),
      threat = ns.Threat and ns.Threat:SaveFrozen() or nil,
      startTime = startTime, endTime = endTime,
    }
  else
    previous = nil
  end
  ns.Damage:Reset()
  ns.Roster:ForgetLeft()
  if ns.Threat then ns.Threat:OnFightStart() end
  state, startTime, endTime = "running", GetTime(), 0
  changed()
  return true
end

local function finish()
  endTime = GetTime()
  lastEnd = endTime
  if ns.Damage.InInstance() and endTime - startTime < MIN_INSTANCE_FIGHT then
    if previous then
      ns.Damage:Restore(previous.damage)
      if ns.Threat then ns.Threat:RestoreFrozen(previous.threat) end
      startTime, endTime = previous.startTime, previous.endTime
      state = "frozen"
    else
      ns.Damage:Reset()
      if ns.Threat then ns.Threat:OnFightStart() end
      state = "empty"
    end
  else
    if ns.Threat then ns.Threat:Freeze() end
    state = "frozen"
  end
  previous = nil
  changed()
end

-- every second: the fight ends when nobody in the group is in combat any more
function Fight:Tick()
  if state ~= "running" or vanished() or InCombatLockdown() then return end
  for _, unit in ipairs(ns.Roster:MemberUnits()) do
    if UnitAffectingCombat(unit) then return end
  end
  finish()
end

function Fight:OnRegenEnabled()
  if state == "running" and not IsInGroup() and not vanished() then finish() end
end

function Fight:OnEncounterEnd()
  if state == "running" then finish() end
end

function Fight:HandleCombatLog(_, subevent, _, srcGUID, srcName, srcFlags, _, dstGUID, _, dstFlags, _, ...)
  if subevent == "SPELL_SUMMON" then
    if srcFlags and band(srcFlags, GROUP) ~= 0 then ns.Roster:SetPetOwner(dstGUID, srcGUID) end
    return
  end
  local amount, isPeriodic = ns.Damage.Amount(subevent, ...)
  if not amount then return end
  local owner, friendlyFire = ns.Damage.Credit(srcGUID, srcName, srcFlags, dstGUID, dstFlags)
  if friendlyFire then return end -- not counted, so it can't start a fight either
  if state ~= "running" and not self:TryStart(isPeriodic, srcGUID, srcFlags, dstGUID, dstFlags) then return end
  if owner then ns.Damage:Add(owner, amount, srcName) end
end
