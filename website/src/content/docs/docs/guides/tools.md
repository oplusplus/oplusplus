---
title: Checker, tests and formatter
description: Find mistakes without running a program, run its tests, and tidy its spacing.
sidebar: { order: 1.6 }
---

Three tools are part of `opp`. They work with O++ and Lua 5.5 files, and nothing has to be set up.

```sh
opp --check            # find mistakes
opp --test             # run the tests
opp --fmt .            # tidy the spacing
```

- They take files and folders. A folder means all `.opp` and `.lua` files in it, except in folders whose names begin with a dot. Without any, `--check` and `--test` take the current folder.
- `.lua` files count as Lua 5.5, or as O++ with `--opp`.

:::note
These need a version newer than 0.8.
:::

## Find mistakes: `--check`

```sh
opp --check
```

```text
main.opp:5:22: warning: the module 'lib.nothing' is not found [no-module]
main.opp:11:1: warning: nothing sets the global 'prnt' (used 2 times) [unknown-global]
```

It never runs the program.

| Code | What it finds |
|---|---|
| `syntax` | an error: the file can't be compiled. Only the first one in each file |
| `unknown-global` | a global that nothing in the checked files sets, such as a misspelled name |
| `new-global` | a function that sets a global which nothing sets outside of functions. Often a `local` is missing |
| `unused-local` | a local variable that is never read. Parameters, loop variables and names that begin with `_` are fine |
| `no-module` | `require` with a constant name that isn't found |
| `module-cycle` | modules that need each other while they load |

Check all files of a program together, as it then knows the globals and modules of each. All but `syntax` are warnings: a program can get globals from a host that the checker doesn't know. Name those:

```lua
-- check: globals love, describe
count = 1 -- check: ignore new-global
```

`globals` is for the whole file, `ignore` for its own line.

| Option | What it does |
|---|---|
| `--json` | writes the results as JSON, for editors and other programs |
| `--strict` | warnings count as errors for the exit code |
| `--globals a,b` | globals that come from elsewhere |

The exit code is 0 without errors, 1 with errors, and 2 if a file can't be read or an option is wrong.

## Run tests: `--test`

It runs all files whose names end in `_test.opp` or `_test.lua`.

```lua
-- shapes_test.opp
local shapes = require("shapes")

test("area of a square", || -> do
  test.equal(shapes.area(2), 4)
end)

test("no size is an error", || -> do
  test.fails(|| -> shapes.area(), "size expected")
end)
```

| Function | What it does |
|---|---|
| `test(name, f)` | runs `f`. The test fails if that raises an error |
| `test.equal(got, want)` | an error if they differ. Tables are compared by what is in them |
| `test.fails(f, text)` | an error if `f()` raises none, or one without `text`. Returns the error |

Each file runs in a fresh state, so files can't disturb each other. `require` finds modules next to the test file. `os.exit` is an error.

| Option | What it does |
|---|---|
| `--only name` | runs only tests with exactly this name |
| `--time seconds` | the limit for each file, 60 if left out |
| `-m megabytes` | the memory limit for each file, 1,000 if left out |
| `--json` | writes the results as JSON. What the tests print goes to standard error |
| `-joff` | runs without the compiler |
| `-E` | ignores environment variables |

The exit code is 0 if all tests passed, 1 if one failed or there are none, and 2 if an option is wrong.

:::caution
Tests are ordinary programs and can do all that your user may. Only run tests that you trust.
:::

## Tidy the spacing: `--fmt`

```sh
opp --fmt main.opp lib
opp --fmt --check .    # only lists the files that it would change
```

Before:

```lua
if x==1 then
print( "a",x )
    end
```

After:

```lua
if x == 1 then
  print("a", x)
end
```

- It indents by two spaces and sets the spaces between words. There are no options for the style.
- It never breaks or joins lines, and never changes words. At most one empty line stays between two others.
- Before it writes a file, it compares all words with the ones before. Files with a syntax error stay as they are, and the exit code is 2.
- Lines between `-- fmt: off` and `-- fmt: on` stay as they are.
