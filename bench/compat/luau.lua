-- What Luau's benchmarks need and other engines lack: for LUA_INIT. Each program runs as often as its argument says.
unpack = unpack or table.unpack
math.pow = math.pow or function(a, b) return a ^ b end
table.create = table.create or function(n, v) local t = {} if v ~= nil then for i = 1, n do t[i] = v end end return t end
-- One of them looks for arguments of its own.
local runs = tonumber(arg[1]) arg[1] = nil
package.loaded.bench_support = { runCode = function(f, name) for _ = 1, runs do f() end print(name) end }
