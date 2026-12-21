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
`[project]/`, timings and byte counts vary per run).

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

After, `vtok v test .`:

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

## Install a release

Linux and macOS:

```sh
curl -fsSL https://raw.githubusercontent.com/metif12/vtok/main/install.sh | sh
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/metif12/vtok/main/install.ps1 | iex
```

Both scripts download the latest release into `~/.local/bin`
(`VTOK_INSTALL_DIR` overrides it) and print the installed version. The macOS
release is built on Apple silicon.

## Install from source

Requires V 0.5.2 or newer (developed on 0.5.2; CI runs the latest V
release).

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
`vtok recall` prints the raw output cached from the last compressed run.

## Commands

| Command | What it does |
| --- | --- |
| `vtok <command> [args...]` | Run and compress |
| `vtok bypass <command>` | Run unfiltered, still counted |
| `vtok --json <command>` | Run and print a JSON envelope |
| `vtok recall [ID]` | Print cached raw output (`--lines FROM:TO`, `--list`, `--json`) |
| `vtok read <file>` | Print a file compactly (`--full`, `--lines FROM:TO`) |
| `vtok mcp` | Serve MCP tools over stdin/stdout |
| `vtok gain [options]` | Savings dashboard |
| `vtok session [--json]` | How often each filter applied |
| `vtok discover` | Compressible commands in shell history |
| `vtok config [--json]` | Show settings (`--init` writes defaults) |
| `vtok completion <shell>` | Print bash, zsh, fish or PowerShell completion |
| `vtok benchmark [--json]` | Compression ratios of the golden corpus |
| `vtok proxy --upstream URL` | Forward API traffic, optional history compression |
| `vtok init [options]` | Install an agent hook or print a rules snippet |
| `vtok tools` | List the builtin tools |
| `vtok --builtin <tool>` | Force a builtin instead of the real executable |
| `vtok version` | Print the version |

## Agent hook

`vtok init` installs the OpenCode plugin at
`~/.config/opencode/plugins/vtok.ts` (`OPENCODE_CONFIG_DIR` overrides the
base). The plugin rewrites shell commands to go through vtok when vtok has a
filter for them; everything else runs as typed. The plugin never blocks: if
vtok is missing, times out or answers badly, the command runs as typed.

```sh
vtok init                # install the OpenCode plugin
vtok init --claude       # merge a PreToolUse hook into ~/.claude/settings.json
vtok init --rules        # print a rules snippet for AGENTS.md / CLAUDE.md
vtok init --dry-run      # show what would be written
vtok init --force        # overwrite a differing plugin
```

For Claude Code the hook runs `vtok hook claude`, which reads the event JSON
from stdin and returns an `updatedInput` that rewrites the shell command. The
merge is idempotent and leaves other settings and hooks untouched.

The plugin rewrites only command families vtok has a filter for, and leaves
everything else as typed. Compound lines are rewritten one safe segment at a
time: `cd src && v test` becomes `cd src && vtok v test`, while subshells and
command substitutions are left alone. It does not inspect OpenCode's permission rules: a
rewrite changes the command string those rules match against. If you rely on
rules that target these commands, add matching rules for the `vtok` form, or
set `VTOK_DISABLED=1` to switch rewriting off.

For agents without a hook, `vtok mcp` is the portable integration: any MCP
client can launch it over stdio and use the tools below. `vtok hook generic
<command>` is the agent-agnostic hook contract: it prints
`{"command":"vtok ..."}` when vtok would rewrite the command and `{}` when it
would not, so one shell hook works for any agent.

## Filters

| Family | Commands |
| --- | --- |
| V toolchain | `v test`, `v build`, `v -check`, `v vet`, `v fmt -verify` |
| git | `status`, `diff`, `log`, `show`, `branch` |
| tests / builds / lints | `cargo test`, `go test`, `pytest`, `jest`, `vitest`, `npm test`, `dotnet test`, `cargo build`, `tsc`, `cmake --build`, `eslint`, `ruff`, `cargo clippy`, `mypy`, `golangci-lint` |
| tables | `docker ps` / `images`, `kubectl get` / `top`, `gh pr` / `issue` / `run list`, `ps` |
| package managers | `npm` / `yarn` / `pnpm install`, `pip install`, `cargo install`, `dotnet restore`, `apt` / `brew install` |
| structured output | `jq` (valid JSON is minified, losslessly) |
| logs | `journalctl`, `dmesg`, `docker logs`, `kubectl logs` (duplicates collapse, debug chatter drops, errors stay) |
| filesystem / search | `ls` / `dir`, `grep` / `rg`, `cat` / `head` / `tail` |

Everything else passes through, then the generic fallback compresses long
output: it strips ANSI codes and progress rewrites, collapses repeated lines
and keeps a head, a tail and every failure-looking line. It never prints more
than the command did.

## Builtin tools

Some commands do not exist as executables on every platform (Windows has no
`cat`, `head`, `tail`, `ls`, `grep` or `wc`). When the executable is missing,
vtok runs its own V implementation of the command in-process instead:

`cat dir find grep head ls sort tail tree wc`

- The real executable always wins when it exists: `vtok ls` runs GNU `ls` on
  Linux. `vtok --builtin <tool> ...` forces vtok's implementation.
- On Windows, `find` and `sort` resolve to the system's non-GNU tools, so use
  `vtok --builtin find ...` / `vtok --builtin sort ...` for Unix behavior.
- `vtok tools` lists them.
- `tree` supports `[-a] [-L depth] [path]`: sorted per directory, box
  connectors, directories and files counted, and a cap on huge listings.
- The flag set is deliberately small: unsupported flags are reported instead
  of guessed, and the real tool is the answer when you need full support.

## Recovery: recall and read

Compressed runs keep their raw output, so nothing is hidden for good:

- `vtok recall` prints the newest cached output; `vtok recall 12` a specific
  entry; `--lines 10:20` a range; `--list` shows the entries; `--json` wraps
  the answer.
- When the recall hint still leaves the output smaller than the raw text,
  vtok appends `[vtok] full output cached: vtok recall N`.
- `vtok read file.v` keeps declarations and drops function bodies. Python
  (by indentation), Go, Rust, JavaScript, TypeScript, Java, C# and Kotlin (by
  recognized function keywords) get the same treatment; JSON is minified;
  other text keeps a head and tail window. `--full` prints every byte,
  `--lines` a range. Binary files are refused.

The cache is bounded (100 entries and 64 MB by default) and pruned oldest
first. `stats.jsonl` rotates to `stats.jsonl.1` at 10 MB.

## MCP

`vtok mcp` speaks newline-delimited JSON-RPC on stdin/stdout.
`vtok mcp --http [ADDR]` serves the same protocol over Streamable HTTP
instead: POST `/mcp` with JSON responses (no SSE stream, no sessions), bound
to `127.0.0.1:8080` by default, with localhost-only `Origin` validation.
`--token TOKEN` (or `VTOK_MCP_TOKEN`) additionally requires
`Authorization: Bearer TOKEN`, which matters before binding a non-loopback
address.
Tools:

| Tool | Arguments |
| --- | --- |
| `run_command` | `command` (array or simple string), `bypass`, `json` |
| `recall` | `id`, `lines`, `list` |
| `read` | `path`, `full`, `lines` |
| `stats` | `mode` (summary, json, daily, graph, history), `limit` |

A run_command result carries the compressed text and its exit code in
`isError`; a failed tool call still answers, so the client is never blocked.
Cached outputs are also exposed as resources (`vtok://recall/<id>`) through
`resources/list` and `resources/read`, and a `compress-command` prompt is
available through `prompts/list` and `prompts/get`.

## Configuration

`config.json` in the vtok data directory (see Privacy) is optional; missing
or invalid fields fall back to the defaults:

```json
{
  "disabled_filters": ["ls"],
  "custom_filters": [
    {
      "name": "my-tool",
      "commands": ["mytool"],
      "keep": ["error", "failed"],
      "drop": ["progress", "downloading"],
      "max_lines": 40,
      "strip_ansi": true,
      "dedupe": true,
      "max_line": 200,
      "head": 0,
      "tail": 0
    }
  ],
  "generic": true,
  "cache_entries": 100,
  "cache_bytes": 67108864,
  "max_ls_names": 10,
  "token_estimator": "bytes/4"
}
```

A custom filter matches by command name, drops lines containing any `drop`
string, always keeps lines containing a `keep` string, and caps the remaining
lines at `max_lines`. Matching is literal and case-insensitive: there is no
expression language.

Optional stages run in this order: `strip_ansi` removes terminal control
codes, `dedupe` collapses consecutive identical lines into `line (xN)`, then
`head`/`tail` keep that many lines of the result and `max_line` cuts each one
to that many bytes. Custom filters run before the builtin ones and can be
switched off by name through `disabled_filters`.

`vtok config` prints the effective settings and the path; `vtok config --init`
writes the defaults.

## vtok gain

The savings dashboard, read from the local records:

```sh
vtok gain             # summary
vtok gain --graph     # saved bytes per day, bar chart
vtok gain --daily     # day-by-day table
vtok gain --json      # machine readable
vtok gain --history   # recent runs (--history N, newest first)
```

`vtok session` adds adoption: how many runs applied a filter, per filter
(`--projects` groups the same records by working directory), and `vtok
discover` scans shell history for commands vtok could have compressed.

The token column is an estimate from a byte ratio. The default is `bytes/4`;
set `VTOK_TOKEN_ESTIMATOR=bytes/3` (code, CJK-heavy text) or `bytes/2`
(pessimistic) to change it. No setting turns the estimate into a tokenizer.

## Safety promises

- **Never blocks.** A filter that fails falls back to raw output.
- **Never worse.** If compressed output is not smaller, raw output wins; the
  same check runs again after a recall hint is added.
- **Nothing hidden.** Cut output carries a marker and how to get the full
  text, and the raw text is cached for `vtok recall`.
- **Bounded memory.** Child output is captured as an 8 MiB head and a 4 MiB
  tail; the middle is dropped with a marker instead of exhausting memory.
- **Local only.** No telemetry, no network calls.

## Proxy

`vtok proxy --upstream URL [--port PORT] [--compress-history N]` forwards
API requests to the upstream unchanged and records what went through. With
`--compress-history N`, the tool results older than the last N messages of a
conversation are cached and replaced by a `vtok recall` pointer, for both
OpenAI-style (`tool` messages) and Anthropic-style (`tool_result` blocks)
bodies.

It is off by default and opt-in on purpose: the rewritten request is
re-encoded, which can cost the upstream's prompt cache for that request, so
turn it on deliberately and measure with `vtok gain`/`vtok session`.

## Limits

Known limits, stated rather than hidden:

- **No command timeout.** A child that never exits keeps vtok waiting; the
  agent hook that launches vtok has its own timeout. The V stdlib command
  API used here cannot kill a child from a watchdog without racing.
- **One unbounded line.** Output is captured as an 8 MiB head and 4 MiB tail,
  but a single line with no newline is buffered in full by the stdlib reader
  before vtok can bound it.
- **Whole-file inputs remain in `cat` and `sort`** (their output is the whole
  input, or a reordering of it). `head`, `tail`, `grep` and `wc` stream.
- **The proxy does not stream.** A streamed (SSE) upstream answer is returned
  whole once the upstream finishes.
- **Token counts are estimates** from a byte ratio, not a tokenizer.
- **`vtok mcp --http` is a local service.** It binds loopback by default,
  rejects non-localhost browser origins, and optionally requires a bearer
  token; it is not meant to be exposed to a network as is.

## How savings are counted

- Tokens are estimated as `bytes / 4`: a rough estimate, not a tokenizer.
- Only command output is counted: what the filter removed from stdout and
  stderr. The whole bill (system prompt, conversation history, tool overhead)
  is not measured, so savings are not the same as a smaller bill.
- Each run records raw bytes, compressed bytes, filter label, exit code,
  timestamp and working directory (the last one powers `session --projects`).

## Privacy

Stats and cached outputs are local only: a JSONL file at
`~/.vtok/stats.jsonl` and raw outputs under `~/.vtok/outputs`, or
`%LOCALAPPDATA%\vtok` on Windows. `VTOK_DATA_DIR` overrides the directory.
vtok has no telemetry and sends nothing anywhere.

## License

MIT. See [LICENSE](LICENSE).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
