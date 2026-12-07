local addonName, ns = ...

-- Damage done per group member this fight, counted the way Details does it (core/parser.lua, build 20261124):
-- which subevents count, amount + absorbed, overkill removed inside instances, friendly fire excluded,
-- pets/guardians/totems credited to their owner.
local Damage = {}
ns.Damage = Damage

local band = bit.band
local GROUP, FRIENDLY, PLAYER = ns.CL.GROUP, ns.CL.FRIENDLY, ns.CL.PLAYER

-- subevent -> payload kind
local SPELL, SWING = 1, 2
local DAMAGE = {
  SWING_DAMAGE = SWING, RANGE_DAMAGE = SPELL, SPELL_DAMAGE = SPELL, SPELL_PERIODIC_DAMAGE = SPELL,
  SPELL_BUILDING_DAMAGE = SPELL, DAMAGE_SHIELD = SPELL, DAMAGE_SPLIT = SPELL,
}
local MISSED = { SWING_MISSED = SWING, RANGE_MISSED = SPELL, SPELL_MISSED = SPELL, SPELL_PERIODIC_MISSED = SPELL }

function Damage.InInstance()
  local _, instanceType = IsInInstance()
  return instanceType == "party" or instanceType == "raid"
end

local function counted(amount, overkill, absorbed)
  amount = (amount or 0) + (absorbed or 0)
  if overkill and overkill > 0 and Damage.InInstance() then amount = amount - (overkill + 1) end
  return amount
end

-- `...` is the combat-log payload after the 11 base fields. Returns amount (nil if not counted), isPeriodic.
function Damage.Amount(subevent, ...)
  local kind = DAMAGE[subevent]
  if kind == SWING then
    local amount, overkill, _, _, _, absorbed = ...
    return counted(amount, overkill, absorbed), false
  elseif kind == SPELL then
    local _, _, _, amount, overkill, _, _, _, absorbed = ...
    return counted(amount, overkill, absorbed), subevent == "SPELL_PERIODIC_DAMAGE"
  end
  kind = MISSED[subevent]
  if kind == SWING then
    local missType, _, amountMissed = ...
    if missType == "ABSORB" and amountMissed then return amountMissed, false end
  elseif kind == SPELL then
    local _, _, _, missType, _, amountMissed = ...
    if missType == "ABSORB" and amountMissed then return amountMissed, subevent == "SPELL_PERIODIC_MISSED" end
  end
  return nil, false
end

-- a group member: in the roster, or a player whose combat-log flags say mine/party/raid
local function isMember(guid, flags)
  return ns.Roster:IsMember(guid) or (flags ~= nil and band(flags, PLAYER) ~= 0 and band(flags, GROUP) ~= 0)
end

-- the group member a unit belongs to (itself, or a pet's owner), or nil
local function groupOwner(guid, name, flags)
  if isMember(guid, flags) then return guid end
  -- a group member's pet/guardian/totem always carries the group affiliation; a hostile ex-pet (enslave broke,
  -- Mind Control ended) does not, so its cached owner no longer applies, and enemy summons are never scanned
  if not flags or band(flags, GROUP) == 0 then return nil end
  local owner = ns.Roster:OwnerOf(guid, name, flags)
  if owner and ns.Roster:IsMember(owner) then return owner end
end

-- Who gets credit for a damage event: the source if it is a group member, the owner of a group member's
-- pet/guardian/totem, otherwise nobody. Friendly fire gets nobody; the second result says it was friendly fire.
function Damage.Credit(srcGUID, srcName, srcFlags, dstGUID, dstFlags)
  local owner = groupOwner(srcGUID, srcName, srcFlags)
  if not owner then return nil, false end
  if Damage.InInstance() then
    if groupOwner(dstGUID, nil, dstFlags) then return nil, true end
  else
    if srcFlags and dstFlags and band(srcFlags, FRIENDLY) ~= 0 and band(dstFlags, FRIENDLY) ~= 0 then return nil, true end
    if isMember(srcGUID, srcFlags) and isMember(dstGUID, dstFlags) then return nil, true end
  end
  return owner, false
end

local totals = {}   -- guid -> damage this fight
local info = {}     -- guid -> { name, class }, captured when first credited
local targets = {}  -- mob name -> damage the group did to it this fight

function Damage:Add(guid, amount, fallbackName)
  if not guid or not amount or amount <= 0 then return end
  totals[guid] = (totals[guid] or 0) + amount
  if not info[guid] then
    local name, class = ns.Roster:Info(guid)
    if not name and GetPlayerInfoByGUID then
      local _, classFile, _, _, _, playerName = GetPlayerInfoByGUID(guid)
      name, class = playerName, classFile
    end
    info[guid] = { name = name or fallbackName or "?", class = class }
  end
end

function Damage:Reset()
  wipe(totals)
  wipe(info)
  wipe(targets)
end

function Damage:AddTarget(name, amount)
  if name and amount and amount > 0 then targets[name] = (targets[name] or 0) + amount end
end

-- the mob the group damaged most this fight (names the fight in the chat report)
function Damage:TopTarget()
  local best, most = nil, 0
  for name, amount in pairs(targets) do
    if amount > most or (amount == most and best and name < best) then best, most = name, amount end
  end
  return best
end

function Damage:Totals()
  return totals
end

function Damage:Info(guid)
  local entry = guid and info[guid]
  if entry then return entry.name, entry.class end
end

function Damage:Snapshot()
  local snap = { totals = {}, info = {}, targets = {} }
  for guid, v in pairs(totals) do snap.totals[guid] = v end
  for name, v in pairs(targets) do snap.targets[name] = v end
  for guid, v in pairs(info) do snap.info[guid] = { name = v.name, class = v.class } end
  return snap
end

function Damage:Restore(snap)
  self:Reset()
  if not snap then return end
  for guid, v in pairs(snap.totals) do totals[guid] = v end
  for name, v in pairs(snap.targets or {}) do targets[name] = v end
  for guid, v in pairs(snap.info) do info[guid] = { name = v.name, class = v.class } end
end
