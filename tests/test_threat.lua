local ns = F.load("Format.lua", "Roster.lua", "Threat.lua")
local T, R = ns.Threat, ns.Roster

local me = F.unit("player", "Player-1", "Fakecrits", "WARRIOR", { combat = true })
local tank = F.unit("party1", "Player-2", "Tankadin", "WARRIOR", { combat = true })
local rogue = F.unit("party2", "Player-3", "Fullbis", "ROGUE", { combat = true })
local mage = F.unit("party3", "Player-4", "Frosty", "MAGE", { combat = true })
F.world.numGroup = 3
R:Rebuild()
local rag = F.unit("target", "Creature-11502", "Ragnaros", nil, { friend = false })
local function threat(unit, mobGUID, pct, value, tanking)
  unit.threat = unit.threat or {}
  unit.threat[mobGUID] = pct and { pct = pct, value = value, tanking = tanking } or nil
end
threat(tank, rag.guid, 100, 9000, true)
threat(me, rag.guid, 91, 8000)
threat(rogue, rag.guid, 84, 7000)
-- the mage has no threat value: not listed

local function names(list) local t = {} for i, e in ipairs(list) do t[i] = e.name end return table.concat(t, ",") end

check("mob is your hostile target", T:PickMob(), "target")
T:MarkDirty()
check("first update recomputes", T:OnUpdate(100), true)
local list, mob, dimmed = T:Display()
check("order by threat %", names(list), "Tankadin,Fakecrits,Fullbis")
check("tank counts as 100%", list[1].pct, 100)
check("your row flagged", list[2].isPlayer, true)
check("class kept", list[3].class, "ROGUE")
check("mob name", mob, "Ragnaros")
check("live list not dimmed", dimmed, false)

-- tie on percent broken by raw threat value
threat(rogue, rag.guid, 91, 8500)
T:MarkDirty()
T:OnUpdate(101)
check("tie broken by value", names((T:Display())), "Tankadin,Fullbis,Fakecrits")

-- throttle: at most every 0.2 s
threat(rogue, rag.guid, 50, 100)
T:MarkDirty()
check("update within 0.2 s skipped", T:OnUpdate(101.1), false)
check("list unchanged while throttled", names((T:Display())), "Tankadin,Fullbis,Fakecrits")
check("update after 0.2 s runs", T:OnUpdate(101.25), true)
check("list updated", names((T:Display())), "Tankadin,Fakecrits,Fullbis")
check("no dirty, no update", T:OnUpdate(102), false)

-- friendly target with a hostile target-of-target: threat on the target's target
local friend = F.unit("target", "Player-9", "Healbot", "PRIEST", { friend = true })
F.unit("targettarget", rag.guid, "Ragnaros", nil, { friend = false })
check("friendly target -> targettarget", T:PickMob(), "targettarget")
-- in that mode it polls in combat without being marked dirty
T:OnUpdate(103)
threat(me, rag.guid, 95, 8800)
check("targettarget polls in combat", T:OnUpdate(103.3), true)
check("polled list", names((T:Display())), "Tankadin,Fakecrits,Fullbis")
F.world.units.targettarget = nil
check("no hostile anywhere -> target", T:PickMob(), "target")

-- target dies: the last list stays, dimmed, "(dead)"
F.world.units.target = rag
T:MarkDirty() T:OnUpdate(104)
rag.dead = true
threat(tank, rag.guid, nil) threat(me, rag.guid, nil) threat(rogue, rag.guid, nil)
T:MarkDirty() T:OnUpdate(104.5)
list, mob, dimmed = T:Display()
check("dead mob keeps its list", names(list), "Tankadin,Fakecrits,Fullbis")
check("dead mob label", mob, "Ragnaros (dead)")
check("dead mob dimmed", dimmed, true)

-- a new hostile mob shows its own list, even while still empty
local add = F.unit("target", "Creature-12", "Son of Flame", nil, { friend = false })
T:MarkDirty() T:OnUpdate(105)
list, mob, dimmed = T:Display()
check("new mob: own (empty) list", #list, 0)
check("new mob name", mob, "Son of Flame")
check("new mob not dimmed", dimmed, false)
threat(me, add.guid, 100, 500, true)
T:MarkDirty() T:OnUpdate(105.5)
check("new mob list", names((T:Display())), "Fakecrits")

-- fight ends after the list emptied: the frozen view is the last non-empty list
threat(me, add.guid, nil)
add.dead = true
T:MarkDirty() T:OnUpdate(106)
T:Freeze()
check("frozen", T:IsFrozen(), true)
list, mob, dimmed = T:Display()
check("frozen list = last non-empty", names(list), "Fakecrits")
check("frozen mob name has no (dead)", mob, "Son of Flame")
check("frozen not dimmed by threat", dimmed, false)

-- save / restore the frozen view (too-short fight rule)
local saved = T:SaveFrozen()
T:OnFightStart()
check("fight start clears frozen", T:IsFrozen(), false)
check("fight start clears the list", #(T:Display()), 0)
T:RestoreFrozen(saved)
check("restored frozen", T:IsFrozen(), true)
check("restored list", names((T:Display())), "Fakecrits")
T:RestoreFrozen(nil)
check("restore nil clears", T:IsFrozen(), false)
