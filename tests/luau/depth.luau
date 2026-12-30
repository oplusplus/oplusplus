local t=os.clock()
local function lap(n) print(n, os.clock()-t > 0.5 and os.clock()-t or "") t=os.clock() end
function stackinfinite() return stackinfinite() end
print(pcall(stackinfinite)) lap(1)
function stackover() return pcall(stackover) end
local res = {pcall(stackover)}
print(#res) lap(2)
local calllimit=20000
function recurse(n) return n <= 1 and 1 or recurse(n-1) + 1 end
print(pcall(recurse, calllimit-3)) print(pcall(recurse, calllimit-2)) lap(3)
print(xpcall(recurse, function() return string.reverse("ko") end, calllimit - 2))
print(xpcall(recurse, function() return recurse(calllimit) end, calllimit - 2)) lap(4)
print(pcall(function(x) for x in (function(...) pcall(recursivepcall) end) do end; return 123 end)) lap(5)
function weird() coroutine.yield(weird) weird() end
print(pcall(function() for _ in coroutine.wrap(pcall), weird do end end)) lap(6)
function recursivepcall(...) pcall(recursivepcall) end
print(pcall(function(x) for x in recursivepcall do end; return 123 end)) lap(7)
local count = 0
local function foo() count += 1 pcall(1) coroutine.wrap(foo)() end
print(pcall(foo)) print(count) lap(8)
