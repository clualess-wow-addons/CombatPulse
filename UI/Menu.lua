local addonName, ns = ...

-- Right-click menu on a window header (and /cp menu): lock, scale, layout, reset position.
local SCALES = { 0.8, 0.9, 1, 1.1, 1.25 }
local LAYOUTS = { { "side", "Side by side" }, { "stacked", "Stacked" }, { "split", "Two windows" } }

function ns.ShowMenu(owner)
  MenuUtil.CreateContextMenu(owner, function(_, root)
    root:CreateTitle("CombatPulse")
    root:CreateCheckbox("Lock position",
      function() return ns.db.locked == true end,
      function() ns.db.locked = not ns.db.locked end)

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
