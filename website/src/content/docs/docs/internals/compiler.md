---
title: From source to machine code
description: How O++ runs a Lua program, and when it compiles it.
sidebar: { order: 1 }
---

O++ starts by interpreting a program, and compiles the parts that turn out to matter.

1. **Bytecode.** The source becomes a list of simple instructions, as in standard Lua.
2. **Interpreter.** It runs those instructions one by one, and counts how often each function and loop runs.
3. **Machine code for functions.** A function or loop that has run 40 times is compiled to x86-64 or ARM64 code.
4. **Machine code for loops.** Hot loops are also recorded: O++ watches one round, including the functions it calls, and compiles exactly that path as a whole.

## Why recording helps

Lua doesn't say what type a variable has, so every `a + b` could mean many things. During the recorded round, O++ sees what the values really are. The compiled loop then checks that this still holds and does only the work that is left.

- Numbers stay in processor registers instead of memory.
- Short functions and methods become part of the loop that calls them.
- Things that can't change during the loop are looked up once, before it.

## When a guess is wrong

Each check has a way out. If a value has another type than expected, the machine code puts everything back where the interpreter expects it, and the interpreter goes on from there. A way out that is taken often gets machine code of its own.

These exits are where mistakes would hide, so the tests run many random programs whose values change in the middle of a loop, and compare the results with standard Lua.

## Safety

Memory for machine code is never writable and executable at the same time.

## Functions that call themselves

A recursive function can skip most of what a call needs: O++ checks once that the name still means the same function, and then jumps straight to the start of its own code.

## Where to look

[`lua/jit.blood`](https://github.com/oplusplus/oplusplus/blob/main/lua/jit.blood) compiles functions, [`lua/trace.blood`](https://github.com/oplusplus/oplusplus/blob/main/lua/trace.blood) records loops and [`lua/tcode.blood`](https://github.com/oplusplus/oplusplus/blob/main/lua/tcode.blood) turns recordings into code. The rules for changing them are in [the loop compiler](/docs/dev/loop-compiler/).
