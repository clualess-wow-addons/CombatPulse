-- The addon must not need Blizzard's deprecated combat-log globals (Deprecated_CombatLog.lua only loads
-- while the loadDeprecationFallbacks setting is on): COMBATLOG_OBJECT_* and CombatLogGetCurrentEventInfo.
local saved = {}
for k, v in pairs(_G) do
  if type(k) == "string" and (k:match("^COMBATLOG_OBJECT_") or k == "CombatLogGetCurrentEventInfo") then saved[k] = v end
end
for k in pairs(saved) do _G[k] = nil end
C_CombatLog = { GetCurrentEventInfo = function() return table.unpack(F.cleu, 1, F.cleu.n or #F.cleu) end }

local ok, err = pcall(function()
  F.unit("player", "Player-1", "Fakecrits", "WARRIOR", { combat = true })
  CombatPulseDB = nil
  local ns = F.load("Format.lua", "Roster.lua", "Damage.lua", "Fight.lua", "Threat.lua", "Rows.lua",
    "UI/Table.lua", "UI/Window.lua", "UI/Layout.lua", "UI/Menu.lua", "Core.lua")
  local core = CombatPulseCoreFrame
  core:GetScript("OnEvent")(core, "ADDON_LOADED", "CombatPulse")
  -- flags as numbers: mine + friendly + player hitting hostile npc
  F.cleu = { F.world.now, "SWING_DAMAGE", false, "Player-1", "Fakecrits", 0x511, 0, "Creature-1", "Mob", 0xa48, 0,
    250, -1, 1, 0, 0, nil, false, false, false, n = 20 }
  core:GetScript("OnEvent")(core, "COMBAT_LOG_EVENT_UNFILTERED")
  return ns.Damage:Totals()["Player-1"]
end)
for k, v in pairs(saved) do _G[k] = v end
C_CombatLog = nil
check("works without the deprecated combat-log globals", ok and err, 250)
if not ok then print("  " .. tostring(err)) end
