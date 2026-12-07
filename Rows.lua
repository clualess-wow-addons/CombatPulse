local addonName, ns = ...

-- Turns the damage totals and the threat list into display rows: top N, your own row kept on screen
-- (replacing the last one with your real rank), bar length as a fraction of the top value.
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

-- picks which ranks to show: the first maxRows, or the first maxRows-1 plus yours
local function visible(count, myRank, maxRows)
  local n = math.min(count, maxRows)
  local pinned = myRank and myRank > maxRows
  return n, pinned
end

function ns.DamageRows(totals, duration, playerGUID, maxRows)
  wipe(damageRows)
  wipe(order)
  for guid in pairs(totals) do order[#order + 1] = guid end
  if #order == 0 then return damageRows end
  totalsRef = totals
  sort(order, byTotal)
  local top = totals[order[1]]
  local myRank
  for i, guid in ipairs(order) do if guid == playerGUID then myRank = i break end end
  local n, pinned = visible(#order, myRank, maxRows)
  for i = 1, n do
    local rank = (pinned and i == n) and myRank or i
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
  return damageRows
end

function ns.ThreatRows(list, playerGUID, maxRows)
  wipe(threatRows)
  if #list == 0 then return threatRows end
  local top = list[1].pct
  local myRank
  for i, e in ipairs(list) do if e.guid == playerGUID then myRank = i break end end
  local n, pinned = visible(#list, myRank, maxRows)
  for i = 1, n do
    local rank = (pinned and i == n) and myRank or i
    local e = list[rank]
    local r = take(threatRows, threatPool, i)
    r.name, r.class = e.name or "?", e.class
    r.isPlayer = e.guid == playerGUID
    r.rank = rank
    r.fraction = top > 0 and e.pct / top or 0
    r.left = nil
    r.right = ns.FormatPercent(e.pct)
  end
  return threatRows
end
