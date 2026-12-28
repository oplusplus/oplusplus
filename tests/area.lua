-- Machine code for more and more functions, until the room for it was full many times over: a new loop still gets code after that.
local load = loadstring or load
local function time()
  local f = load("local x = 0 for i = 1, 2e6 do x = x + i % 3 end return x")
  local s = os.clock()
  local x = f()
  return os.clock() - s, x
end
local first, x = time()
first = math.min(first, (time()))
local t = 0
for k = 1, 1500 do
  local f = load("local s = ... for i = 1, 300 do s = s + i * " .. k .. " % 7 end for i = 1, 300 do s = s - i % 5 end return s")
  t = t + f(0) + f(1)
end
local last = math.min(time(), (time()))
print(x, t, last < first * 2.5)
