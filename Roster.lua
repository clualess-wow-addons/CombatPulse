local addonName, ns = ...

-- Group members (GUID -> unit token, name, class) and pet/guardian/totem owners, the way Details finds them:
-- SPELL_SUMMON (SetPetOwner), the pet unit tokens, and as a last resort the unit's tooltip line
-- "<Owner>'s Pet / Guardian / Minion / Demon".
local Roster = {}
ns.Roster = Roster

local band = bit.band
-- Combat-log object flags as numbers: the COMBATLOG_OBJECT_* globals only exist through Blizzard's
-- deprecation shim (Deprecated_CombatLog.lua), which is due to be removed.
ns.CL = { MINE = 0x1, PARTY = 0x2, RAID = 0x4, FRIENDLY = 0x10, PLAYER = 0x400, PET = 0x1000, GUARDIAN = 0x2000 }
ns.CL.GROUP = ns.CL.MINE + ns.CL.PARTY + ns.CL.RAID
local PET_OR_GUARDIAN = ns.CL.PET + ns.CL.GUARDIAN

local members = {}     -- guid -> unit token (current roster only)
local info = {}        -- guid -> { name, class } (kept for members who left until ForgetLeft)
local owners = {}      -- pet guid -> owner guid, or false when a scan found no owner
local threatUnits = {} -- ThreatClassic2 unit order, reused
local memberUnits = {} -- unit tokens of the members (you + party, or the raid), reused

local raid, raidpet, party, partypet = {}, {}, {}, {}
for i = 1, 40 do raid[i], raidpet[i] = "raid" .. i, "raidpet" .. i end
for i = 1, 4 do party[i], partypet[i] = "party" .. i, "partypet" .. i end

local ownerPatterns = {}
for _, title in ipairs({ UNITNAME_TITLE_PET, UNITNAME_TITLE_COMPANION, UNITNAME_TITLE_GUARDIAN,
  UNITNAME_TITLE_MINION, UNITNAME_TITLE_CHARM, UNITNAME_TITLE_CREATION }) do
  if title then ownerPatterns[#ownerPatterns + 1] = "^" .. title:gsub("%%s", "(.+)") .. "$" end
end
if UNITNAME_TITLE_PET and PET_TYPE_PET and PET_TYPE_DEMON then
  ownerPatterns[#ownerPatterns + 1] = "^" .. UNITNAME_TITLE_PET:gsub("%%s", "(.+)"):gsub(PET_TYPE_PET, PET_TYPE_DEMON) .. "$"
end

local function addMember(unit)
  local guid = UnitGUID(unit)
  if not guid then return end
  members[guid] = unit
  local entry = info[guid]
  if not entry then entry = {} info[guid] = entry end
  local _, class = UnitClass(unit)
  entry.name, entry.class = UnitName(unit), class
end

local function addPet(petUnit, ownerUnit)
  local petGUID, ownerGUID = UnitGUID(petUnit), UnitGUID(ownerUnit)
  if petGUID and ownerGUID then owners[petGUID] = ownerGUID end
end

function Roster:Rebuild()
  wipe(members)
  wipe(threatUnits)
  wipe(memberUnits)
  addMember("player")
  addPet("pet", "player")
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do
      addMember(raid[i])
      addPet(raidpet[i], raid[i])
      memberUnits[#memberUnits + 1] = raid[i]
      threatUnits[#threatUnits + 1] = raid[i]
      threatUnits[#threatUnits + 1] = raidpet[i]
    end
  else
    memberUnits[#memberUnits + 1] = "player"
    for i = 1, GetNumSubgroupMembers() do
      addMember(party[i])
      addPet(partypet[i], party[i])
      memberUnits[#memberUnits + 1] = party[i]
      threatUnits[#threatUnits + 1] = party[i]
      threatUnits[#threatUnits + 1] = partypet[i]
    end
    threatUnits[#threatUnits + 1] = "player"
    threatUnits[#threatUnits + 1] = "pet"
  end
end

function Roster:IsMember(guid)
  return guid ~= nil and members[guid] ~= nil
end

function Roster:UnitOf(guid)
  return guid and members[guid]
end

function Roster:Info(guid)
  local entry = guid and info[guid]
  if entry then return entry.name, entry.class end
end

function Roster:ForgetLeft()
  for guid in pairs(info) do
    if not members[guid] then info[guid] = nil end
  end
end

function Roster:SetPetOwner(petGUID, ownerGUID)
  if petGUID and ownerGUID then owners[petGUID] = ownerGUID end
end

local tip
local function scanOwner(guid)
  if not tip then
    tip = CreateFrame("GameTooltip", "CombatPulseScanTooltip", nil, "GameTooltipTemplate")
  end
  tip:SetOwner(WorldFrame, "ANCHOR_NONE")
  tip:ClearLines()
  tip:SetHyperlink("unit:" .. guid)
  local colorblind = tonumber(GetCVar("colorblindMode")) or 0
  local line = _G["CombatPulseScanTooltipTextLeft" .. (2 + colorblind)]
  local text = line and line:GetText()
  if not text or text == "" then
    line = _G["CombatPulseScanTooltipTextLeft1"]
    text = line and line:GetText()
  end
  if not text then return nil end
  for _, pattern in ipairs(ownerPatterns) do
    local ownerName = text:match(pattern)
    if ownerName then
      for memberGUID in pairs(members) do
        if info[memberGUID] and info[memberGUID].name == ownerName then return memberGUID end
      end
      return nil
    end
  end
end

function Roster:OwnerOf(guid, name, flags)
  if not guid then return nil end
  local owner = owners[guid]
  if owner ~= nil then return owner or nil end
  if not flags or band(flags, PET_OR_GUARDIAN) == 0 then return nil end
  owner = scanOwner(guid) or false
  owners[guid] = owner
  return owner or nil
end

function Roster:ThreatUnits()
  return threatUnits
end

function Roster:MemberUnits()
  return memberUnits
end
