-- Built-in functions in every kind of call, once and then hot: how many results there are, and which.
local load = loadstring or load
local calls = { "math.modf(2.5)", "math.floor(2.5)", "math.ceil(2.5)", "math.abs(-2)", "math.max(1,2)", "math.min(1,2,0)", "math.sqrt(4)", "math.sin(0)", "math.fmod(7,3)", "math.atan(1)", "math.exp(0)", "math.log(1)", "math.frexp(8)", "math.ldexp(1,3)",
"table.insert({1},2)", "table.remove({1,2})", "table.remove({})", "table.remove({1,2,3},1)", "table.concat({1,2})", "table.unpack({1,2,3})", "unpack({1,2,3})", "unpack({})", "table.unpack({1,2,3},2)", "table.pack(1,2)", "table.sort({2,1})", "table.move({1},1,1,2)",
"select(2,'a','b','c')", "select('#',1,2)", "select(-1,1,2)", "select(3,1)", "string.byte('abc')", "string.byte('abc',1,3)", "string.byte('abc',9)", "string.byte('')", "string.char(65,66)", "string.char()", "string.find('abc','b')", "string.find('abc','(b)(c)')", "string.find('abc','x')", "string.find('abc','b',1,true)", "string.match('abc','(a)(b)')", "string.match('abc','x')", "string.match('abc','b')", "string.gsub('abc','b','x')", "string.gsub('abc','%w',{a=1})", "('a'):gmatch('a')()", "('a'):gmatch('b')()", "string.sub('abc',2)", "string.sub('abc',2,2)", "string.rep('a',3)", "string.upper('a')", "string.lower('A')", "string.reverse('ab')", "string.len('ab')", "string.format('%d',3)", "string.format('x')",
"('abc'):byte(1,2)", "('abc'):find('c')", "('a b'):match('(%w) (%w)')", "('abc'):gsub('%w','%0%0')", "('abc'):sub(1,1)", "('abc'):len()",
"tostring(1)", "tostring('a')", "tonumber('12')", "tonumber('z')", "tonumber('ff',16)", "type(1)", "getmetatable('').__index == string", "getmetatable({})", "setmetatable({},nil) ~= nil", "rawget({5},1)", "rawset({},1,2) ~= nil", "rawequal(1,1)", "rawlen and rawlen({1})", "next({7})", "next({})", "ipairs({}) ~= nil", "pcall(error,1)", "pcall(select,2,1,2,3)", "pcall(function(...) return ... end,1,2)", "pcall(function() end)", "xpcall(function() return 1,2 end,print)", "assert(1,2,3)", "coroutine.wrap(function() return 1,2 end)()", "coroutine.wrap(function() coroutine.yield(3,4) end)()", "coroutine.resume(coroutine.create(function() return 1,2 end))", "coroutine.isyieldable()", "coroutine.running() ~= nil", "os.time{year=2020,month=1,day=1,hour=12} > 0", "io.write('')  ~= nil", "load('return 1,2')()", "(function() end)()", "(function(...) return ... end)(1,2,3)", "bit.band(7,3)", "bit.tohex(255)", "bit.bnot(1)", "bit.lshift(1,3)", "math.type(1)", "math.tointeger(3.0)", "math.ult(1,2)", "utf8.char(228)", "utf8.codepoint('äb',1,-1)", "utf8.len('äb')", "utf8.offset('äb',2)", "string.pack('i4',7)", "string.unpack('i4','\\7\\0\\0\\0')", "string.packsize('i4')" }
local function show(...) local r = { select("#", ...) } for i = 1, select("#", ...) do local v = select(i, ...) r[#r + 1] = type(v) == "table" and "table" or type(v) == "function" and "function" or tostring(v) end return table.concat(r, " ") end
local shapes = { tail = "local function f() return %s end", two = "local function f() local a, b = %s return a, b end", three = "local function f() local a, b, c = %s return a, b, c end", none = "local function f() local x = 5 local _ = nil; (function() end)(%s) return x end",
  last = "local function f() return 'z', %s end", mid = "local function f() return (%s) end", tab = "local function f() local t = { %s } return #t, t[1], t[2] end", tab2 = "local function f() local t = { 'z', %s } return #t, t[1], t[2], t[3] end", arg = "local function g(...) return select('#', ...), ... end local function f() return g(%s) end", arg2 = "local function g(...) return select('#', ...), ... end local function f() return g('q', %s) end",
  up = "local function g() return %s end local function f() local a, b, c = g() return a, b, c end", up2 = "local function g() return %s end local function f() return g() end", loop = "local function f() local a, b, c for i = 1, 60 do a, b, c = %s end return a, b, c end", loop2 = "local function f() local n = 0 for i = 1, 60 do n = n + select('#', %s) end return n end", loop3 = "local function g() return %s end local function f() local a, b, c for i = 1, 60 do a, b, c = g() end return a, b, c end" }
local order = {} for k in pairs(shapes) do order[#order + 1] = k end table.sort(order)
for _, c in ipairs(calls) do
  if pcall(assert(load("return " .. c))) then
    for _, k in ipairs(order) do
      local body = shapes[k]:gsub("%%s", function() return c end)
      local f = assert(load(body .. " return f"))()
      local cold = show(f())
      for i = 1, 60 do f() end
      local hot = show(f())
      print(c, k, hot, cold == hot and "" or "COLD WAS " .. cold)
    end
  end
end
