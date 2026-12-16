# vtok

V Token Killer: a command runner that compresses terminal output for AI
agents and records how much it saved.

vtok sits between an agent and the commands it runs: it executes the command,
filters the output down to what matters, prints the result, and appends a
local record of the bytes saved.

## The problem

Agents read terminal output as tokens. One `v test` run, `git diff`, or
`ls -R` can produce thousands of lines, most of it noise: passing tests,
unchanged context, repeated headers. That output costs context, and the line
that matters is buried in the middle of it.

vtok keeps the signal, drops the noise, and never leaves the agent guessing:
cut output says so, and says how to get the full text.

## Before and after

Real output from a 2-file project with one failing test (paths shortened to
`[project]/`, timings vary per run).

Before, plain `v test`:

```
---- Testing... ----------------------------------------------------------------
FAIL  [1/2] C: 1195.868 ms, R:    85.209 ms [project]/math_test.v
[project]/math_test.v:2: fn test_wrong_expectation
   > assert 1 + 1 == 3
     Left value (len: 1): `2`
    Right value (len: 1): `3`
OK    [2/2] C: 839.043 ms, R:    97.441 ms [project]/pass_test.v
--------------------------------------------------------------------------------
To reproduce just failure 1 run:    v [project]/math_test.v
Summary for all V _test.v files: 1 failed, 1 passed, 2 total. Elapsed time: 2298 ms, on 1 job. Comptime: 2073 ms. Runtime: 182 ms.
```

After, `vtok v test .` (805 bytes in, 601 bytes out):

```
FAIL  [1/2] C: 552.162 ms, R:    94.353 ms [project]/math_test.v
[project]/math_test.v:2: fn test_wrong_expectation
   > assert 1 + 1 == 3
     Left value (len: 1): `2`
    Right value (len: 1): `3`
To reproduce just failure 1 run:    v [project]/math_test.v
Summary for all V _test.v files: 1 failed, 1 passed, 2 total. Elapsed time: 2232 ms, on 1 job. Comptime: 1919 ms. Runtime: 270 ms.
... [3 lines hidden, run vtok bypass v test for the full output]
```

Failures stay; the passing file and progress noise collapse.

## Install from source

Requires a recent V compiler (the project is developed against V 0.5.2).

Windows, with the compiler at `D:\MyProjects\v\v.exe` (adjust to yours):

```powershell
D:\MyProjects\v\v.exe -o vtok.exe .
```

Linux and macOS:

```sh
v -o vtok .
```

Then put the binary on your `PATH`.

## Quick start

```sh
vtok v test .
vtok git status
vtok ls
vtok gain
vtok version
```

`vtok bypass <command>` runs a command unfiltered; the run is still counted.

## Agent hook

`vtok init` installs the OpenCode plugin at
`~/.config/opencode/plugins/vtok.ts` (`OPENCODE_CONFIG_DIR` overrides the
base). The plugin rewrites shell commands to go through vtok when vtok has a
filter for them; everything else runs as typed. The plugin never blocks: if
vtok is missing, times out or answers badly, the command runs as typed.

```sh
vtok init                # install the OpenCode plugin
vtok init --rules        # print a rules snippet for AGENTS.md / CLAUDE.md
vtok init --dry-run      # show what would be written
vtok init --force        # overwrite a differing plugin
```

The plugin rewrites only command families vtok has a filter for, and leaves
everything else as typed. It does not inspect OpenCode's permission rules: a
rewrite changes the command string those rules match against. If you rely on
rules that target these commands, add matching rules for the `vtok` form, or
set `VTOK_DISABLED=1` to switch rewriting off.

## Filters

| Family | Commands |
| --- | --- |
| V toolchain | `v test`, `v build`, `v -check`, `v vet`, `v fmt -verify` |
| git | `status`, `diff`, `log` |
| filesystem / search | `ls`, `grep` / `rg`, `cat` / `head` / `tail` |

Everything else passes through unchanged.

## vtok gain

The savings dashboard, read from the local records:

```sh
vtok gain             # summary
vtok gain --graph     # saved bytes per day, bar chart
vtok gain --daily     # day-by-day table
vtok gain --json      # machine readable
vtok gain --history   # recent runs (--history N, newest first)
```

## Safety promises

- **Never blocks.** A filter that fails falls back to raw output.
- **Never worse.** If compressed output is not smaller, raw output wins.
- **Nothing hidden.** Cut output carries a marker and how to get the full text.

## How savings are counted

- Tokens are estimated as `bytes / 4`: a rough estimate, not a tokenizer.
- Only command output is counted: what the filter removed from stdout and
  stderr. The whole bill (system prompt, conversation history, tool overhead)
  is not measured, so savings are not the same as a smaller bill.
- Each run records raw bytes, compressed bytes, filter label, exit code and
  timestamp.

## Privacy

Stats are local only: a JSONL file at `~/.vtok/stats.jsonl`, or
`%LOCALAPPDATA%\vtok\stats.jsonl` on Windows. `VTOK_DATA_DIR` overrides the
directory. vtok has no telemetry and sends nothing anywhere.

## License

MIT. See [LICENSE](LICENSE).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
