local ns = F.load("Format.lua", "Roster.lua", "Damage.lua")
local D, R = ns.Damage, ns.Roster

local ME = COMBATLOG_OBJECT_AFFILIATION_MINE | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local PARTY = COMBATLOG_OBJECT_AFFILIATION_PARTY | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local PARTYPET = COMBATLOG_OBJECT_AFFILIATION_PARTY | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PET
local MOB = COMBATLOG_OBJECT_AFFILIATION_OUTSIDER | COMBATLOG_OBJECT_REACTION_HOSTILE | COMBATLOG_OBJECT_TYPE_NPC
local FRIENDLY_NPC = COMBATLOG_OBJECT_AFFILIATION_OUTSIDER | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_NPC

F.unit("player", "Player-1", "Fullbis", "ROGUE")
F.unit("party1", "Player-2", "Huntard", "HUNTER")
F.unit("partypet1", "Pet-10", "Wolfy", nil)
F.unit("party2", "Player-3", "Tanky", "WARRIOR")
F.world.numGroup = 2
R:Rebuild()

-- ---- amounts (Details' rules) ----
-- spell-type payload: spellId, spellName, school, amount, overkill, school, resisted, blocked, absorbed, ...
check("spell damage + absorbed", (D.Amount("SPELL_DAMAGE", 1752, "Sinister Strike", 1, 1000, -1, 1, 0, 0, 200, false, false, false)), 1200)
check("ranged damage", (D.Amount("RANGE_DAMAGE", 75, "Auto Shot", 1, 300, -1, 1, 0, 0, nil)), 300)
check("damage shield", (D.Amount("DAMAGE_SHIELD", 467, "Thorns", 8, 18, -1, 8, 0, 0, nil)), 18)
check("damage split", (D.Amount("DAMAGE_SPLIT", 1, "x", 1, 40, -1, 1, 0, 0, nil)), 40)
check("building damage", (D.Amount("SPELL_BUILDING_DAMAGE", 1, "x", 1, 55, -1, 1, 0, 0, nil)), 55)
F.world.instanceType = "raid"
check("swing overkill in instance", (D.Amount("SWING_DAMAGE", 500, 120, 1, 0, 0, nil, false, false, false)), 379)
F.world.instanceType = "none"
check("swing overkill open world", (D.Amount("SWING_DAMAGE", 500, 120, 1, 0, 0, nil, false, false, false)), 500)
check("fully absorbed spell counts", (D.Amount("SPELL_MISSED", 1752, "Sinister Strike", 1, "ABSORB", false, 300)), 300)
check("fully absorbed swing counts", (D.Amount("SWING_MISSED", "ABSORB", false, 250)), 250)
check("dodge does not count", (D.Amount("SPELL_MISSED", 1752, "Sinister Strike", 1, "DODGE", false, nil)), nil)
local amount, periodic = D.Amount("SPELL_PERIODIC_DAMAGE", 11273, "Rupture", 1, 90, -1, 1, 0, 0, nil)
check("periodic amount", amount, 90)
check("periodic flag", periodic, true)
check("environmental ignored", (D.Amount("ENVIRONMENTAL_DAMAGE", "Falling", 300, -1, 1, 0, 0, nil)), nil)
check("drain ignored", (D.Amount("SPELL_DRAIN", 1, "x", 1, 50, 0, 0)), nil)
check("extra attacks ignored", (D.Amount("SPELL_EXTRA_ATTACKS", 1, "x", 1, 1)), nil)
check("heal ignored", (D.Amount("SPELL_HEAL", 1, "x", 1, 500, 0, 0, false)), nil)

-- ---- credit ----
check("member credited", D.Credit("Player-1", "Fullbis", ME, "Creature-1", MOB), "Player-1")
check("hunter pet credited to hunter", D.Credit("Pet-10", "Wolfy", PARTYPET, "Creature-1", MOB), "Player-2")
check("mob not credited", D.Credit("Creature-1", "Kobold", MOB, "Player-1", ME), nil)
F.world.instanceType = "party"
check("member on member in instance: friendly fire", D.Credit("Player-2", "Huntard", PARTY, "Player-3", PARTY), nil)
check("pet on member in instance: friendly fire", D.Credit("Pet-10", "Wolfy", PARTYPET, "Player-3", PARTY), nil)
F.world.instanceType = "none"
check("self damage excluded", D.Credit("Player-1", "Fullbis", ME, "Player-1", ME), nil)
check("friendly npc open world excluded", D.Credit("Player-1", "Fullbis", ME, "Creature-2", FRIENDLY_NPC), nil)
check("hostile npc counted", D.Credit("Player-3", "Tanky", PARTY, "Creature-1", MOB), "Player-3")

-- ---- totals ----
D:Reset()
D:Add("Player-1", 1000)
D:Add("Player-1", 500)
D:Add("Player-2", 700)
check("total adds up", D:Totals()["Player-1"], 1500)
local n, c = D:Info("Player-2")
check("info name from roster", n, "Huntard")
check("info class from roster", c, "HUNTER")

-- Review Focus 1: a member joins mid-fight and is counted; a member who leaves keeps their row
F.unit("party3", "Player-5", "Latejoin", "MAGE")
F.world.numGroup = 3
R:Rebuild()
local who = D.Credit("Player-5", "Latejoin", PARTY, "Creature-1", MOB)
check("joiner credited", who, "Player-5")
D:Add(who, 400)
check("joiner total", D:Totals()["Player-5"], 400)
D:Add("Player-3", 900)
F.world.units.party2 = nil
F.world.numGroup = 2
R:Rebuild()
R:ForgetLeft()
check("leaver total kept", D:Totals()["Player-3"], 900)
check("leaver name kept", (D:Info("Player-3")), "Tanky")
check("leaver class kept", select(2, D:Info("Player-3")), "WARRIOR")

-- Review Focus 4: the overkill rule follows the zone at the moment of each hit
D:Reset()
F.world.instanceType = "raid"
D:Add("Player-1", (D.Amount("SWING_DAMAGE", 600, 50, 1, 0, 0, nil, false, false, false)))
F.world.instanceType = "none"
D:Add("Player-1", (D.Amount("SWING_DAMAGE", 600, 50, 1, 0, 0, nil, false, false, false)))
check("overkill follows zone per hit", D:Totals()["Player-1"], (600 - 51) + 600)

-- snapshot / restore / reset
D:Reset()
D:Add("Player-1", 111)
D:Add("Player-2", 222)
local snap = D:Snapshot()
D:Reset()
check("reset empties", next(D:Totals()), nil)
D:Add("Player-1", 5)
D:Restore(snap)
check("restore total 1", D:Totals()["Player-1"], 111)
check("restore total 2", D:Totals()["Player-2"], 222)
check("restore name", (D:Info("Player-2")), "Huntard")
D:Add("Player-1", 1)
check("snapshot not aliased", snap.totals["Player-1"], 111)

-- an ex-pet (enslave broke, Mind Control ended) carries hostile flags: its cached owner no longer applies
local HOSTILE_GUARDIAN = COMBATLOG_OBJECT_AFFILIATION_OUTSIDER | COMBATLOG_OBJECT_REACTION_HOSTILE | COMBATLOG_OBJECT_TYPE_GUARDIAN
R:Rebuild()
R:SetPetOwner("Creature-Infernal", "Player-2")
F.world.instanceType = "none"
local who, ff = D.Credit("Creature-Infernal", "Infernal", HOSTILE_GUARDIAN, "Player-2", PARTY)
check("hostile ex-pet hitting its old owner: no credit", who, nil)
check("hostile ex-pet: not friendly fire", ff, false)
F.world.instanceType = "raid"
R:SetPetOwner("Creature-Razorgore", "Player-2")
check("member hitting a hostile ex-pet in a raid: counted", (D.Credit("Player-3", "Tanky", PARTY, "Creature-Razorgore", MOB)), "Player-3")
F.world.instanceType = "none"
-- hostile guardians and totems are never tooltip-scanned
local scansBefore = F.world.scans
for i = 1, 20 do D.Credit("Creature-EnemyTotem-" .. i, "Totem", HOSTILE_GUARDIAN, "Player-1", ME) end
check("hostile guardians not scanned", F.world.scans - scansBefore, 0)
