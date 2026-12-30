-- An error that nothing catches. Beside it is what Luau 0.751 prints for this.
local function f(t) return t.x.y end
local function g() f({}) end
g()
