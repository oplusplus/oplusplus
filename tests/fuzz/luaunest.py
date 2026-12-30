# Random Luau: parentheses, `else if` chains and `do` blocks in each other, which the compiler reads in loops, with types and operators between them.
import random,sys
r=random.Random(int(sys.argv[1])); c=r.choice
def e(d):
    if d<=0: return c(['a','b','t.x','t[1]','f(a)','2','0.5','-1','#s','g(a, b)','nil','true','s'])
    k=r.random()
    if k<.4: return '('*(n:=r.randint(1,4))+e(d-1)+')'+''.join(c([')',' + '+e(0)+')',' :: any)',' .. "z")',' == '+e(0)+')',' and '+e(0)+')',' or '+e(0)+')',' :: number * 2)']) for _ in range(n-1))
    if k<.55: return 'if '+e(d-1)+' then '+e(d-1)+c([' else if ',' elseif '])+e(0)+' then '+e(0)+' else '+e(d-1)
    if k<.65: return '('+e(d-1)+')'+c(['.x','[1]',':m(1)','(2)','{1}','"q"',' :: any'])
    if k<.75: return c(['-','not ','#'])+'('+e(d-1)+')'
    return e(d-1)+c([' + ',' * ',' - ',' .. ',' < ',' == ',' and ',' or ',' ^ ',' // '])+e(d-1)
def s(d):
    k=r.random()
    if k<.35 and d: return 'do '+' '.join(s(d-1) for _ in range(r.randint(0,3)))+c([' end',' end;',' return end' if r.random()<.1 else ' end'])
    if k<.5: return 'local a'+c([' ',': number ','; local b '])+'= '+e(2)
    if k<.6 and d: return 'for i = 1, 2 do '+s(d-1)+c([' continue',' break',''])+' end'
    if k<.7: return '('+e(1)+')'+c(['.x = 1','.y += 2','(1)',';'])
    return 'out('+e(3)+')'
print('''local function out(...) local n = {...} for i = 1, select("#", ...) do n[i] = if type(n[i]) == "table" then "T" elseif type(n[i]) == "function" then "F" else tostring(n[i]) end print(table.concat(n, " ")) end
local function f(x) return x, 2 end local function g(...) return ... end local s = "abc"
local t = setmetatable({x = 3, 4, m = function(self, y) return y end}, {__call = function(_, y) return y end})''')
for i in range(150):
    src=s(3).replace(']]','] ]')
    print(f'do local fn, er = loadstring([==[local out, f, g, s, t, a, b = ... {src}]==], "=x") if fn then local ok, m = pcall(fn, out, f, g, s, t, {r.randint(-3,5)}, 1.5) print({i}, ok, m) else print({i}, er) end end')
