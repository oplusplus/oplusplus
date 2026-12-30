-- Large, negative and fractional numbers in string.format and bit32. Beside it is what Luau 0.751 prints for this.
for _, n in {0x87c37b91, 2^31, 2^31+1, 2^32, 2^40+1, 2^53, 2^60, 2^63, 2^64, 1e20, -1, -2^31, -2^31-1, -2^40, -2^63, -1e20, 1.5, -1.5, 1/0, -1/0, 0/0, 2^63.5, "7", "0x90000000"} do
  local r = {}
  for _, f in {"%d", "%i", "%u", "%x", "%X", "%o", "%08x", "%02x", "%5d", "%-20d|", "%+d", "%#x", "%.3d", "%c", "%s", "%*", "%q"} do local ok, s = pcall(string.format, f, n) r[#r+1] = (string.gsub(string.gsub(s, "%c", "?"), "-nan", "nan")) end
  print((string.gsub(tostring(n), "-nan", "nan")), table.concat(r, " "))
end
local b = bit32
print(string.format("%08x %x %X", 0x87c37b91, 4294967295, 2^31), string.format("%x", b.bnot(0)))
print(string.format("%x %x %o %d %u", 2^40+1, -1, 2^33, 2^53, 2^35))
local big = {0x87c37b91, 2^32+5, 2^33+7, 2^40+3, 2^52+1, 2^53, 2^53+2, 2^60, 2^63, 2^64, 1e20, 1e300, -1, -2^31, -2^32-3, -2^40, -2^53, -2^62, -2^63, -2^64, -1e20, 0.5, 1.5, 2.5, -0.5, -1.5, -2.5, 4294967295.5, 1/0, -1/0, 0/0}
for i, x in big do
  local r = {}
  for _, f in {b.bor, b.band, b.bxor, b.bnot, b.byteswap, b.countlz, b.countrz} do r[#r+1] = tostring(f(x)) end
  for _, f in {b.bor, b.band, b.bxor} do r[#r+1] = tostring(f(x, 0xFFFF00)) end
  for _, f in {b.lshift, b.rshift, b.arshift, b.lrotate, b.rrotate} do for _, n in {0, 1, 31, 32, 33, -1} do r[#r+1] = tostring(f(x, n)) end end
  print("bits", i, table.concat(r, " "))
end
