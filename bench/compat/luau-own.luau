-- What the benchmarks need and Luau's own program lacks. bench/vs-luau.py puts this before each of them, for Luau and O++ alike.
local arg = { ... }
local parts, held, tell = {}, 0, print
-- Its `print` always ends the line, so what is written waits for the end of one.
local function flush() if held > 0 then tell(table.concat(parts, "", 1, held)) held = 0 end end
local function write(s)
  s = tostring(s)
  if string.byte(s, -1) == 10 then
    held += 1 parts[held] = string.sub(s, 1, -2) flush()
  else held += 1 parts[held] = s end
end
-- A global, as two programs use it in code that they make.
io = { write = function(...) for i = 1, select("#", ...) do write((select(i, ...))) end end }
local function print(...)
  if held == 0 then return tell(...) end
  local t = { ... } for i = 1, select("#", ...) do t[i] = tostring(t[i]) end
  write(table.concat(t, "\t")) flush()
end
local bit, modules = {}, {}
do
  local b32 = bit32
  local function sign(x) if x >= 2147483648 then return x - 4294967296 end return x end
  function bit.tobit(x) return sign(b32.band(x)) end
  function bit.bnot(x) return sign(b32.bnot(x)) end
  function bit.band(a, b, c, ...) if c then return sign(b32.band(a, b, c, ...)) end return sign(b32.band(a, b)) end
  function bit.bor(a, b, c, ...) if c then return sign(b32.bor(a, b, c, ...)) end return sign(b32.bor(a, b)) end
  function bit.bxor(a, b, c, ...) if c then return sign(b32.bxor(a, b, c, ...)) end return sign(b32.bxor(a, b)) end
  function bit.lshift(a, n) return sign(b32.lshift(a, n % 32)) end
  function bit.rshift(a, n) return sign(b32.rshift(a, n % 32)) end
  function bit.arshift(a, n) return sign(b32.arshift(a, n % 32)) end
  function bit.rol(a, n) return sign(b32.lrotate(a, n)) end
  function bit.bswap(a) return sign(b32.byteswap(a)) end
  function bit.tohex(a) return string.format("%08x", b32.band(a)) end
end
function modules.bit() return bit end
local loaded = {}
local function require(name)
  if not modules[name] then error("no module " .. tostring(name)) end
  loaded[name] = loaded[name] or modules[name](name)
  return loaded[name]
end
