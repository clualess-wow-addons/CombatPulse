local addonName, ns = ...

-- One table (damage or threat): a header strip (title, right text, optional layout switch) and up to 10 rows
-- with class-colored gradient bars; your own row is red. Longer tables scroll with the mouse wheel.
local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = STANDARD_TEXT_FONT
local ROW_H, ROW_GAP, HEADER_H, PAD = 17, 2, 22, 5

ns.TABLE_ROW_H, ns.TABLE_ROW_GAP, ns.TABLE_HEADER_H, ns.TABLE_PAD = ROW_H, ROW_GAP, HEADER_H, PAD

local RED_FROM, RED_TO = { 1, 0.25, 0.25 }, { 0.7, 0.16, 0.16 }
local GREY = { r = 0.55, g = 0.57, b = 0.62 }

local function text(parent, size, r, g, b, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(FONT, size, "")
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetShadowOffset(1, -1)
  fs:SetTextColor(r, g, b, 1)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function tex(parent, layer, r, g, b, a)
  local t = parent:CreateTexture(nil, layer)
  t:SetTexture(WHITE)
  t:SetVertexColor(r, g, b, a)
  return t
end

-- ---------- layout switch: three small drawn icons ----------
local MODES = { "side", "stacked", "split" }
local ICON = { -- rectangles inside a 16x12 icon: { x, y, w, h } from the top-left
  side = { { 1, 1, 6, 10 }, { 9, 1, 6, 10 } },
  stacked = { { 1, 1, 14, 4 }, { 1, 7, 14, 4 } },
  split = { { 1, 1, 6, 5 }, { 9, 6, 6, 5 } },
}

local function createSwitch(header)
  local switch = CreateFrame("Frame", nil, header)
  switch:SetSize(3 * 20 + 4, 16)
  switch.buttons = {}
  local bg = tex(switch, "BACKGROUND", 0, 0, 0, 0.35)
  bg:SetAllPoints()
  for i, mode in ipairs(MODES) do
    local b = CreateFrame("Button", nil, switch)
    b:SetSize(20, 14)
    b:SetPoint("LEFT", switch, "LEFT", 2 + (i - 1) * 20, 0)
    b.on = tex(b, "BACKGROUND", 1, 1, 1, 0.14)
    b.on:SetAllPoints()
    b.parts = {}
    for k, r in ipairs(ICON[mode]) do
      local p = tex(b, "ARTWORK", 0.75, 0.77, 0.8, 1)
      p:SetSize(r[3], r[4])
      p:SetPoint("TOPLEFT", b, "TOPLEFT", 2 + r[1], -1 - r[2])
      b.parts[k] = p
    end
    b:SetScript("OnClick", function() ns.Layout:Apply(mode) end)
    switch.buttons[mode] = b
  end
  function switch:SetMode(mode)
    for m, b in pairs(self.buttons) do
      local active = m == mode
      b.on:SetShown(active)
      for _, p in ipairs(b.parts) do p:SetVertexColor(active and 1 or 0.48, active and 1 or 0.5, active and 1 or 0.55, 1) end
    end
  end
  return switch
end

-- ---------- rows ----------
local function createRow(view)
  local row = CreateFrame("Frame", nil, view)
  row:SetHeight(ROW_H)
  row.bg = tex(row, "BACKGROUND", 1, 1, 1, 0.04)
  row.bg:SetAllPoints()
  row.bar = row:CreateTexture(nil, "BORDER")
  row.bar:SetTexture(WHITE)
  row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
  row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
  row.name = text(row, 12, 1, 1, 1, "LEFT")
  row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
  row.right = text(row, 12, 1, 1, 1, "RIGHT")
  row.right:SetPoint("RIGHT", row, "RIGHT", -6, 0)
  row.left = text(row, 11, 0.78, 0.8, 0.84, "RIGHT")
  row.left:SetPoint("RIGHT", row.right, "LEFT", -8, 0)
  row.name:SetPoint("RIGHT", row.left, "LEFT", -6, 0)
  return row
end

local function fillRow(row, data, index, width)
  local name = data.name
  if data.rank ~= index then name = data.rank .. ". " .. name end
  row.name:SetText(name)
  row.right:SetText(data.right)
  if data.left then
    row.left:SetText(data.left)
    row.left:Show()
  else
    row.left:SetText("")
    row.left:Hide()
  end
  local from, to
  if data.isPlayer then
    from = CreateColor(RED_FROM[1], RED_FROM[2], RED_FROM[3], 0.9)
    to = CreateColor(RED_TO[1], RED_TO[2], RED_TO[3], 0.9)
  else
    local c = RAID_CLASS_COLORS[data.class or ""] or GREY
    from = CreateColor(c.r, c.g, c.b, 0.85)
    to = CreateColor(c.r * 0.78, c.g * 0.78, c.b * 0.78, 0.85)
  end
  row.bar:SetGradient("HORIZONTAL", from, to)
  row.bar:SetWidth(math.max(1, (data.fraction or 0) * width))
end

-- ---------- the table view ----------
function ns.CreateTableView(parent, title)
  local view = CreateFrame("Frame", nil, parent)
  view.title = title
  view.width = 250
  view.rows = {}
  view.offset, view.total, view.shown = 0, 0, 0
  view.damageToggle = false -- set by AddDamageToggle (the threat table only)

  local header = CreateFrame("Frame", nil, view)
  header:SetHeight(HEADER_H)
  header:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
  header:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, 0)
  tex(header, "BACKGROUND", 1, 1, 1, 0.03):SetAllPoints()
  local line = tex(header, "BORDER", 1, 1, 1, 0.06)
  line:SetHeight(1)
  line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
  line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
  view.header = header

  view.headerLeft = text(header, 10, 0.91, 0.91, 0.92, "LEFT")
  view.headerLeft:SetPoint("LEFT", header, "LEFT", 8, 0)
  view.headerRight = text(header, 10, 0.6, 0.63, 0.67, "RIGHT")

  view.switch = createSwitch(header)
  view.switch:SetPoint("RIGHT", header, "RIGHT", -4, 0)

  -- drag the window by the header; right-click opens the menu
  header:EnableMouse(true)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function()
    local window = view:GetParent()
    if window and window.StartMoving and not (ns.db and ns.db.locked) then window:StartMoving() end
  end)
  header:SetScript("OnDragStop", function()
    local window = view:GetParent()
    if window and window.StopMovingOrSizing then
      window:StopMovingOrSizing()
      if window.SetUserPlaced then window:SetUserPlaced(false) end
      ns.Layout:SavePosition(window)
    end
  end)
  header:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and ns.ShowMenu then ns.ShowMenu(view:GetParent()) end
  end)

  -- right side of the header, right to left: layout switch (if shown), damage button (if any), right text
  local function arrangeRight(self)
    local edge, gap = self.header, -8
    if self.switch:IsShown() then edge, gap = self.switch, -4 end
    if self.damageToggle then
      self.damageToggle:ClearAllPoints()
      self.damageToggle:SetPoint("RIGHT", edge, edge == self.header and "RIGHT" or "LEFT", gap, 0)
      edge, gap = self.damageToggle, -6
    end
    self.headerRight:ClearAllPoints()
    self.headerRight:SetPoint("RIGHT", edge, edge == self.header and "RIGHT" or "LEFT", gap, 0)
  end

  function view:ShowSwitch(show)
    self.switch:SetShown(show)
    arrangeRight(self)
  end

  -- a small "DMG" button that shows or hides the damage table; onClick() toggles, SetActive(shown) lights it
  function view:AddDamageToggle(onClick)
    local b = CreateFrame("Button", nil, self.header)
    b:SetSize(28, 16)
    tex(b, "BACKGROUND", 0, 0, 0, 0.35):SetAllPoints()
    b.on = tex(b, "BORDER", 1, 1, 1, 0.14)
    b.on:SetAllPoints()
    b.label = text(b, 9, 1, 1, 1, "CENTER")
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.label:SetText("DMG")
    function b:SetActive(active)
      self.active = active
      self.on:SetShown(active)
      if active then self.label:SetTextColor(1, 1, 1, 1) else self.label:SetTextColor(0.48, 0.5, 0.55, 1) end
    end
    b:SetScript("OnClick", function() onClick() end)
    b:SetScript("OnEnter", function(btn)
      GameTooltip:SetOwner(btn, "ANCHOR_TOP")
      GameTooltip:SetText(btn.active and "Hide damage table" or "Show damage table")
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetActive(true)
    self.damageToggle = b
    arrangeRight(self)
    return b
  end

  function view:SetSwitchMode(mode)
    self.switch:SetMode(mode)
  end

  -- a small chat-bubble button right after the title; onClick(button) opens the report menu
  function view:AddReportButton(onClick)
    local b = CreateFrame("Button", nil, self.header)
    b:SetSize(14, 14)
    b:SetPoint("LEFT", self.headerLeft, "RIGHT", 5, 0)
    b:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
    b:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIcon-Chat-Up")
    b:SetScript("OnClick", function(btn) onClick(btn) end)
    b:SetScript("OnEnter", function(btn)
      GameTooltip:SetOwner(btn, "ANCHOR_TOP")
      GameTooltip:SetText("Report damage to chat")
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.reportButton = b
    return b
  end

  -- mouse wheel: one row per notch; onScroll() redraws with the new self.offset
  view:EnableMouseWheel(true)
  view:SetScript("OnMouseWheel", function(self, delta)
    local offset = math.max(0, math.min(self.offset - delta, self.total - self.shown))
    if offset == self.offset then return end
    self.offset = offset
    if self.onScroll then self.onScroll() end
  end)

  -- thin marker in the right margin: where the visible rows sit in the whole table
  view.thumb = tex(view, "OVERLAY", 1, 1, 1, 0.3)
  view.thumb:SetWidth(2)

  function view:SetHeader(left, right)
    self.headerLeft:SetText(string.upper(left or ""))
    self.headerRight:SetText(right or "")
  end

  function view:SetViewWidth(width)
    self.width = width
    self:SetWidth(width)
  end

  function view:SetDimmed(dimmed)
    self:SetAlpha(dimmed and 0.55 or 1)
  end

  -- rows: what to draw; total, offset: the whole table's size and where this window starts (for scrolling)
  function view:SetRows(rows, total, offset)
    self.total, self.offset, self.shown = total or #rows, offset or 0, #rows
    local inner = self.width - 2 * PAD
    for i, data in ipairs(rows) do
      local row = self.rows[i]
      if not row then row = createRow(self) self.rows[i] = row end
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -(HEADER_H + PAD + (i - 1) * (ROW_H + ROW_GAP)))
      row:SetWidth(inner)
      fillRow(row, data, i, inner)
      row:Show()
    end
    for i = #rows + 1, #self.rows do self.rows[i]:Hide() end
    local shown = math.max(#rows, 1)
    local track = shown * ROW_H + (shown - 1) * ROW_GAP
    self:SetHeight(HEADER_H + 2 * PAD + track)
    if self.total > #rows then
      self.thumb:ClearAllPoints()
      self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", -1, -(HEADER_H + PAD + track * self.offset / self.total))
      self.thumb:SetHeight(math.max(6, track * #rows / self.total))
      self.thumb:Show()
    else
      self.thumb:Hide()
    end
  end

  view:ShowSwitch(false)
  view:SetHeader(title, "")
  view:SetRows({})
  return view
end
