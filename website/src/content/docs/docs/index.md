---
title: O++ documentation
description: What O++ is, and where to find what in its documentation.
---

O++ is a Lua 5.5 interpreter and JIT compiler written in [Blood](https://blood-lang.org/). You can run scripts with it, or build it into programs written in Blood, C, Python and other languages.

Commands, file names and code spell it `opp`, since names in Blood and C can't contain `+`.

```sh
opp -e 'print("Hello from " .. _VERSION)'
```

## Where to go

- **Run a script:** [install O++](/docs/install/), then see the [command line](/docs/command-line/).
- **Try it first:** the [playground](/playground/) runs in your browser.
- **Put Lua in your program:** from [Blood](/docs/guides/blood/), or from [C, Python and others](/docs/guides/c-and-python/).
- **Write O++ programs:** [Lua 5.5 with some additions](/docs/guides/opp/).
- **Use existing Lua code:** [modules written in C](/docs/guides/c-modules/) and [Lua 5.1 programs](/docs/guides/lua-51/).
- **Find out how it works:** [from source to machine code](/docs/internals/compiler/), [decimal numbers](/docs/internals/decimals/) and [memory](/docs/internals/memory/).
- **Work on O++:** [plans](/docs/dev/plans/), experiments and measurements.

Lua itself is described in the [Lua 5.5 manual](https://www.lua.org/manual/5.5/). These pages only cover what is particular to O++.

:::note
These pages describe the current source code. A downloaded release can be older; where that matters, the page says so.
:::
