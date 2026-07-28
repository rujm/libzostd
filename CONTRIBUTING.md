# Contributing to libzostd

Thank you for your interest in contributing to libzostd. This library exists to simplify REXX development on z/OS by providing a shared, well-tested foundation of common utility functions. Contributions that expand that foundation, such as new wrappers, new utility functions, corrections, and documentation improvements, are all welcome.

---

## Table of Contents

- [Ways to Contribute](#ways-to-contribute)
- [Suggesting a New Function or Wrapper](#suggesting-a-new-function-or-wrapper)
- [Submitting Code](#submitting-code)
- [Code Style and Requirements](#code-style-and-requirements)
- [Where a New Function Belongs](#where-a-new-function-belongs)
- [Testing Expectations](#testing-expectations)
- [Commit Messages](#commit-messages)

---

## Ways to Contribute

- **Suggest a new function or wrapper** — open a GitHub Issue describing what the function would do, what z/OS environment(s) it applies to, and why it belongs in a shared library rather than in a calling program.
- **Submit a new function or wrapper via pull request** — fork the repository, add the function to the appropriate library file, follow the code style requirements below, and open a pull request.
- **Fix a bug** — open an Issue first if the fix is non-trivial, so the change can be discussed before work begins.
- **Improve documentation** — corrections, clarifications, and additional examples in the README or inline code comments are welcome without an Issue first.
- **Report a z/OS compatibility issue** — if a function behaves differently than documented in a specific environment (TSO, ISPF, MVS, USS), open an Issue with as much environment detail as possible (OS/390 release, z/OS version, environment type).

---

## Suggesting a New Function or Wrapper

Open a GitHub Issue using the title format:

```
[function suggestion] <proposed_function_name> — <one-line description>
```

Include the following in the issue body:

- **What it does** — describe the operation in plain terms
- **Which z/OS environment(s)** — TSO, ISPF, MVS, USS/OMVS, or multiple
- **Why it belongs in a shared library** — explain why the function is broadly reusable across REXX programs rather than specific to one program's logic
- **Which existing library file it would go in** — `zoscore.rexx`, `zosargp.rexx`, or `global_vars.rexx` (see [Where a New Function Belongs](#where-a-new-function-belongs))
- **Any known API risks or caveats** — RACF-protected commands, output format differences between environments, non-obvious error conditions

You do not need to provide working code to open a suggestion issue.

---

## Submitting Code

1. Fork the repository and create a branch: `git checkout -b feat/my-new-function`
2. Add your function to the appropriate file in `lib/` (see below)
3. Add the same function to the corresponding section in `libzostd.rexx` (the combined static library artifact — both files must stay in sync)
4. Update the function reference section of `README.md` with a description and example
5. If applicable, add a usage example to `samples/template.rexx`
6. Commit and open a pull request against `main` with a description of what was added and why

Pull requests that touch `lib/<file>.rexx` but do not also update `libzostd.rexx` and `README.md` will not be merged until those are synchronized.

---

## Code Style and Requirements

All contributed functions must follow the conventions already established in the library. Read through `lib/zoscore.rexx` before writing a new function — the patterns below are all demonstrated there.

### Function signature and scope

Every function must be declared with `procedure expose GLOBAL.` to enforce variable scope isolation. Do not expose any other variable stems; if a function needs caller state it should receive it as a parameter.

```rexx
my_function: procedure expose GLOBAL.
  parse arg my_arg, debug_flag
  ...
  return GLOBAL.RC_SUCCESS
```

### Return codes

All functions must return a value from the `GLOBAL.RC_*` set defined in `global_vars.rexx` (`RC_SUCCESS`, `RC_ERROR`, `RC_NOTFOUND`, `RC_INVALIDINPUT`, `RC_TIMEOUT`). Do not return arbitrary integer literals — use the named constants.

### Debug output

Functions that perform non-trivial work should accept an optional `debug_flag` parameter (last argument, default `''`). When enabled, emit trace output through `log_debug`. Follow the existing pattern:

```rexx
if debug_flag = 'DEBUG' | debug_flag = '1' | debug_flag = 1 then
  call log_debug 'my_function: entering with arg=' my_arg
```

### Input validation

Validate parameters before use. For dataset names, route through `dataset_validateinput`. For user IDs, route through `validate_userid`. For flag/boolean parameters, route through `validate_flag`. Do not perform raw string operations on unvalidated input that will be passed to `ADDRESS` or `bpxwunix()`.

### File header

New standalone library files (if a contribution is large enough to warrant its own file in `lib/`) must include the same license and disclaimer header used in every existing library file. Copy the header from `lib/zoscore.rexx` and update the `Program:`, `Version:`, `File:`, `Author:`, and `Purpose:` fields.

### Character encoding

All source files must be ASCII-safe. Do not use EBCDIC-only characters in source text. Comments must be plain ASCII — no curly quotes, en-dashes, or characters from EBCDIC codepage 1047 that do not have a direct ASCII equivalent.

---

## Where a New Function Belongs

| Library | Contains |
|---------|----------|
| `lib/global_vars.rexx` | Shared constants (`GLOBAL.RC_*`, `GLOBAL.LIMITS_*`, `GLOBAL.CHARS_*`). No executable logic — only variable assignments. |
| `lib/zoscore.rexx` | Foundation utilities: environment detection, dataset operations, job management, general utilities, logging. Functions here have no dependencies other than `global_vars.rexx`. |
| `lib/zosargp.rexx` | Argument parsing only. Functions here may call `zoscore.rexx` functions but nothing else. |

If a new function requires dependencies outside these three files, it belongs in a calling program, not in this library.

---

## Testing Expectations

libzostd functions are designed to run on z/OS. Pull requests for new or modified functions should note which environment(s) were tested:

- **TSO interactive** (`ADDRESS TSO`)
- **ISPF dialog** (`ADDRESS ISPEXEC`)
- **MVS batch** (`ADDRESS MVS`)
- **USS / OMVS** (`ADDRESS SYSTEM` / `bpxwunix()`)

If you do not have access to a live z/OS system, note this in your pull request. Contributions that are well-reasoned and clearly follow the established patterns will be considered even without live-system validation — those functions will be tagged as `needs-live-test` until a maintainer or contributor can verify them on-system.

---

## Commit Messages

Please try to use the imperative present tense and keep the subject line under 72 characters:

```
add dataset_copysequential() to zoscore for USS-to-PDS copy
fix validate_flag() false negative on lowercase 'debug' input
docs: document bpxwunix() return code behavior in USS environment
```

Prefix documentation-only changes with `docs:`. Prefix bug fixes with `fix:`. New functions need no prefix.

---

Questions or discussion that don't fit a bug report or function suggestion? Open a GitHub Discussion or reach out via the contact on the repository profile.
