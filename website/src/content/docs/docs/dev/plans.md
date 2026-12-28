---
title: Plans
description: What may come next in O++, what is only an idea so far, and what was left out on purpose.
sidebar: { order: 1 }
---

This section is for people who work on O++, or want to know why it is the way it is. It holds plans, experiments and measurements. Nothing here is a promise, and there are no dates.

## Next

- **Loops that read a file line by line.** The code inside `for line in io.lines()` and `for word in s:gmatch()` isn't compiled as a loop yet, because the built-in function that delivers the next line stops the recording.
- **LuaJIT's own benchmarks** where O++ is furthest behind, at 0.78 to 0.86 times its speed: `ray`, `recursive-ack`, `scimark-fft` and `partialsums`.
- **Luau's benchmarks**, where O++ is 0.41 times as fast as LuaJIT in `sieve`, 0.64 in `scimark` and 0.65 in `cdx`.
- **Larger programs**, in `bench/programs`: typically 1.22 times as fast as LuaJIT, but 0.8 to 0.9 times its speed in `dijkstra`, `lib_inspect` and `words`. In 15 other libraries that nobody had tuned for, it was typically 1.09×. The slowest were lua-graph (0.52×), pdf-lua and lua-channels (both 0.72×).
- **Random tests for speed.** They run the same random program under different compiler settings and report those that are unexpectedly slow. The idea is from the paper on [Jittery](https://arxiv.org/html/2603.06551v1).
- **Leaving compiled code at random points**, to test the way back to the interpreter more often than normal programs do.

## Stretch goals

- **[Java and the JVM](/docs/dev/jvm/):** run O++ inside Java programs.

## Ideas

- **Luau and Kahlua modes**, on top of the Lua 5.1 rules, as LuaJIT mode is. Luau adds a lot of syntax, such as types, `continue` and `+=`. Kahlua is a smaller Lua 5.1, but its programs mostly need [Java objects](/docs/dev/jvm/).
- A shorter way for `x % 1.5` and other divisors that are written in the program.
- Reading source files in pieces, so that loading a large file needs less memory for a moment.
- Downloads for ARM64, on Linux, Windows and Macs. O++ [works there](/docs/dev/platforms/#arm64) and can be built from source.

## Left out on purpose

- **Faster `math.atan` and `math.random(100)`:** the faster versions could give other results than standard Lua.
- **8-byte values everywhere**, not [only in lists](/docs/dev/8-byte-lists/): Lua 5.5's whole numbers have 64 bits, so there is no room for a type. It would also mean rewriting most of O++.

## Language modes

Lua 5.5, Lua 5.1 and LuaJIT share one engine. `lua/mode.blood` has a `Mode` for each: a short list of the rules in which they differ, which the parser, the library and the machine code ask for. Library functions that only some modes have are in Lua, in the same file. A new version of Lua would get its own `Mode` there.

## Working on the code

How loops are compiled, and the rules for changing that, is in [the loop compiler](/docs/dev/loop-compiler/). Shorter notes on testing, measuring, releasing and what was tried without gain are in the [`notes` folder](https://github.com/lutvzn/oplusplus/tree/main/notes) of the source.

## Adding a page

Put a Markdown file with a `title` in `website/src/content/docs/docs/dev/`. The menu picks it up by itself. How to build and test O++ is in the [README](https://github.com/lutvzn/oplusplus#test).
