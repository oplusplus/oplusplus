import random,sys
R=random.Random(int(sys.argv[1])); c=R.choice; r=R.random
N=["0","1","-1","2","3","7","-5","0.5","-2.5","1e10","1/0","-1/0","0/0","2^53","-0.0","1e-300","math.maxinteger","math.mininteger","i","i*0.5","i-20","x","y","s","'3'","nil"]
W=[3,6,6,6,5,4,3,6,6,1,1,1,1,1,1,1,1,1,12,12,12,8,8,6,.3,.2]
def n(): return R.choices(N,W)[0]
def m(k=0):
    q=r()
    if k>2 or q<.25: return n()
    if q<.55: return "math.%s(%s)"%(c("sin cos tan asin acos exp log atan floor ceil abs sqrt".split()),m(k+1))
    if q<.62: return "math.%s(%s, %s)"%(c("atan max min fmod log".split()),m(k+1),m(k+1))
    if q<.68: return c(["math.random()","math.random(%s)"%c(["5","100","i","1","2^40"]),"math.random(%s, %s)"%(c(["-3","i","0"]),c(["9","i+1","1000"]))])
    if q<.72: return "(%s %s %s)"%(m(k+1),c(["<","<=",">","==","~="]),m(k+1))+" and 1 or 2.5"
    return "(%s %s %s)"%(m(k+1),c(["+","-","*","/","%","//","^","%","//"]),m(k+1))
def vals(): return ", ".join(m(1) for _ in range(R.randint(0,3)))
def y():
    q=r()
    if q<.3: return "co.yield(%s)"%vals()
    if q<.5: return "local a, b = yield(%s) x = a or x y = b or y"%vals()
    if q<.6: return "x = co.yield(%s) or x"%vals()
    if q<.66: return "out('in', yield(%s))"%vals()
    if q<.72: return "out(pcall(yield, %s))"%(vals() or "1")
    if q<.78: return "out(pcall(function(...) local q = co.yield(...) if q == 3 then error('e' .. i, 0) end return q end, %s))"%(vals() or "2")
    if q<.83: return "local t = {yield(%s)} s = s + #t"%vals()
    if q<.87: return "if i == %d then return %s end"%(R.randint(1,60),vals())
    if q<.90: return "if i == %d then error({}) end"%R.randint(20,90)
    if q<.94: return "for v in co.wrap(function(p, q) for j = 1, 3 do yield(j + %s) end end) do s = s + v end"%c(["0","0.5","i"])
    if q<.955: return "co.wrap(function() for j = 1, %d do s = s + j %% 3 * U %s end end)()"%(R.randint(2,80),c(["","x = x == j and 1 or j","O.v = j","if j % 30 == 0 then yield(j) end"]))
    if q<.97: return "local z = setmetatable({}, {__add = function(a, b) return (yield(b)) end}) local w = z + i s = s + (tonumber(w) or 0)"
    return "out(co.isyieldable(), co.status(co.running()))"
# Variables on the stack of the main program, which the loop of a coroutine reads and writes.
def far(): return c(["U = U + 1","U = (U + i) % 1000","s = s + U","s = s + V * O.v","V = V + 0.5","O = {v = i % 7}","O.v = O.v + 1","s = s + U + O.v","if i % 9 == 0 then V = i end","W = W .. '' s = s + #W","if U > 50 then U = 2.5 end"])
def body():
    L=["  local x, y, s = p or 1, q or 2.5, 0","  for i = 1, %d do"%c([3,50,70,90])]
    for _ in range(R.randint(1,3)):
        L.append("    "+(y() if r()<.6 else c(["s = s + (tonumber(%s) or 0)"%m(),"x = %s"%m(),"y = %s"%m()])))
        if "return" in L[-1] and "if" not in L[-1]: break
        if r()<.5: L.append("    "+far())
    return L+["  end","  return s, x"]
o=["local co, yield = coroutine, coroutine.yield math.randomseed(%d)"%R.randint(0,999),"local lines = 0",
"local function f(v) if type(v) == 'number' then if v ~= v then return 'nan' end return math.type(v) == 'float' and ('%.17g'):format(v) or tostring(v) end return type(v) == 'string' and v or type(v) == 'table' and 'T' or tostring(v):match('^%a+') end",
"local function out(...) lines = lines + 1 if lines > 4000 then return end local t = table.pack(...) for i = 1, t.n do t[i] = f(t[i]) end print(table.concat(t, ' ')) end"]
o+=["local U, V, W, O = 1, 2.5, 'ab', {v = 1}"]
K=R.randint(1,3)
for k in range(K): o+=["local function g%d(p, q, ...)"%k]+body()+["end"]
o+=["for round = 1, 3 do local x, y, s = 1, 2, 0 out(U, V, O.v) U = U + round"]
for k in range(R.randint(1,4)):
    g="g%d"%R.randrange(K); q=r()
    if q<.4: o+=["  do local h = co.create(%s) for i = 1, 100 do local ok, a, b = co.resume(h, %s) out(ok, a, b) if not ok or co.status(h) == 'dead' then break end end end"%(g,vals() or "i")]
    elif q<.6: o+=["  do local h = co.create(%s) for i = 1, 40 do out(co.resume(h, %s)) end out(co.close(h)) end"%(g,vals() or "i")]
    elif q<.8: o+=["  do local w = co.wrap(%s) for i = 1, 100 do local ok, a = pcall(w, %s) out(ok, a) if not ok then break end end end"%(g,vals() or "i")]
    elif q<.9: o+=["  do local w = co.wrap(%s) out(pcall(function() for i = 1, 100 do s = w(%s) if s == nil then break end out(s, (w(i))) end end)) end"%(g,vals() or "i")]
    else: o+=["  out(pcall(function() local n = 0 for a, b in co.wrap(%s), 1, 2 do n = n + 1 out(a, b) if n > 60 then break end end end))"%g]
o+=["end", "do local x, y, s = 1.5, 2, 0 for i = 1, 200 do s = %s out(s) if type(s) ~= 'number' then s = 0 end x = %s out(x) if type(x) ~= 'number' then x = 1 end end end"%(m(),m())]
print("\n".join(o))
