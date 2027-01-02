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
| `--sandbox` | runs a program [without access to the system, and with limits](#sandbox) |
| `--steps n` | the same, but `n` instructions may run instead of 10 million |
| `--res size` | reserves about `size` megabytes of addresses, instead of 240 |
| `--no-res` | reserves none at the start |
| `--opp` | runs [O++ programs](#o-programs), as files that end in `.opp` do without it. From 0.8 on |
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
- **Modules:** `require` also finds [`.opp` files in the program's folder](/docs/guides/opp/#modules).

[What O++ adds to Lua](/docs/guides/opp/) has a page of its own, and so has [moving from Lua](/docs/guides/from-lua/).

## Tools

These take files and folders instead of a script. [More about them](/docs/guides/tools/).

| Option | What it does |
|---|---|
| `--check` | finds mistakes without running the program |
| `--test` | runs the tests in `*_test.opp` and `*_test.lua` files |
| `--fmt` | sets the spacing |

They need a version newer than 0.8, and have to come before the script's name: `opp check` runs a file called `check`.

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

## Sandbox

```sh
opp --sandbox script.lua
opp --steps 100000000 -m 256 script.lua
```

For scripts that you haven't written yourself. It works in every language and needs a version newer than 0.8.

- **What is gone:** `io`, `require` and `package`, `debug`, `dofile`, `loadfile`, and LuaJIT's `jit` and `ffi`. `os` only has `clock`, `date`, `difftime` and `time`. `load` takes source text, but no bytecode. Environment variables such as `LUA_INIT` are ignored.
- **What is left:** the rest of the language and its libraries, `print`, and the script's arguments.

| Limit | Default | Change it with |
|---|---|---|
| Instructions | 10 million | `--steps` |
| Memory | 64 MB | `-m` |
| Nested calls | 200 | |
| Tables at the same time | 262,144 | |
| Time | 10 seconds, or 1 for each million steps if that is more | `--steps` |

At a limit the program ends with a message and exit code 1. Scripts can't catch that. Long work inside one built-in function, such as a pattern with many repetitions, counts as many instructions.

Programs are only interpreted there, as each instruction is counted. So `--sandbox` is slower than usual.

Programs in [Blood](/docs/guides/blood/#sandbox) and [C](/docs/guides/c-and-python/#sandbox) can do the same with the scripts that they run.

This protects you from mistakes and careless scripts. Against someone who attacks O++ itself, also use what your system has, such as a container or a user without rights.

## Reserve addresses

O++ reserves 240 MB of addresses when it starts, so that its lists of objects can grow without being copied. This isn't memory in use: the system only hands out memory that is written to.

```sh
opp --no-res script.lua
opp --res 480 script.lua
```

- **`--no-res`** is for systems that limit addresses, such as with `ulimit -v`. Some programs run a few percent slower. Machine code still gets an area of 32 MB, once there is any.
- **`--res 480`** also covers loaded code. That lowers the highest point while loading more than about 1 MB of Lua code by a few megabytes. More than 480 rarely helps, and a size that the system can't give stops O++ at the start.
