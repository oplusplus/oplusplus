-- Values that a module exports, and what compiling it says. Beside it is what Luau 0.751 prints for this.
local f, e = loadstring([[
export local x, y = 1
export const c = { 5 }
export function get() return x, y, c[1] end
export function set(v) x = v y = x end
x += 1
local before = get
export type T = number
]] .. "local z = get", "=m")
print(e)
local m = f()
print(m.x, m.y, m.c[1], m.get())
print(pcall(m.set, 9))
print(pcall(function() m.new = 1 end))
local n = 0
for k in pairs(m) do n += 1 end
print(n)
print(type(loadstring("export type T = number")()), loadstring("export type T = number return 5")())
print(select("#", loadstring("local x = 1")()))
