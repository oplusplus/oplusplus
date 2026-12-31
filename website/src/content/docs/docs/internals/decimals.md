---
title: Decimal numbers
description: How O++ calculates remainders of decimals exactly, and how it prints them quickly.
sidebar: { order: 2 }
---

O++ gives the same decimal results as standard Lua, to the last digit. This page explains two places where that and speed pull in different directions.

## Remainders

`a % b` is what remains of `a` after taking away `b` as often as it fits. The obvious formula is the one LuaJIT uses:

```lua
a - math.floor(a / b) * b
```

It rounds after every step, and those small errors show:

| | Standard Lua and O++ | LuaJIT |
|---|---|---|
| `1 % 0.1` | 0.09999999999999995 | 0 |
| `5.3 % 0.1` | 0.099999999999999534 | 0.099999999999999645 |
| `5 % math.huge` | 5.0 | nan |

The first line may look better in LuaJIT. But the number stored for `0.1` is slightly more than a tenth, so it fits into 1 only nine times, and the rest is almost another `0.1`.

### Exact and still fast

Standard Lua calls the C function `fmod`, which is exact but slow. O++ divides, cuts off the decimals, and then uses one processor instruction that multiplies and subtracts with a single rounding (FMA):

```text
q = trunc(a / b)
r = a - q * b        -- rounded once
```

With a quotient below 2^52, `r` is exact. The rounded division can make `q` one too big, and then `r` has the opposite sign of `b`. Lua's `%` needs `b` added in just that case anyway, so one check of the sign settles both.

Very large or very small numbers go to `fmod`.

### On processors without FMA

Since release 0.4, O++ also runs on processors without that instruction. There, it gets the same exact result from ordinary multiplications, as long as the quotient is below 2^26:

- A divisor such as `1.5` or `360` uses so few binary digits that `q * b` is exact by itself.
- Any other divisor, such as `0.1`, is split into two halves. Each half times `q` is exact, and the parts are subtracted one after the other.

On the same processor, this takes 2.7 to 3.0 ns instead of 2.2. O++ picks the method when it first makes machine code.

### What it costs

Nanoseconds for each `x % 1.5` in a loop, on an Intel Core i7-13620H:

| | Time |
|---|---|
| Standard Lua | 12.6 |
| O++ before | 5.8 |
| **O++ now** | **2.2** |
| LuaJIT | 1.1 |

The exact formula itself is as fast as LuaJIT's. The rest of the time goes to the checks for size, sign and zero that make the result right in every case.

## Printing

Most decimals can't be stored exactly, so printing one means deciding how many digits to show. Lua 5.5 tries 15 digits. If those don't read back as the same number, it prints 17:

```lua
print(0.1)        --> 0.1
print(0.1 + 0.2)  --> 0.30000000000000004
```

Done literally, that is up to two conversions to text and one back. O++ uses [Russ Cox's method](https://research.swtch.com/fp) from January 2026, which turns a decimal into digits with one or two multiplications and a table of powers of ten. The test whether 15 digits are enough then needs no text at all.

Nanoseconds for each number:

| | Standard Lua | O++ before | O++ now | LuaJIT |
|---|---|---|---|---|
| `tostring(x)` | 459 | 152 | **100** | 121 |
| `("%.14g"):format(x)` | 359 | 167 | **110** | 120 |
| `("%.2f"):format(x)` | 316 | 118 | **98** | 108 |

LuaJIT's `tostring` prints 14 digits at most, so it has less to do.

## How it is tested

[`tests/numbers.lua`](https://github.com/oplusplus/oplusplus/blob/main/tests/numbers.lua) goes through remainders of ordinary, huge, tiny and special numbers, and through many formats. Its output has to match standard Lua's on every change.

The code is in [`lua/scale.blood`](https://github.com/oplusplus/oplusplus/blob/main/lua/scale.blood) for printing, and in `Asm.modulo` in [`lua/jit.blood`](https://github.com/oplusplus/oplusplus/blob/main/lua/jit.blood) for remainders.
