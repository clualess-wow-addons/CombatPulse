local addonName, ns = ...

-- Right-click menu on a window header (and /cp menu): lock, damage table on/off, scale, layout, reset position.
local SCALES = { 0.8, 0.9, 1, 1.1, 1.25 }
local LAYOUTS = { { "side", "Side by side" }, { "stacked", "Stacked" }, { "split", "Two windows" } }

function ns.ShowMenu(owner)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Combat Pulse")
    root:CreateCheckbox("Lock position",
      function() return ns.db.locked == true end,
      function() ns.db.locked = not ns.db.locked end)
    root:CreateCheckbox("Damage table",
      function() return not ns.db.damageHidden end,
      function() ns.Layout:ToggleDamage() end)

    local scale = root:CreateButton("Scale")
    for _, s in ipairs(SCALES) do
      scale:CreateRadio(math.floor(s * 100 + 0.5) .. "%",
        function() return ns.db.scale == s end,
        function() ns.db.scale = s ns.Layout:ApplyScale() end)
    end

    local layout = root:CreateButton("Layout")
    for _, entry in ipairs(LAYOUTS) do
      local mode, label = entry[1], entry[2]
      layout:CreateRadio(label,
        function() return ns.db.layout == mode end,
        function() ns.Layout:Apply(mode) end)
    end

    root:CreateButton("Reset position", function() ns.Layout:ResetPositions() end)
  end)
end

-- Report button: where to send the damage table.
function ns.ShowReportMenu(owner)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("Report damage")
    root:CreateButton("My chat window", function() ns.SendReport("SELF") end)
    root:CreateButton("Say", function() ns.SendReport("SAY") end)
    if IsInGroup() then root:CreateButton("Party", function() ns.SendReport("PARTY") end) end
    if IsInRaid() then root:CreateButton("Raid", function() ns.SendReport("RAID") end) end
    if IsInGuild() then root:CreateButton("Guild", function() ns.SendReport("GUILD") end) end
  end)
end
