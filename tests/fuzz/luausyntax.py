# Sources in Luau with tokens left out, doubled, swapped or put in: what the compiler says to each.
import os, random, re, sys
r = random.Random(int(sys.argv[1]))
here = os.path.dirname(os.path.abspath(__file__))
part = re.compile(r'--\[\[.*?\]\]|--[^\n]*|`[^`\n]*`|"[^"\n]*"|\'[^\'\n]*\'|[A-Za-z_]\w*|\d[\w.]*|\.\.\.|\.\.=|\.\.|::|->|//=|//|[-+*/%^]=|[=~<>]=|\s+|.', re.S)
text = open(here + '/../luau/refused.luau', encoding='latin1').read()
# Where an attribute has arguments, Luau names another mistake first than we do if there are several.
pieces = [s for s in text.split('[==[\n')[1].split('\n]==]')[0].split('\n----\n') if '@[' not in s]
other = part.findall(re.sub(r'@\[.*', '', open(here + '/../luau/syntax.luau', encoding='latin1').read()))
words = ['local', 'const', 'export', 'type', 'function', 'end', 'if', 'then', 'else', 'elseif', 'while', 'do', 'repeat', 'until', 'for', 'in', 'return', 'break', 'continue', 'and', 'or', 'not', 'nil', 'true', 'x', 'y', 'typeof', 'read', '@native']
signs = ['(', ')', '{', '}', '[', ']', '<', '>', ',', ';', ':', '::', '->', '.', '..', '...', '=', '==', '~=', '+=', '..=', '?', '|', '&', '-', '#', '*', '//', '^', '1', '0x1p', '"a"', '`a`', '`a{', '}b{', '}`', '\n', '--[[', '!', '"', '\\']
def source():
    if r.random() < .5: t = part.findall(' '.join(r.sample(pieces, r.randint(1, 2))))
    else:
        i = r.randrange(len(other) - 60)
        t = other[i:i + r.randint(5, 60)]
    for _ in range(r.choice([0, 1, 1, 1, 2, 3])):
        if not t: break
        i, k = r.randrange(len(t)), r.random()
        if k < .3: del t[i]
        elif k < .65: t.insert(i, ' ' + r.choice(words + signs) + ' ')
        elif k < .75: t.insert(i, t[i])
        elif k < .85: t[i] = ' ' + r.choice(words + signs) + ' '
        else:
            j = r.randrange(len(t))
            t[i], t[j] = t[j], t[i]
    return ''.join(t)
print('local function try(s) local f, e = loadstring(s, "=s") print(f and "ok" or e) end')
for _ in range(40): print('try("%s")' % ''.join(c if ' ' <= c <= '~' and c not in '"\\' else '\\%03d' % ord(c) for c in source()))
