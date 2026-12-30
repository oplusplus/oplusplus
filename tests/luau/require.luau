-- Modules: paths, aliases from .luaurc, and what goes wrong. Beside it is what Luau 0.751 prints for this.
print(require("./modules/lib/a").name, require("./modules/lib/a") == require("./modules/lib/b").x, require("./modules/lib/b").y)
for _, n in {"./modules/dir", "@lib/a", "@LIB/a", "@up/c", "@nope/x", "./modules/lib/bad", "./modules/lib/syn", "./modules/lib/two", "./modules/lib/none", "./modules/lib/yields", "./modules/lib/nil", "./modules/lib/dup", "./modules/lib/old", "lib/a", "/abs", "./missing", "", "./modules/lib/../lib/a", "../luau/modules/lib/a", "./modules/lib/cyc1", "@self/modules/lib/a", "./modules/lib/a.luau"} do
  local ok, e = pcall(require, n) print(n, ok, type(e) == "table" and "table" or e)
end
print(pcall(require)) print(pcall(require, 5)) print(pcall(require, {}))
x = 5 local f = require("./modules/lib/env") print(select(2, f()), f() == getfenv())
