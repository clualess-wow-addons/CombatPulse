local addonName, ns = ...

-- Turns the damage totals and the threat list into display rows: a window of up to N rows starting after a
-- scroll offset, your own row kept on screen (pinned first or last with your real rank), bar length as a
-- fraction of the top value. Both return rows, the total count and the (clamped) offset.
local floor, sort, tostring = math.floor, table.sort, tostring

local damageRows, damagePool, order = {}, {}, {}
local threatRows, threatPool = {}, {}

local totalsRef
local function byTotal(a, b)
  local ta, tb = totalsRef[a], totalsRef[b]
  if ta == tb then return a < b end
  return ta > tb
end

local function take(rows, pool, i)
  local r = pool[i]
  if not r then r = {} pool[i] = r end
  rows[i] = r
  return r
end

-- which ranks to show: up to maxRows after `offset`; your rank replaces the first slot when the window is
-- below you, the last when it is above you. Returns the number shown and the clamped offset.
local ranks = {}
local function window(count, myRank, maxRows, offset)
  local n = math.min(count, maxRows)
  offset = math.max(0, math.min(offset or 0, count - n))
  for i = 1, n do ranks[i] = offset + i end
  if myRank and n > 0 then
    if myRank <= offset then
      ranks[1] = myRank
    elseif myRank > offset + n then
      ranks[n] = myRank
    end
  end
  return n, offset
end

function ns.DamageRows(totals, duration, playerGUID, maxRows, offset)
  wipe(damageRows)
  wipe(order)
  for guid in pairs(totals) do order[#order + 1] = guid end
  if #order == 0 then return damageRows, 0, 0 end
  totalsRef = totals
  sort(order, byTotal)
  local top = totals[order[1]]
  local myRank
  for i, guid in ipairs(order) do if guid == playerGUID then myRank = i break end end
  local n
  n, offset = window(#order, myRank, maxRows, offset)
  for i = 1, n do
    local rank = ranks[i]
    local guid = order[rank]
    local total = totals[guid]
    local r = take(damageRows, damagePool, i)
    r.name, r.class = ns.Damage:Info(guid)
    r.name = r.name or "?"
    r.isPlayer = guid == playerGUID
    r.rank = rank
    r.fraction = top > 0 and total / top or 0
    r.left = ns.FormatAmount(total)
    r.right = tostring(floor(total / duration + 0.5)) -- rounded, like Details
  end
  return damageRows, #order, offset
end

function ns.ThreatRows(list, playerGUID, maxRows, offset)
  wipe(threatRows)
  if #list == 0 then return threatRows, 0, 0 end
  local top = list[1].pct
  local myRank
  for i, e in ipairs(list) do if e.guid == playerGUID then myRank = i break end end
  local n
  n, offset = window(#list, myRank, maxRows, offset)
  for i = 1, n do
    local rank = ranks[i]
    local e = list[rank]
    local r = take(threatRows, threatPool, i)
    r.name, r.class = e.name or "?", e.class
    r.isPlayer = e.guid == playerGUID
    r.rank = rank
    r.fraction = top > 0 and e.pct / top or 0
    r.left = nil
    r.right = ns.FormatPercent(e.pct)
  end
  return threatRows, #list, offset
end
