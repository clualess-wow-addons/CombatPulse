local FILES = { "Format.lua", "Roster.lua", "Damage.lua", "Fight.lua" }
local ns = F.load(table.unpack(FILES))
local Fi, D, R = ns.Fight, ns.Damage, ns.Roster

local ME = COMBATLOG_OBJECT_AFFILIATION_MINE | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local PARTY = COMBATLOG_OBJECT_AFFILIATION_PARTY | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local RAID = COMBATLOG_OBJECT_AFFILIATION_RAID | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local MOB = COMBATLOG_OBJECT_AFFILIATION_OUTSIDER | COMBATLOG_OBJECT_REACTION_HOSTILE | COMBATLOG_OBJECT_TYPE_NPC
local GUARD = COMBATLOG_OBJECT_AFFILIATION_PARTY | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_GUARDIAN

local function hit(src, srcName, srcFlags, dst, dstFlags, amount, subevent)
  subevent = subevent or "SPELL_DAMAGE"
  Fi:HandleCombatLog(F.world.now, subevent, false, src, srcName, srcFlags, 0, dst, "Mob", dstFlags, 0,
    1, "Spell", 1, amount, -1, 1, 0, 0, nil, false, false, false)
end
local function swing(src, srcName, srcFlags, dst, dstFlags, amount)
  Fi:HandleCombatLog(F.world.now, "SWING_DAMAGE", false, src, srcName, srcFlags, 0, dst, "x", dstFlags, 0,
    amount, -1, 1, 0, 0, nil, false, false, false)
end

local changes = 0
Fi.onChange = function() changes = changes + 1 end

-- party: you + a warrior, both in combat
local me = F.unit("player", "Player-1", "Fullbis", "ROGUE", { combat = true })
local war = F.unit("party1", "Player-2", "Tanky", "WARRIOR", { combat = true })
F.world.numGroup = 1
R:Rebuild()
check("member units", table.concat(R:MemberUnits(), ","), "player,party1")

check("empty before any fight", Fi:State(), "empty")
swing("Player-2", "Tanky", PARTY, "Creature-1", MOB, 300)
check("member swing starts a fight", Fi:State(), "running")
check("swing counted", D:Totals()["Player-2"], 300)
check("onChange on start", changes, 1)
F.world.now = F.world.now + 12
check("duration while running", Fi:Duration(), 12)
hit("Player-1", "Fullbis", ME, "Creature-1", MOB, 500)
check("your hit counted", D:Totals()["Player-1"], 500)

-- summoned guardian credited to its owner
Fi:HandleCombatLog(F.world.now, "SPELL_SUMMON", false, "Player-2", "Tanky", PARTY, 0, "Creature-Chicken", "Battle Chicken", GUARD, 0, 23133, "Battle Chicken", 1)
hit("Creature-Chicken", "Battle Chicken", GUARD, "Creature-1", MOB, 40)
check("summon credited to owner", D:Totals()["Player-2"], 340)

-- end: everyone out of combat on the 1 s check
Fi:Tick()
check("still running while in combat", Fi:State(), "running")
me.combat, war.combat = false, false
F.world.now = F.world.now + 3
Fi:Tick()
check("ends when the group is out of combat", Fi:State(), "frozen")
check("frozen duration", Fi:Duration(), 15)
F.world.now = F.world.now + 30
check("frozen duration does not grow", Fi:Duration(), 15)
check("totals kept after the fight", D:Totals()["Player-1"], 500)

-- a member's periodic tick doesn't start a fight; friendly fire doesn't either
war.combat = true
hit("Player-2", "Tanky", PARTY, "Creature-1", MOB, 20, "SPELL_PERIODIC_DAMAGE")
check("member periodic does not start", Fi:State(), "frozen")
hit("Player-2", "Tanky", PARTY, "Player-1", ME, 99)
check("friendly fire does not start", Fi:State(), "frozen")
-- your own periodic tick starts one when the last fight ended more than 10 s ago
hit("Player-1", "Fullbis", ME, "Creature-1", MOB, 20, "SPELL_PERIODIC_DAMAGE")
check("your periodic after 10 s starts", Fi:State(), "running")
check("new fight reset the table", D:Totals()["Player-2"], nil)
check("new fight counts the tick", D:Totals()["Player-1"], 20)
war.combat = false
Fi:Tick()

-- target-side rule: a mob hitting a member who is in combat starts a fight
F.world.now = F.world.now + 20
war.combat = true
hit("Creature-1", "Kobold", MOB, "Player-2", PARTY, 50)
check("mob hitting a member in combat starts", Fi:State(), "running")
war.combat = false
Fi:Tick()

-- solo: leaving combat ends it at once, unless Vanish is up
F.world.numGroup = 0
F.world.units.party1 = nil
R:Rebuild()
F.world.now = F.world.now + 20
me.combat = true
hit("Player-1", "Fullbis", ME, "Creature-1", MOB, 100)
check("solo fight starts", Fi:State(), "running")
F.world.auras[11329] = true
me.combat = false
Fi:OnRegenEnabled()
check("vanish keeps the fight", Fi:State(), "running")
Fi:Tick()
check("vanish keeps the fight on tick", Fi:State(), "running")
F.world.auras[11329] = nil
F.world.now = F.world.now + 6
Fi:OnRegenEnabled()
check("solo regen ends the fight", Fi:State(), "frozen")

-- too short inside an instance: the previous fight comes back
F.world.instanceType = "raid"
F.world.now = F.world.now + 20
me.combat = true
hit("Player-1", "Fullbis", ME, "Creature-1", MOB, 7)
check("short fight running", Fi:State(), "running")
F.world.now = F.world.now + 3
Fi:OnEncounterEnd()
check("short fight discarded", Fi:State(), "frozen")
check("previous fight's total back", D:Totals()["Player-1"], 100)
check("previous fight's duration back", Fi:Duration(), 6)
-- the same in the open world is kept
F.world.instanceType = "none"
F.world.now = F.world.now + 20
hit("Player-1", "Fullbis", ME, "Creature-1", MOB, 7)
F.world.now = F.world.now + 3
Fi:OnEncounterEnd()
check("short open-world fight kept", D:Totals()["Player-1"], 7)
check("short open-world duration", Fi:Duration(), 3)
-- a too-short first fight in an instance leaves the window empty
local ns2 = F.load(table.unpack(FILES))
F.world.instanceType = "raid"
ns2.Roster:Rebuild()
F.world.now = F.world.now + 20
ns2.Fight:HandleCombatLog(F.world.now, "SWING_DAMAGE", false, "Player-1", "Fullbis", ME, 0, "Creature-1", "x", MOB, 0, 9, -1, 1, 0, 0, nil)
F.world.now = F.world.now + 2
ns2.Fight:OnEncounterEnd()
check("too-short first fight: empty", ns2.Fight:State(), "empty")
F.world.instanceType = "none"

check("duration floor 0.1", (function()
  F.world.now = F.world.now + 50
  hit("Player-1", "Fullbis", ME, "Creature-1", MOB, 1)
  return Fi:Duration()
end)(), 0.1)

-- Review Focus 2: /reload in the middle of combat (fresh addon state, already in combat)
local ns3 = F.load(table.unpack(FILES))
me.combat = true
F.unit("party1", "Player-2", "Tanky", "WARRIOR", { combat = true })
F.world.numGroup = 1
ns3.Roster:Rebuild()
local ok = pcall(function()
  ns3.Fight:HandleCombatLog(F.world.now, "SWING_DAMAGE", false, "Player-2", "Tanky", PARTY, 0, "Creature-1", "x", MOB, 0, 77, -1, 1, 0, 0, nil)
end)
check("reload mid-combat: no error", ok, true)
check("reload mid-combat: fight starts", ns3.Fight:State(), "running")
check("reload mid-combat: hit counted", ns3.Damage:Totals()["Player-2"], 77)

-- Review Focus 5: 40-player raid load
local ns4 = F.load(table.unpack(FILES))
F.world.units = {}
F.world.inRaid, F.world.numGroup = true, 40
local guids, names = {}, {}
for i = 1, 40 do
  guids[i], names[i] = "Player-" .. (100 + i), "Raider" .. i
  F.unit("raid" .. i, guids[i], names[i], "WARRIOR", { combat = true })
end
F.world.units.player = F.world.units.raid1
ns4.Roster:Rebuild()
local handle = ns4.Fight.HandleCombatLog
local fight = ns4.Fight
handle(fight, F.world.now, "SPELL_DAMAGE", false, guids[1], names[1], RAID, 0, "Creature-1", "Boss", MOB, 0, 1, "Spell", 1, 100, -1, 1, 0, 0, nil)
for i = 1, 40 do handle(fight, F.world.now, "SPELL_DAMAGE", false, guids[i], names[i], RAID, 0, "Creature-1", "Boss", MOB, 0, 1, "Spell", 1, 100, -1, 1, 0, 0, nil) end
collectgarbage() collectgarbage()
local mem0, t0 = collectgarbage("count"), os.clock()
for n = 1, 50000 do
  local i = n % 40 + 1
  handle(fight, F.world.now, "SPELL_DAMAGE", false, guids[i], names[i], RAID, 0, "Creature-1", "Boss", MOB, 0, 1, "Spell", 1, 100, -1, 1, 0, 0, nil)
end
local elapsed = os.clock() - t0
collectgarbage() collectgarbage()
local grown = collectgarbage("count") - mem0
check("raid load: all hits counted", ns4.Damage:Totals()[guids[1]], 100 + 100 + 1250 * 100)
check("raid load: memory growth < 256 KB", grown < 256, true)
check("raid load: 50k hits < 0.5 s", elapsed < 0.5, true)
