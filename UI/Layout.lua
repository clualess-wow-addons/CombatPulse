local addonName, ns = ...

-- The three layouts (side by side, stacked, two windows), window positions, scale, and filling the tables.
local Layout = { windows = {}, views = {} }
ns.Layout = Layout

local MAX_ROWS = 10
local EMPTY = {}
local MODES = { side = true, stacked = true, split = true }
local WIDTH = { side = { damage = 210, threat = 170 }, stacked = 210, split = { damage = 210, threat = 170 } }
-- top-left corners: windows grow downward as rows appear, so the header (drag handle, switch) stays put
local DEFAULTS = {
  main = { "TOPLEFT", "CENTER", 250, 80 },
  damage = { "TOPLEFT", "CENTER", 250, 80 },
  threat = { "TOPLEFT", "CENTER", 250, -200 },
}

local function window(id)
  local w = Layout.windows[id]
  if not w then
    w = ns.CreateWindow(id)
    Layout.windows[id] = w
  end
  return w
end

local function views()
  local V = Layout.views
  if not V.damage then
    V.damage = ns.CreateTableView(UIParent, "Damage")
    V.threat = ns.CreateTableView(UIParent, "Threat")
    V.damage:AddReportButton(function(button) if ns.ShowReportMenu then ns.ShowReportMenu(button) end end)
    V.damage.onScroll = function() Layout:Refresh("damage") end
    V.threat.onScroll = function() Layout:Refresh("threat") end
  end
  return V.damage, V.threat
end

local function place(view, parent, point, anchor, relPoint, width)
  view:SetParent(parent)
  view:ClearAllPoints()
  view:SetPoint(point, anchor, relPoint, point == "TOPLEFT" and anchor == parent and 1 or 0, anchor == parent and -1 or 0)
  view:SetViewWidth(width)
end

function Layout:Apply(mode)
  if not MODES[mode] then mode = "side" end
  ns.db.layout = mode
  local D, T = views()
  if mode == "split" then
    if self.windows.main then self.windows.main:Hide() end
    local wd, wt = window("damage"), window("threat")
    place(D, wd, "TOPLEFT", wd, "TOPLEFT", WIDTH.split.damage)
    place(T, wt, "TOPLEFT", wt, "TOPLEFT", WIDTH.split.threat)
    D:ShowSwitch(true)
    T:ShowSwitch(true)
    wd:Show()
    wt:Show()
  else
    if self.windows.damage then self.windows.damage:Hide() end
    if self.windows.threat then self.windows.threat:Hide() end
    local m = window("main")
    if mode == "side" then
      place(D, m, "TOPLEFT", m, "TOPLEFT", WIDTH.side.damage)
      place(T, m, "TOPLEFT", D, "TOPRIGHT", WIDTH.side.threat)
      D:ShowSwitch(false)
      T:ShowSwitch(true)
    else
      place(T, m, "TOPLEFT", m, "TOPLEFT", WIDTH.stacked)
      place(D, m, "TOPLEFT", T, "BOTTOMLEFT", WIDTH.stacked)
      T:ShowSwitch(true)
      D:ShowSwitch(false)
    end
    m:Show()
  end
  D:SetSwitchMode(mode)
  T:SetSwitchMode(mode)
  self:ApplyScale() -- before placing: positions are in the window's own (scaled) units
  self:RestorePositions()
  self:Refresh()
end

-- window sizes follow the tables
function Layout:Resize()
  local D, T = self.views.damage, self.views.threat
  if not D then return end
  local mode = ns.db.layout
  if mode == "split" then
    self.windows.damage:SetSize(D.width + 2, D:GetHeight() + 2)
    self.windows.threat:SetSize(T.width + 2, T:GetHeight() + 2)
  elseif mode == "side" then
    self.windows.main:SetSize(D.width + T.width + 2, math.max(D:GetHeight(), T:GetHeight()) + 2)
  else
    self.windows.main:SetSize(T.width + 2, T:GetHeight() + D:GetHeight() + 2)
  end
end

function Layout:Refresh(part)
  local D, T = self.views.damage, self.views.threat
  if not D then return end
  local state = ns.Fight:State()
  local playerGUID = UnitGUID("player")
  if part ~= "threat" then
    local right
    if state == "running" then
      right = ns.FormatDuration(ns.Fight:Duration())
    elseif state == "frozen" then
      right = "Last fight · " .. ns.FormatDuration(ns.Fight:Duration())
    else
      right = "No fight yet"
    end
    D:SetHeader("Damage", right)
    if state == "empty" then
      D:SetRows(EMPTY)
    else
      D:SetRows(ns.DamageRows(ns.Damage:Totals(), ns.Fight:Duration(), playerGUID, MAX_ROWS, D.offset))
    end
  end
  if part ~= "damage" then
    local list, _, dimmed = ns.Threat:Display()
    T:SetHeader("Threat", "") -- no mob name: it crowded the header (the chat report names the fight's mob)
    T:SetRows(ns.ThreatRows(list, playerGUID, MAX_ROWS, T.offset))
    T:SetDimmed(dimmed and true or false)
  end
  local frozen = state == "frozen"
  for _, w in pairs(self.windows) do w:SetDimmed(frozen) end
  self:Resize()
end

-- back to the top of both tables (a new fight starts)
function Layout:ResetScroll()
  for _, v in pairs(self.views) do v.offset = 0 end
end

-- Pins the window by its top-left corner (so new rows grow it downward) and saves that spot. Used after a
-- drag, because the game re-anchors a dragged frame at whatever point it likes (e.g. LEFT, which grows both ways).
function Layout:SavePosition(w)
  local left, top = w:GetLeft(), w:GetTop()
  if not (left and top) then return end
  w:ClearAllPoints()
  w:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  ns.db.positions[w.id] = { "TOPLEFT", "BOTTOMLEFT", left, top }
end

function Layout:RestorePositions()
  for id, w in pairs(self.windows) do
    local p = ns.db.positions[id] or DEFAULTS[id]
    w:ClearAllPoints()
    w:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    -- positions saved by older versions used other anchor points: convert them to a top-left pin
    if ns.db.positions[id] and p[1] ~= "TOPLEFT" then self:SavePosition(w) end
  end
end

function Layout:ResetPositions()
  wipe(ns.db.positions)
  self:RestorePositions()
end

function Layout:ApplyScale()
  for _, w in pairs(self.windows) do w:SetScale(ns.db.scale or 1) end
end
