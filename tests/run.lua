-- Offline test runner: lua tests/run.lua (from the repo root)
-- Runs every tests/test_*.lua against the fake client in tests/fake.lua.
F = dofile("tests/fake.lua")

local total, failed = 0, 0

local function same(a, b)
  if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 1e-9 end
  return a == b
end

function check(label, got, want)
  total = total + 1
  local ok = same(got, want)
  if not ok then failed = failed + 1 end
  print(("%-64s %s"):format(label, ok and "ok" or ("FAIL got " .. tostring(got) .. ", want " .. tostring(want))))
end

local files = {}
local p = io.popen("ls tests/test_*.lua 2>/dev/null")
for line in p:lines() do files[#files + 1] = line end
p:close()
table.sort(files)

for _, file in ipairs(files) do
  print("== " .. file)
  F.reset()
  local ok, err = pcall(dofile, file)
  if not ok then
    total, failed = total + 1, failed + 1
    print("ERROR " .. tostring(err))
  end
end

if failed == 0 then
  print(("OK: %d checks"):format(total))
  os.exit(0)
else
  print(("FAILED: %d of %d"):format(failed, total))
  os.exit(1)
end
