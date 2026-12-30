-- bit32 and buffer in compiled code: hashing with all of them.
local b = buffer.create(64)
local function mix(n)
  local h, s = 0x811c9dc5, 0
  for i = 1, n do
    h = bit32.bxor(h, i)
    h = bit32.lrotate(h, 5) + bit32.rrotate(h, 3)
    h = bit32.band(h + bit32.lshift(h, i % 32), 0xffffffff)
    s += bit32.countlz(h) + bit32.countrz(h) + bit32.extract(h, i % 16, 8)
    h = bit32.replace(h, s, i % 8, 9)
    h = bit32.bor(bit32.arshift(h, 3), bit32.rshift(h, 7), bit32.byteswap(h))
    if bit32.btest(h, 4) then s -= 1 end
    buffer.writeu32(b, (i % 15) * 4, h)
    buffer.writeu8(b, i % 64, s)
    s += buffer.readi16(b, i % 63) + buffer.readu32(b, 8)
    buffer.writef32(b, 40, i / 3)
    buffer.writef64(b, 48, s)
    s += buffer.readf32(b, 40) - buffer.readf64(b, 48) % 7
    h = bit32.bnot(h)
  end
  return h, s
end
for i = 1, 5 do print(mix(1000 * i)) end
