---
title: Command line
description: The options of the opp command.
---

`opp` takes the options of the standard `lua` command, and a few of its own.

```sh
opp [options] [script [args]]
```

| Option | What it does |
|---|---|
| `-e stat` | runs the text `stat` |
| `-i` | goes on interactively after the script |
| `-l mod` | loads library `mod` into global `mod` |
| `-l g=mod` | loads library `mod` into global `g` |
| `-v` | shows the version |
| `-E` | ignores environment variables |
| `-W` | turns warnings on |
| `--` | stops handling options |
| `-` | stops handling options and runs standard input |

Only in O++:

| Option | What it does |
|---|---|
| `-m size` | lets scripts use about `size` megabytes of memory |
| `--res size` | reserves about `size` megabytes of addresses, instead of 240 |
| `--no-res` | reserves none at the start |
| `--opp` | runs [O++ programs](#o-programs), as files that end in `.opp` do without it. Newer than 0.7.1 |
| `--lua51` | runs [programs written for Lua 5.1](/docs/guides/lua-51/) |
| `--luajit` | runs [programs written for LuaJIT](/docs/guides/lua-51/#what-luajit-mode-adds) |
| `--luau` | runs [programs written in Luau](/docs/guides/luau/), as files that end in `.luau` do without it |

## O++ programs

Files that end in `.opp` are written in O++: Lua 5.5 with some additions. To turn a Lua 5.5 script into one, rename it:

```sh
mv main.lua main.opp
opp main.opp
```

- **Without another name:** `opp --opp main.lua`. This also works with `-e` and `-`.
- **What counts:** first an option such as `--lua51`, then the script's ending, then the name that `opp` was started by and the script's first line. `--opp` can't be combined with an option for another language, and O++ has none of LuaJIT's options but `-joff`.
- **Modules:** `require` looks for `.lua` files, as always. `package.path = "./?.opp;" .. package.path` at the start of the script adds `.opp` files.

What O++ adds to Lua 5.5:

| Syntax | What it does |
|---|---|
| `a ?? b` | `a`, or `b` if `a` is nil. `false` stays `false`. `b` only runs if it is needed |
| `a?.b`, `a?.[k]`, `a?.(x)`, `a?.:m(x)`, `a:m?.(x)` | nil if what is before `?.` is nil, and nothing after it runs |
| `a?.b = c` | does nothing if `a` is nil, and `c` does not run |
| `x -> x + 1` | a function that returns an expression |
| <code>&#124;a, b&#124; -> a + b</code>, <code>&#124;&#124; -> 7</code> | the same with several parameters or none. `...` and `...rest` work too |
| `x -> do ... end` | a function with statements |

- `??` binds as `or` does, from left to right: `1 + n ?? 5` is `(1 + n) ?? 5`, and `false ?? 1 or 2` is `(false ?? 1) or 2`.
- `a?.b.c` is nil if `a` is nil, but an error if only `a.b` is. `a?.b?.c` allows both.
- `x -> f(x)` returns all results of `f`, `x -> (f(x))` only the first.

## LuaJIT's options

With `--luajit`, these work as in LuaJIT.

| Option | What it does |
|---|---|
| `-joff`, `-jon` | runs without or with the compiler |
| `-jp` | shows where a program spends its time. `-jp=vl` adds the callers and lines, and `-jp=a,file` writes the annotated source to `file` |
| `-b in out` | saves a script as bytecode, for O++ only. `-b` alone lists its options |
| `-O...` | is accepted, but has no effect |

## Limit memory

```sh
opp -m 64 script.lua
```

A script that needs more gets the error `not enough memory`. It can catch that with `pcall` and carry on. There is no limit unless you set one.

The limit counts what scripts hold, so the process as a whole takes somewhat more.

## Reserve addresses

O++ reserves 240 MB of addresses when it starts, so that its lists of objects can grow without being copied. This isn't memory in use: the system only hands out memory that is written to.

```sh
opp --no-res script.lua
opp --res 480 script.lua
```

- **`--no-res`** is for systems that limit addresses, such as with `ulimit -v`. Some programs run a few percent slower. Machine code still gets an area of 32 MB, once there is any.
- **`--res 480`** also covers loaded code. That lowers the highest point while loading more than about 1 MB of Lua code by a few megabytes. More than 480 rarely helps, and a size that the system can't give stops O++ at the start.
