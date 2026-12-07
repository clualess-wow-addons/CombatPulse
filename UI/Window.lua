local addonName, ns = ...

-- A movable dark panel that holds one or two table views.
local WHITE = "Interface\\Buttons\\WHITE8X8"
local NAMES = { main = "CombatPulseWindow", damage = "CombatPulseDamageWindow", threat = "CombatPulseThreatWindow" }

function ns.CreateWindow(id)
  local w = CreateFrame("Frame", NAMES[id], UIParent, "BackdropTemplate")
  w.id = id
  w:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  w:SetBackdropColor(0.07, 0.08, 0.10, 0.92)
  w:SetBackdropBorderColor(1, 1, 1, 0.08)
  w:SetMovable(true)
  w:SetClampedToScreen(true)
  w:SetFrameStrata("MEDIUM")
  w:SetToplevel(true)
  w:SetSize(280, 120)
  w:SetAlpha(1)

  function w:SetDimmed(dimmed)
    self:SetAlpha(dimmed and 0.8 or 1)
  end

  return w
end
