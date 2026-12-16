local addonName, ns = ...

-- The damage table as chat lines: a header, then every player "1. Name 38.2k (910)", packed several per line
-- (each line at most maxLen characters) so a 40-player raid fits in a handful of messages.
function ns.ReportLines(maxLen)
  local state = ns.Fight:State()
  local lines = {}
  local mob = ns.Damage:TopTarget()
  lines[1] = ("Combat Pulse damage%s, %s %s:"):format(mob and (" vs " .. mob) or "",
    state == "running" and "current fight" or "last fight", ns.FormatDuration(ns.Fight:Duration()))
  local rows = ns.DamageRows(ns.Damage:Totals(), ns.Fight:Duration(), nil, math.huge)
  local line = ""
  for _, r in ipairs(rows) do
    local entry = ("%d. %s %s (%s)"):format(r.rank, r.name, r.left, r.right)
    if line == "" then
      line = entry
    elseif #line + 2 + #entry <= maxLen then
      line = line .. ", " .. entry
    else
      lines[#lines + 1] = line
      line = entry
    end
  end
  if line ~= "" then lines[#lines + 1] = line end
  return lines
end

local function tell(msg)
  DEFAULT_CHAT_FRAME:AddMessage(msg)
end

-- channel: "SELF" (your own chat window), "SAY", "PARTY", "RAID" or "GUILD"
function ns.SendReport(channel)
  if ns.Fight:State() == "empty" then return tell("Combat Pulse: no fight yet.") end
  if channel == "PARTY" and not IsInGroup() then return tell("Combat Pulse: you're not in a group.") end
  if channel == "RAID" and not IsInRaid() then return tell("Combat Pulse: you're not in a raid.") end
  if channel == "GUILD" and not IsInGuild() then return tell("Combat Pulse: you're not in a guild.") end
  for _, line in ipairs(ns.ReportLines(255)) do
    if channel == "SELF" then tell(line) else SendChatMessage(line, channel) end
  end
end
