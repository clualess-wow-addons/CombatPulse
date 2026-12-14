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

-- scrolling: a window of 10 rows starting after an offset; your row stays on screen
D:Reset()
for i = 1, 24 do D:Add("Player-" .. i, 50000 - i * 1000, "P" .. i) end
D:Add("Player-ME", 100, "Fakecrits") -- rank 25
local count, offset
rows, count, offset = ns.DamageRows(D:Totals(), 42, "Player-ME", 10, 5)
check("scroll: total count returned", count, 25)
check("scroll: offset returned", offset, 5)
check("scroll: window of 10", #rows, 10)
check("scroll: first shown rank", rows[1].rank, 6)
check("scroll: row 9 rank", rows[9].rank, 14)
check("scroll: you below the window, pinned last", rows[10].rank, 25)
rows, count, offset = ns.DamageRows(D:Totals(), 42, "Player-ME", 10, 99)
check("scroll: offset clamped to the end", offset, 15)
check("scroll: last window ends at the last rank", rows[10].rank, 25)
check("scroll: last window row 9", rows[9].rank, 24)
rows, count, offset = ns.DamageRows(D:Totals(), 42, "Player-ME", 10, -3)
check("scroll: negative offset clamped", offset, 0)
check("scroll: no offset means the top", select(3, ns.DamageRows(D:Totals(), 42, "Player-ME", 10)), 0)
D:Add("Player-ME", 100000) -- you're now 1st
rows = ns.DamageRows(D:Totals(), 42, "Player-ME", 10, 10)
check("scroll: you above the window, pinned first", rows[1].rank, 1)
check("scroll: pinned first, then the window", rows[2].rank, 12)
check("scroll: pinned first, window end", rows[10].rank, 20)
rows, count, offset = ns.DamageRows(D:Totals(), 42, "Player-ME", 10, 3)
check("scroll: count with few rows", select(2, ns.DamageRows({ a = 1 }, 1, nil, 10, 4)), 1)
check("scroll: few rows, offset 0", select(3, ns.DamageRows({ a = 1 }, 1, nil, 10, 4)), 0)

-- threat scrolls the same way
local long = {}
for i = 1, 14 do long[i] = { guid = "Player-" .. i, name = "T" .. i, pct = 100 - i, value = 1 } end
long[14].guid = "Player-ME"
rows, count, offset = ns.ThreatRows(long, "Player-ME", 10, 2)
check("threat scroll: count", count, 14)
check("threat scroll: offset", offset, 2)
check("threat scroll: first shown", rows[1].rank, 3)
check("threat scroll: you pinned last", rows[10].rank, 14)
