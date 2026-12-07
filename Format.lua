local addonName, ns = ...

local floor, format = math.floor, string.format

-- 950 / 38.2k / 382.4k / 1.24m
function ns.FormatAmount(n)
  n = n or 0
  if n < 1e3 then return format("%d", floor(n)) end
  if n < 1e6 then return format("%.1fk", n / 1e3) end
  return format("%.2fm", n / 1e6)
end

-- m:ss
function ns.FormatDuration(seconds)
  local s = floor(seconds or 0)
  return format("%d:%02d", floor(s / 60), s % 60)
end

-- 92% for 91.8 (rounded, like ThreatClassic2)
function ns.FormatPercent(p)
  return format("%d%%", floor((p or 0) + 0.5))
end
