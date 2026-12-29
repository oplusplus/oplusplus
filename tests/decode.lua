-- 64-bit integers in encoded data that is decoded before anything needed the FFI (LuaJIT wants it loaded then). Prints only mistakes.
local buffer = require "string.buffer"
local t = {} for i = 1, 40 do t[i] = { "k" .. i, i } end t[41] = "XXXXXXXX"
local s = buffer.encode(t):gsub("%(XXXXXXXX", (string.char(16, 5, 0, 0, 0, 0, 0, 0, 0)))
local buf = buffer.new():put(s)
for k, d in ipairs { buffer.decode(s), (buf:decode()) } do
  local junk = {} for i = 1, 300 do junk[i] = { "j" .. i, {} } end
  local bad = 0 for i = 1, 40 do if type(d[i]) ~= "table" or d[i][1] ~= "k" .. i or d[i][2] ~= i then bad = bad + 1 end end
  if bad > 0 or tostring(d[41]) ~= "5LL" then print("FAIL decode.lua", k, bad, d[41]) os.exit(1) end
end
