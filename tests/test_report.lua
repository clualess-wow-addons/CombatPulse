local ns = F.load("Format.lua", "Roster.lua", "Damage.lua", "Fight.lua", "Threat.lua", "Rows.lua", "Report.lua")
local Fi, D = ns.Fight, ns.Damage
local RAID = COMBATLOG_OBJECT_AFFILIATION_RAID | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local MOB = COMBATLOG_OBJECT_AFFILIATION_OUTSIDER | COMBATLOG_OBJECT_REACTION_HOSTILE | COMBATLOG_OBJECT_TYPE_NPC

-- before any fight: nothing to report, nothing sent
ns.SendReport("RAID")
check("no fight: nothing sent", #F.sent, 0)
check("no fight: tells you", F.printed[#F.printed], "Combat Pulse: no fight yet.")

-- a 14-player raid fight, 1:23 long
F.world.inRaid, F.world.numGroup = true, 14
local names = {}
for i = 1, 14 do
  names[i] = "Raider" .. string.char(64 + i) .. "longname"
  F.unit("raid" .. i, "Player-" .. i, names[i], "WARRIOR", { combat = true })
end
F.world.units.player = F.world.units.raid14
ns.Roster:Rebuild()
for i = 1, 14 do
  Fi:HandleCombatLog(F.world.now, "SPELL_DAMAGE", false, "Player-" .. i, names[i], RAID, 0, "Creature-1", "Boss", MOB, 0,
    1, "Spell", 1, 100000 - i * 5000, -1, 1, 0, 0, nil)
end
F.world.now = F.world.now + 83
for i = 1, 14 do F.world.units["raid" .. i].combat = false end
Fi:Tick()

local lines = ns.ReportLines(255)
check("header line names the mob", lines[1], "Combat Pulse damage vs Boss, last fight 1:23:")
local all = table.concat(lines, " ", 2)
check("first player with total and dps", all:find("1. RaiderAlongname 95.0k (1145)", 1, true) ~= nil, true)
check("last player included", all:find("14. RaiderNlongname 30.0k (361)", 1, true) ~= nil, true)
local everyone = true
for i = 1, 14 do if not all:find(names[i], 1, true) then everyone = false end end
check("all 14 players listed", everyone, true)
local fits = true
for _, l in ipairs(lines) do if #l > 255 then fits = false end end
check("every line fits a chat message", fits, true)
check("players packed several per line", #lines <= 4, true)
check("ranked by damage", all:find("2. RaiderB", 1, true) < all:find("3. RaiderC", 1, true), true)

-- sending
ns.SendReport("RAID")
check("raid: one message per line", #F.sent, #lines)
check("raid: channel", F.sent[1][2], "RAID")
check("raid: first message is the header", F.sent[1][1], lines[1])
F.sent = {}
ns.SendReport("GUILD")
check("not in a guild: nothing sent", #F.sent, 0)
check("not in a guild: tells you", F.printed[#F.printed], "Combat Pulse: you're not in a guild.")
local before = #F.printed
ns.SendReport("SELF")
check("own chat window: printed", #F.printed - before, #lines)
check("own chat window: nothing sent", #F.sent, 0)
F.world.inRaid, F.world.numGroup = false, 0
ns.SendReport("PARTY")
check("not in a group: nothing sent", #F.sent, 0)
check("not in a group: tells you", F.printed[#F.printed], "Combat Pulse: you're not in a group.")
ns.SendReport("SAY")
check("say always works", F.sent[#F.sent][2], "SAY")

-- during a fight the header says so
F.world.inRaid, F.world.numGroup = true, 14
for i = 1, 14 do F.world.units["raid" .. i].combat = true end
F.world.now = F.world.now + 30
Fi:HandleCombatLog(F.world.now, "SPELL_DAMAGE", false, "Player-1", names[1], RAID, 0, "Creature-1", "Boss", MOB, 0,
  1, "Spell", 1, 500, -1, 1, 0, 0, nil)
F.world.now = F.world.now + 42
check("running header", ns.ReportLines(255)[1], "Combat Pulse damage vs Boss, current fight 0:42:")

-- the report names the mob your group damaged most this fight
for i = 1, 14 do F.world.units["raid" .. i].combat = false end
Fi:Tick()
F.world.now = F.world.now + 30
for i = 1, 14 do F.world.units["raid" .. i].combat = true end
local function hitOn(i, mobGUID, mobName, amount)
  Fi:HandleCombatLog(F.world.now, "SPELL_DAMAGE", false, "Player-" .. i, names[i], RAID, 0, mobGUID, mobName, MOB, 0,
    1, "Spell", 1, amount, -1, 1, 0, 0, nil)
end
hitOn(1, "Creature-2", "Son of Flame", 3000)
hitOn(2, "Creature-3", "Ragnaros", 2000)
hitOn(3, "Creature-3", "Ragnaros", 2000)
check("most-damaged mob named", ns.ReportLines(255)[1]:match("vs (.-),"), "Ragnaros")
