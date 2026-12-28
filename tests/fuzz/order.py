# Random programs that compare strings with each other in loops and functions, and take whole parts with math.modf.
import random, sys
r = random.Random(int(sys.argv[1]))
c = r.choice
p = print
p('local sub, char, modf, floor = string.sub, string.char, math.modf, math.floor')
p('local words = { %s }' % ', '.join(c(["'%s'" % ''.join(c(['a', 'b', 'foo', '1', '2', '\\0', '\\200', 'zz']) for _ in range(r.randint(0, 4))), "('%s'):rep(%d) .. '%s'" % (c('ab'), r.randint(1, 40), c('abc'))]) for _ in range(r.randint(3, 30))))
p('local nums = { %s }' % ', '.join(c(['%d', '%d.25', '-%d.75', '%d.5']) % r.randint(0, 40) for _ in range(r.randint(3, 20))))
p('local text = "%s"' % ''.join(c('abcxyz09 ') for _ in range(40)))
def word(v='i'):
    return c([f'words[{v} % #words + 1]', f'words[{v} % #words + 1]', 'best', 'key', f'sub(text, {v} % 30 + 1, {v} % 30 + {r.randint(1, 4)})', f'char(97 + {v} % 26)', "'foo'", f"('w' .. {v} % 30)", 'text'])
def cond():
    x = f'{word()} {c(["<", "<=", ">", ">="])} {word()}'
    if r.random() < .2: x = f'not ({x})'
    if r.random() < .2: x = f'{x} {c(["and", "or"])} n % {r.randint(2, 7)} == 0'
    return x
def num(): return c(['modf(nums[i % #nums + 1])', 'modf(nums[i % #nums + 1])', f'modf(i / {r.randint(2, 9)})', f'modf(-i / {r.randint(2, 9)})', 'floor(nums[i % #nums + 1])'])
def stmt(d=0):
    k = r.random()
    if k < .35: return f'if {cond()} then n = n + {c(["1", "i", "2"])} {"else " + stmt(d + 1) if d < 2 and r.random() < .5 else ""} end'
    if k < .5: return f'if {word()} {c("<>")} best then best = {word()} end'
    if k < .7: return f'local z{d} = {num()} n = (n + z{d}) % 10007'
    if k < .8: return f'key = {word()}'
    if k < .9: return f'if less({word()}, {word()}) then n = n + 3 end'
    return f'm = {cond()}'
p('local function less(a, b) if a < b then return true elseif a > b then return false end return a == b and nil end')
for f in range(r.randint(1, 3)):
    p(f'local function f{f}(k) local n, best, key, m = 0, words[1], words[k % #words + 1], false')
    p(f'  for i = 1, {r.randint(20, 90)} do ' + ' '.join(stmt() for _ in range(r.randint(1, 4))) + ' end')
    p('  return n, #best, #key, m, best < key end')
    p(f'for k = 1, {r.randint(3, 30)} do print(f{f}(k)) end')
