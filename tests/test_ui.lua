local ns = F.load("Format.lua", "Roster.lua", "Damage.lua", "Fight.lua", "Threat.lua", "Rows.lua",
  "UI/Table.lua", "UI/Window.lua", "UI/Layout.lua")
ns.db = { layout = "side", positions = {}, locked = false, scale = 1 }
local L, Fi = ns.Layout, ns.Fight

local ME = COMBATLOG_OBJECT_AFFILIATION_MINE | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local PARTY = COMBATLOG_OBJECT_AFFILIATION_PARTY | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local MOB = COMBATLOG_OBJECT_AFFILIATION_OUTSIDER | COMBATLOG_OBJECT_REACTION_HOSTILE | COMBATLOG_OBJECT_TYPE_NPC
local me = F.unit("player", "Player-1", "Fakecrits", "WARRIOR", { combat = true })
local rogue = F.unit("party1", "Player-2", "Fullbis", "ROGUE", { combat = true })
F.world.numGroup = 1
ns.Roster:Rebuild()

-- empty: before any fight
L:Apply("side")
local W, V = L.windows, L.views
check("side: main shown", W.main:IsShown(), true)
check("side: damage view in main", V.damage:GetParent(), W.main)
check("side: threat view in main", V.threat:GetParent(), W.main)
check("side: no split windows", (W.damage == nil or not W.damage:IsShown()) and (W.threat == nil or not W.threat:IsShown()), true)
check("side: switch on the threat header", V.threat.switch:IsShown(), true)
check("side: no switch on the damage header", V.damage.switch:IsShown(), false)
check("empty header", V.damage.headerRight:GetText(), "No fight yet")
check("empty: not dimmed", W.main:GetAlpha(), 1)
check("db remembers layout", ns.db.layout, "side")

L:Apply("stacked")
check("stacked: main shown", W.main:IsShown(), true)
local _, anchor = V.damage:GetPoint()
check("stacked: damage below threat", anchor, V.threat)
check("stacked: switch on the top (threat) header", V.threat.switch:IsShown(), true)

L:Apply("split")
check("split: main hidden", W.main:IsShown(), false)
check("split: damage window shown", W.damage:IsShown(), true)
check("split: threat window shown", W.threat:IsShown(), true)
check("split: damage view in its window", V.damage:GetParent(), W.damage)
check("split: threat view in its window", V.threat:GetParent(), W.threat)
check("split: switch in both headers", V.damage.switch:IsShown() and V.threat.switch:IsShown(), true)

local frames = F.world.frames
L:Apply("side") L:Apply("split") L:Apply("stacked")
check("switching creates no new frames", F.world.frames, frames)

-- the switch buttons change the layout
V.threat.switch.buttons.side:GetScript("OnClick")()
check("switch button applies its layout", ns.db.layout, "side")

-- a fight: rows, class colors, your row red
me.combat, rogue.combat = true, true
local function hit(src, name, flags, amount)
  Fi:HandleCombatLog(F.world.now, "SPELL_DAMAGE", false, src, name, flags, 0, "Creature-1", "Mob", MOB, 0,
    1, "Spell", 1, amount, -1, 1, 0, 0, nil)
end
hit("Player-2", "Fullbis", PARTY, 38200)
hit("Player-1", "Fakecrits", ME, 33600)
F.world.now = F.world.now + 42
L:Refresh()
local rows = V.damage.rows
check("damage row 1 name", rows[1].name:GetText(), "Fullbis")
check("damage row 1 numbers (DPS rounded like Details)", rows[1].left:GetText() .. " " .. rows[1].right:GetText(), "38.2k 910")
check("damage row 2 is you", rows[2].name:GetText(), "Fakecrits")
local _, from = rows[2].bar:GetGradient()
check("your bar is red", from.r == 1 and from.g < 0.3 and from.b < 0.3, true)
_, from = rows[1].bar:GetGradient()
check("others use class color", from.r == RAID_CLASS_COLORS.ROGUE.r and from.g == RAID_CLASS_COLORS.ROGUE.g, true)
check("bar width follows fraction", rows[2].bar:GetWidth() < rows[1].bar:GetWidth(), true)
check("third row hidden", rows[3] == nil or not rows[3]:IsShown(), true)
check("running header shows the timer", V.damage.headerRight:GetText(), "0:42")
check("running: not dimmed", W.main:GetAlpha(), 1)

-- fight ends: frozen, dimmed, "Last fight · m:ss"
F.world.now = F.world.now + 41
me.combat, rogue.combat = false, false
Fi:Tick()
L:Refresh()
check("frozen header", V.damage.headerRight:GetText(), "Last fight · 1:23")
check("frozen: dimmed", W.main:GetAlpha(), 0.8)
check("frozen: numbers kept", V.damage.rows[1].left:GetText(), "38.2k")

-- threat header shows the mob
local rag = F.unit("target", "Creature-11502", "Ragnaros", nil, { friend = false })
me.threat = { [rag.guid] = { pct = 100, value = 5000, tanking = true } }
ns.Threat:OnFightStart()
ns.Threat:MarkDirty()
ns.Threat:OnUpdate(F.world.now + 1)
L:Refresh("threat")
check("threat header: no mob name", V.threat.headerRight:GetText(), "")
check("threat row: you", V.threat.rows[1].name:GetText(), "Fakecrits")
check("threat row: percent", V.threat.rows[1].right:GetText(), "100%")
_, from = V.threat.rows[1].bar:GetGradient()
check("threat: your bar is red", from.r == 1 and from.g < 0.3, true)

-- positions: save and restore per window
L:Apply("side")
-- windows are kept by their top-left corner, so they grow downward and the header never jumps
W.main.GetLeft = function() return 812 end
W.main.GetTop = function() return 640 end
L:SavePosition(W.main)
W.main:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
L:RestorePositions()
local point, rel, relPoint, x, y = W.main:GetPoint()
check("position restored by top-left corner", table.concat({ point, relPoint, x, y }, ","), "TOPLEFT,BOTTOMLEFT,812,640")
check("position relative to UIParent", rel, UIParent)
L:ResetPositions()
check("reset clears saved positions", ns.db.positions.main, nil)
point = W.main:GetPoint()
check("default position is top-anchored", point, "TOPLEFT")

-- locked windows don't move
ns.db.locked = true
local moved = false
W.main.StartMoving = function() moved = true end
V.threat.header:GetScript("OnDragStart")()
check("locked: drag ignored", moved, false)
ns.db.locked = false
V.threat.header:GetScript("OnDragStart")()
check("unlocked: drag moves the window", moved, true)

-- compact columns
L:Apply("side")
check("side: damage column width", V.damage.width, 210)
check("side: threat column width", V.threat.width, 170)
L:Apply("stacked")
check("stacked: column width", V.damage.width, 210)
L:Apply("split")
check("split: damage width", V.damage.width, 210)
check("split: threat width", V.threat.width, 170)

-- growth is always downward: after a drag the window is re-pinned by its top-left corner
L:Apply("side")
W.main.GetLeft = function() return 400 end
W.main.GetTop = function() return 700 end
W.main:SetPoint("LEFT", UIParent, "LEFT", 0, -205) -- where the game leaves a dragged frame
V.damage.header:GetScript("OnDragStop")()
local p1, r1, p2, x1, y1 = W.main:GetPoint()
check("after a drag: pinned top-left", table.concat({ p1, p2, x1, y1 }, ","), "TOPLEFT,BOTTOMLEFT,400,700")
check("after a drag: relative to UIParent", r1, UIParent)
check("after a drag: saved top-left", table.concat(ns.db.positions.main, ","), "TOPLEFT,BOTTOMLEFT,400,700")

-- a position saved the old way (e.g. LEFT, which grows both ways) is converted when restored
ns.db.positions.main = { "LEFT", "LEFT", 0, -204.9 }
W.main.GetLeft = function() return 0 end
W.main.GetTop = function() return 640 end
L:RestorePositions()
p1, r1, p2, x1, y1 = W.main:GetPoint()
check("old position converted to top-left", table.concat({ p1, p2, x1, y1 }, ","), "TOPLEFT,BOTTOMLEFT,0,640")
check("converted position saved", ns.db.positions.main[1], "TOPLEFT")

-- more than 10 rows: the table stops growing at 10 and scrolls with the mouse wheel
L:Apply("side")
for i = 1, 15 do ns.Damage:Add("Player-X" .. i, 1000 * (20 - i), "X" .. i) end
L:Refresh()
local function shown(view) local n = 0 for _, r in ipairs(view.rows) do if r:IsShown() then n = n + 1 end end return n end
check("long table: 10 rows shown", shown(V.damage), 10)
local tenRows = ns.TABLE_HEADER_H + 2 * ns.TABLE_PAD + 10 * ns.TABLE_ROW_H + 9 * ns.TABLE_ROW_GAP
check("long table: height of 10 rows", V.damage:GetHeight(), tenRows)
check("long table: scroll marker shown", V.damage.thumb:IsShown(), true)
local wheel = V.damage:GetScript("OnMouseWheel")
wheel(V.damage, 1)
check("wheel up at the top: stays", V.damage.rows[1].name:GetText(), "Fullbis")
wheel(V.damage, -1)
check("wheel down: one row further", V.damage.rows[1].name:GetText(), "2. Fakecrits")
check("wheel down: next rank below", V.damage.rows[2].name:GetText(), "3. X1")
for _ = 1, 20 do wheel(V.damage, -1) end
check("wheel down stops at the last row", V.damage.rows[10].name:GetText(), "17. X15")
check("scrolled past you: your row pinned first", V.damage.rows[1].name:GetText(), "2. Fakecrits")
check("scrolled: still 10 rows", shown(V.damage), 10)
L:Refresh()
check("scroll kept across redraws", V.damage.rows[10].name:GetText(), "17. X15")
check("short table: no scroll marker", V.threat.thumb:IsShown(), false)
V.threat:GetScript("OnMouseWheel")(V.threat, -1)
check("short table: wheel does nothing", V.threat.offset, 0)

-- a new fight starts at the top again
me.combat = true
hit("Player-1", "Fakecrits", ME, 100)
check("new fight started", Fi:State(), "running")
check("new fight: scroll back to the top", V.damage.offset, 0)

-- thinner rows
check("rows are 17 px tall", ns.TABLE_ROW_H, 17)
check("rows 2 px apart", ns.TABLE_ROW_GAP, 2)

-- threat is the primary table: first (left / top), and its header has a button that hides the damage table
L:Apply("side")
local _, tAnchor = V.threat:GetPoint()
check("side: threat on the left", tAnchor, W.main)
local _, dAnchor = V.damage:GetPoint()
check("side: damage right of threat", dAnchor, V.threat)
local toggle = V.threat.damageToggle
check("threat header: damage button shown", toggle:IsShown(), true)
check("damage header: no such button", rawget(V.damage, "damageToggle") or nil, nil)
toggle:GetScript("OnClick")(toggle)
check("button: damage table hidden", V.damage:IsShown(), false)
check("button: choice saved", ns.db.damageHidden, true)
check("hidden: window only as wide as threat", (W.main:GetSize()), V.threat.width + 2)
check("hidden: threat stays at the window's corner", select(2, V.threat:GetPoint()), W.main)
L:Apply("stacked")
check("stacked hidden: damage stays hidden", V.damage:IsShown(), false)
check("stacked hidden: window height is threat only", select(2, W.main:GetSize()), V.threat:GetHeight() + 2)
L:Apply("split")
check("split hidden: damage window hidden", W.damage:IsShown(), false)
check("split hidden: threat window shown", W.threat:IsShown(), true)
toggle:GetScript("OnClick")(toggle)
check("button again: damage window back", W.damage:IsShown(), true)
check("button again: choice saved", ns.db.damageHidden, false)
L:Apply("side")
check("side shown: damage table shown", V.damage:IsShown(), true)
check("side shown: window holds both", (W.main:GetSize()), V.damage.width + V.threat.width + 2)
