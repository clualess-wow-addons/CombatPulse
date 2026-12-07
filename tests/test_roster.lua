local ns = F.load("Format.lua", "Roster.lua")
local R = ns.Roster
local PETFLAGS = COMBATLOG_OBJECT_TYPE_PET | COMBATLOG_OBJECT_AFFILIATION_PARTY
local GUARDIAN = COMBATLOG_OBJECT_TYPE_GUARDIAN | COMBATLOG_OBJECT_AFFILIATION_PARTY

-- party: you (rogue) + a hunter with a pet
F.unit("player", "Player-1", "Fullbis", "ROGUE")
F.unit("party1", "Player-2", "Huntard", "HUNTER")
F.unit("partypet1", "Pet-10", "Wolfy", nil)
F.world.numGroup = 1
R:Rebuild()

check("member: party1", R:IsMember("Player-2"), true)
check("member: you", R:IsMember("Player-1"), true)
check("not a member: mob", R:IsMember("Creature-99"), false)
local name, class = R:Info("Player-1")
check("info name", name, "Fullbis")
check("info class", class, "ROGUE")
check("unit of party1", R:UnitOf("Player-2"), "party1")
check("hunter pet owner", R:OwnerOf("Pet-10", "Wolfy", PETFLAGS), "Player-2")

R:SetPetOwner("Creature-Totem-5", "Player-2")
check("summoned totem owner", R:OwnerOf("Creature-Totem-5", "Searing Totem", GUARDIAN), "Player-2")

-- unknown guardian: owner from the tooltip, scanned once
F.world.tooltips["Creature-Guard-7"] = "Fullbis's Guardian"
local scans = F.world.scans
check("guardian owner from tooltip", R:OwnerOf("Creature-Guard-7", "Gnomish Battle Chicken", GUARDIAN), "Player-1")
check("guardian owner cached", R:OwnerOf("Creature-Guard-7", "Gnomish Battle Chicken", GUARDIAN), "Player-1")
check("tooltip scanned once", F.world.scans - scans, 1)

-- unknown guardian with no owner line: nil, and the miss is cached
scans = F.world.scans
check("no owner line", R:OwnerOf("Creature-Guard-8", "Stray", GUARDIAN), nil)
check("no owner line again", R:OwnerOf("Creature-Guard-8", "Stray", GUARDIAN), nil)
check("miss scanned once", F.world.scans - scans, 1)

-- a demon's tooltip says "<Owner>'s Demon"
F.unit("party1", "Player-3", "Lockie", "WARLOCK")
F.world.units.partypet1 = nil
R:Rebuild()
F.world.tooltips["Creature-Imp-9"] = "Lockie's Demon"
check("demon owner from tooltip", R:OwnerOf("Creature-Imp-9", "Imp", PETFLAGS), "Player-3")

-- not a pet or guardian: no scan, no owner
scans = F.world.scans
check("npc has no owner", R:OwnerOf("Creature-50", "Kobold", COMBATLOG_OBJECT_TYPE_NPC), nil)
check("npc not scanned", F.world.scans - scans, 0)

-- Review Focus 3: pet dismissed and resummoned with a new GUID
F.unit("party1", "Player-2", "Huntard", "HUNTER")
F.unit("partypet1", "Pet-10", "Wolfy", nil)
R:Rebuild()
F.unit("partypet1", "Pet-11", "Wolfy", nil)
R:Rebuild()
check("resummoned pet owner", R:OwnerOf("Pet-11", "Wolfy", PETFLAGS), "Player-2")

-- threat unit order
local function joined(t) return table.concat(t, ",") end
check("party threat units", joined(R:ThreatUnits()), "party1,partypet1,player,pet")
F.world.inRaid, F.world.numGroup = true, 3
F.world.units.raid1 = F.world.units.player
F.unit("raid2", "Player-2", "Huntard", "HUNTER")
F.unit("raid3", "Player-4", "Tanky", "WARRIOR")
R:Rebuild()
check("raid threat units", joined(R:ThreatUnits()), "raid1,raidpet1,raid2,raidpet2,raid3,raidpet3")
check("raid member", R:IsMember("Player-4"), true)
check("unit of raid member", R:UnitOf("Player-4"), "raid3")

-- a member who left keeps their info until ForgetLeft
F.world.numGroup = 2
F.world.units.raid3 = nil
R:Rebuild()
check("leaver no longer a member", R:IsMember("Player-4"), false)
check("leaver info kept", (R:Info("Player-4")), "Tanky")
R:ForgetLeft()
check("leaver info forgotten", (R:Info("Player-4")), nil)
check("current member info stays", (R:Info("Player-2")), "Huntard")
