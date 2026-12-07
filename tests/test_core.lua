local FILES = { "Format.lua", "Roster.lua", "Damage.lua", "Fight.lua", "Threat.lua", "Rows.lua", "Report.lua",
  "UI/Table.lua", "UI/Window.lua", "UI/Layout.lua", "UI/Menu.lua", "Core.lua" }

F.unit("player", "Player-1", "Fakecrits", "WARRIOR", { combat = true })
F.unit("party1", "Player-2", "Fullbis", "ROGUE", { combat = true })
F.world.numGroup = 1

-- saved settings from an earlier session survive loading
CombatPulseDB = { positions = { main = { "CENTER", "CENTER", 11, 22 } }, layout = "stacked" }
local ns = F.load(table.unpack(FILES))
local core = CombatPulseCoreFrame
check("core frame exists", core ~= nil, true)
core:GetScript("OnEvent")(core, "ADDON_LOADED", "Some Other Addon")
check("other addons' load ignored", ns.db, nil)
core:GetScript("OnEvent")(core, "ADDON_LOADED", "CombatPulse")
check("db attached", ns.db, CombatPulseDB)
check("saved position kept", CombatPulseDB.positions.main[3], 11)
check("saved layout kept", CombatPulseDB.layout, "stacked")
check("default lock", CombatPulseDB.locked, false)
check("default scale", CombatPulseDB.scale, 1)
check("layout applied at load", ns.Layout.windows.main:IsShown(), true)
check("combat log registered", core:IsEventRegistered("COMBAT_LOG_EVENT_UNFILTERED"), true)
check("roster built at load", ns.Roster:IsMember("Player-2"), true)

-- a combat-log event reaches the damage table
local PARTY = COMBATLOG_OBJECT_AFFILIATION_PARTY | COMBATLOG_OBJECT_REACTION_FRIENDLY | COMBATLOG_OBJECT_TYPE_PLAYER
local MOB = COMBATLOG_OBJECT_AFFILIATION_OUTSIDER | COMBATLOG_OBJECT_REACTION_HOSTILE | COMBATLOG_OBJECT_TYPE_NPC
F.cleu = { F.world.now, "SWING_DAMAGE", false, "Player-2", "Fullbis", PARTY, 0, "Creature-1", "Mob", MOB, 0,
  321, -1, 1, 0, 0, nil, false, false, false, n = 20 }
core:GetScript("OnEvent")(core, "COMBAT_LOG_EVENT_UNFILTERED")
check("combat log counted", ns.Damage:Totals()["Player-2"], 321)
check("fight started", ns.Fight:State(), "running")
check("start refreshed the window", ns.Layout.views.damage.headerRight:GetText(), "0:00")

-- the driver: Fight:Tick once per second, damage redrawn while running
local ticks = 0
local realTick = ns.Fight.Tick
ns.Fight.Tick = function(self) ticks = ticks + 1 return realTick(self) end
local onUpdate = core:GetScript("OnUpdate")
for _ = 1, 6 do F.world.now = F.world.now + 0.5 onUpdate(core, 0.5) end
check("tick once per second", ticks, 3)
check("damage header follows the timer", ns.Layout.views.damage.headerRight:GetText(), "0:03")

-- events: roster changes rebuild, combat end freezes
F.unit("party2", "Player-3", "Latejoin", "MAGE", { combat = false })
F.world.numGroup = 2
core:GetScript("OnEvent")(core, "GROUP_ROSTER_UPDATE")
check("roster rebuilt on change", ns.Roster:IsMember("Player-3"), true)
F.world.units.player.combat, F.world.units.party1.combat = false, false
for _ = 1, 2 do F.world.now = F.world.now + 0.5 onUpdate(core, 0.5) end
check("fight frozen after the group left combat", ns.Fight:State(), "frozen")
check("frozen header shown", ns.Layout.views.damage.headerRight:GetText():sub(1, 10), "Last fight")

-- /cp toggles the window, /cp reset, /cp menu
local slash = SlashCmdList.COMBATPULSE
check("slash registered", SLASH_COMBATPULSE1 .. " " .. SLASH_COMBATPULSE2, "/cp /combatpulse")
slash("")
check("/cp hides", ns.Layout.windows.main:IsShown(), false)
check("hidden remembered", CombatPulseDB.hidden, true)
slash("")
check("/cp shows again", ns.Layout.windows.main:IsShown(), true)
CombatPulseDB.positions.main = { "TOPLEFT", "TOPLEFT", 5, 5 }
slash("reset")
check("/cp reset clears positions", CombatPulseDB.positions.main, nil)
slash("menu")
check("/cp menu opens the menu", F.menu ~= nil, true)

-- the menu
local lock = F.findMenu(F.menu, "Lock position")
check("menu: lock checkbox", lock and lock.kind, "Checkbox")
lock.b()
check("menu: lock toggles", CombatPulseDB.locked, true)
check("menu: lock shows selected", lock.a(), true)
local s110 = F.findMenu(F.menu, "110%")
check("menu: scale radio", s110 and s110.kind, "Radio")
s110.b()
check("menu: scale saved", CombatPulseDB.scale, 1.1)
check("menu: scale applied", select(1, ns.Layout.windows.main:GetScale()), 1.1)
local split = F.findMenu(F.menu, "Two windows")
split.b()
check("menu: layout radio applies", CombatPulseDB.layout, "split")
check("menu: layout selected", split.a(), true)
F.findMenu(F.menu, "Reset position").a()
check("menu: reset position", next(CombatPulseDB.positions), nil)

-- the report button in the Damage header, its menu, and /cp report
local V2 = ns.Layout.views
check("damage header has a report button", rawget(V2.damage, "reportButton") ~= nil and V2.damage.reportButton:IsShown(), true)
check("threat header has none", rawget(V2.threat, "reportButton"), nil)
F.world.inRaid, F.world.numGroup = false, 1
V2.damage.reportButton:GetScript("OnClick")(V2.damage.reportButton)
check("report menu: own chat window", F.findMenu(F.menu, "My chat window") ~= nil, true)
check("report menu: say", F.findMenu(F.menu, "Say") ~= nil, true)
check("report menu: party when grouped", F.findMenu(F.menu, "Party") ~= nil, true)
check("report menu: no raid outside a raid", F.findMenu(F.menu, "Raid"), nil)
check("report menu: no guild outside a guild", F.findMenu(F.menu, "Guild"), nil)
local printed = #F.printed
F.findMenu(F.menu, "My chat window").a()
check("report menu: prints to your chat", #F.printed > printed, true)
F.sent = {}
F.findMenu(F.menu, "Party").a()
check("report menu: sends to party", F.sent[1] and F.sent[1][2], "PARTY")
F.sent = {}
printed = #F.printed
slash("report")
check("/cp report prints to your chat", #F.printed > printed and #F.sent == 0, true)
slash("report say")
check("/cp report say sends to say", F.sent[1] and F.sent[1][2], "SAY")
