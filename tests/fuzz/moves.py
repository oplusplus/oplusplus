"""moves.py SEED: random `table.move` (and in Luau `table.create`) between lists of all lengths, with gaps, keys behind the end,
numbers that need wide cells, and collections. Each result is compared with a copy made by hand. The same program runs in all modes."""
import random, sys
r = random.Random(int(sys.argv[1])); c = r.choice
print("""local move = table.move or function(a, f, e, t, b) b = b or a if e >= f then if t > e or t <= f or a ~= b then for i = 0, e - f do b[t + i] = a[f + i] end else for i = e - f, 0, -1 do b[t + i] = a[f + i] end end end return b end
local create = table.create or function(n, v) local t = {} if v ~= nil then for i = 1, n do t[i] = v end end return t end
local lines = 0
local function sum(t) local n, s = 0, 0 for k, v in next, t do n = n + 1 s = (s + (type(k) == 'number' and k * 7 or 3) * (type(v) == 'number' and v % 1000 or type(v) == 'table' and v[1] or 5)) % 1000003 end return n .. ' ' .. string.format('%.2f', s) end
local function byhand(a, f, e, t, b)
  local out, tmp = {}, {}
  for k, v in next, b do out[k] = v end
  for i = f, e do tmp[i] = a[i] end
  for i = f, e do out[t + i - f] = tmp[i] end
  return out
end
local function check(what, a, f, e, t, b)
  local want = byhand(a, f, e, t, b)
  move(a, f, e, t, b)
  for k, v in next, want do if b[k] ~= v then error(what .. ': wrong at ' .. tostring(k)) end end
  for k, v in next, b do if want[k] ~= v then error(what .. ': too much at ' .. tostring(k)) end end
  lines = lines + 1 print(what, sum(b))
end""")
wide = r.random() < .3
def value(): return c(["i", "i", "i / 2", "{ i }", "tostring(i)", "i % 2 == 0", "0", "-i"] + (["2^60 + i * 4096", "9007199254740991 - i"] if wide else []))
def make(k):
    n = r.choice([0, 1, 2, 3, 7, 8, 9, 31, 64, r.randint(0, 150)])
    if r.random() < .25: print("local t%d = create(%d, %s)" % (k, n, c(["0", "'x'", "1.5", "true", "nil", "{ 4 }"])))
    else: print("local t%d = {} for i = 1, %d do t%d[i] = %s end" % (k, n, k, value()))
    if r.random() < .25: print("t%d[%d] = %s" % (k, r.randint(1, n + 9), c(["nil", "nil", "7", "'y'"])))
    if r.random() < .15: print("t%d.x = 1" % k)
    return n
sizes = [make(k) for k in range(4)]
for step in range(r.randint(10, 40)):
    a, b = r.randrange(4), r.randrange(4)
    n = r.randint(0, sizes[a] + (3 if r.random() < .2 else 0)); f = r.randint(1, max(1, sizes[a] - n + 1)) if r.random() < .5 else 1
    if r.random() < .05: f = r.randint(-3, 0)
    t = c([1, 1, 2, r.randint(1, sizes[b] + 1), sizes[b] + 1, r.randint(-2, sizes[b] + 5)])
    print("check('%d %d>%d %d,%d,%d', t%d, %d, %d, %d, t%d)" % (step, a, b, f, f + n - 1, t, a, f, f + n - 1, t, b))
    if t >= 1: sizes[b] = max(sizes[b], t + n - 1)
    if sizes[b] > 600: print("t%d = { 1, 2 }" % b); sizes[b] = 2
    k = r.random()
    if k < .3: print("t%d[%d] = %s" % (b, sizes[b] + 1, c(["5", "{ 6 }", "'z'"]))); sizes[b] += 1
    elif k < .4: print("collectgarbage()" if r.random() < .5 else "for i = 1, 300 do local x = { i, { i } } end")
    elif k < .5 and sizes[b]: print("t%d[%d] = nil" % (b, r.randint(1, sizes[b])))
print("""local s = 0
for i = 1, 200 do local d = move(t0, 1, 5, 1, create(i %% 9, 1)) s = (s + (type(d[1]) == 'number' and d[1] %% 97 or 1) + i) %% 100003 end
print(string.format('%.2f', s), lines)""".replace("%%", "%"))
