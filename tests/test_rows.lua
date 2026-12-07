local ns = F.load("Format.lua", "Roster.lua", "Damage.lua", "Rows.lua")
local D = ns.Damage

-- 12 players; you have the least damage
D:Reset()
for i = 1, 11 do D:Add("Player-" .. i, 50000 - i * 1000, "P" .. i) end
D:Add("Player-ME", 1000, "Fakecrits")
local rows = ns.DamageRows(D:Totals(), 42, "Player-ME", 10)
check("at most 10 rows", #rows, 10)
check("top row first", rows[1].name, "P1")
check("top fraction 1", rows[1].fraction, 1)
check("your row pinned last", rows[10].name, "Fakecrits")
check("your real rank", rows[10].rank, 12)
check("your row flagged", rows[10].isPlayer, true)
check("row 9 rank", rows[9].rank, 9)

-- you rank 3rd: normal order
D:Reset()
D:Add("Player-A", 38200, "Fullbis")
D:Add("Player-B", 33600, "Tanky")
D:Add("Player-ME", 20000, "Fakecrits")
rows = ns.DamageRows(D:Totals(), 42, "Player-ME", 10)
check("3 rows", #rows, 3)
check("you 3rd", rows[3].name, "Fakecrits")
check("your rank 3", rows[3].rank, 3)
check("second fraction", rows[2].fraction, 33600 / 38200)
check("damage total text", rows[2].left, "33.6k")
check("dps text", rows[2].right, "800")
check("others not flagged", rows[1].isPlayer, false)

-- threat rows
local list = {
  { guid = "Player-T", name = "Tankadin", class = "WARRIOR", pct = 100, value = 9000, isPlayer = false },
  { guid = "Player-ME", name = "Fakecrits", class = "WARRIOR", pct = 91.4, value = 8000, isPlayer = true },
}
rows = ns.ThreatRows(list, "Player-ME", 10)
check("threat rows", #rows, 2)
check("threat percent text", rows[2].right, "91%")
check("threat fraction", rows[2].fraction, 0.914)
check("threat your row", rows[2].isPlayer, true)
check("threat class", rows[1].class, "WARRIOR")
check("threat has no left column", rows[1].left, nil)

-- empty input
check("no damage, no rows", #ns.DamageRows({}, 0.1, "Player-ME", 10), 0)
check("no threat, no rows", #ns.ThreatRows({}, "Player-ME", 10), 0)
