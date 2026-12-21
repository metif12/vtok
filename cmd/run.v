module cmd

import cache
import config
import filter
import json2
import os
import runner
import stats
import time
import vtools

// RunOptions controls how one command run reports its result.
pub struct RunOptions {
pub mut:
	bypass bool
	json   bool
}

// RunOutcome is everything one run produced: the exit code, the byte counts,
// the filter label, the cache id and the text the agent would read.
pub struct RunOutcome {
pub:
	exit   int
	raw    int
	out    int
	saved  int
	filter string
	cache  string
	text   string
}

// needs_builtin reports whether argv's program is missing while a builtin
// with the same name exists. `resolves` is injected so the decision is
// testable without depending on PATH.
pub fn needs_builtin(exe string, name string, resolves fn (string) bool) bool {
	if resolves(exe) {
		return false
	}
	return name in vtools.tools()
}

// execute runs argv: through a builtin tool when the executable is missing,
// otherwise as a child process. The real executable always wins.
pub fn execute(argv []string) !runner.RunResult {
	if argv.len == 0 {
		return error('no command given')
	}
	name := filter.command_name(argv)
	if needs_builtin(argv[0], name, runner.resolvable) {
		if tool := vtools.find_tool(name) {
			r := tool(argv[1..])
			return runner.RunResult{
				output:    r.output
				exit_code: r.exit_code
			}
		}
	}
	return runner.run(argv)
}

// cache_hint adds the recall pointer when it still leaves the text smaller
// than the raw output, so the never-worse promise holds after the hint too.
fn cache_hint(text string, id string, raw_len int) string {
	if id == '' {
		return text
	}
	hint := '[vtok] full output cached: vtok recall ' + id
	sep := if text.ends_with('\n') { '' } else { '\n' }
	if text.len + sep.len + hint.len >= raw_len {
		return text
	}
	return text + sep + hint
}

// finish_outcome compresses raw unless bypass is set, caches the raw text,
// records the savings and returns what the agent would read. It prints
// nothing, so both the command wrapper and the forced builtin share it.
pub fn finish_outcome(argv []string, raw string, exit_code int, opts RunOptions) RunOutcome {
	cmd_text := argv.join(' ')
	cfg := config.load().normalized()
	mut text := raw
	mut label := 'passthrough'
	if !opts.bypass {
		c := filter.compress_exit(argv, raw, exit_code)
		text = c.text
		label = c.label
		if !c.applied && cfg.generic {
			generic := filter.compress_generic(raw, filter.command_text(argv))
			if generic.len < text.len {
				text = generic
				label = 'generic'
			}
		}
	}
	mut cache_id := ''
	if text != raw && raw != '' {
		cache_id = cache.store_with(raw, cmd_text, cfg.cache_entries, cfg.cache_bytes) or { '' }
		text = cache_hint(text, cache_id, raw.len)
	}
	stats.record(stats.Record{
		ts:     time.now().unix()
		cmd:    cmd_text
		filter: label
		raw:    raw.len
		out:    text.len
		exit:   exit_code
		cwd:    os.getwd()
	}) or { eprintln('vtok: stats not recorded: ${err.msg()}') }
	return RunOutcome{
		exit:   exit_code
		raw:    raw.len
		out:    text.len
		saved:  raw.len - text.len
		filter: label
		cache:  cache_id
		text:   text
	}
}

// run_outcome runs argv and finishes it. It prints nothing.
pub fn run_outcome(argv []string, opts RunOptions) !RunOutcome {
	if argv.len == 0 {
		return error('no command given')
	}
	res := execute(argv) or {
		return error("cannot run '${argv.join(' ')}': ${err.msg()}")
	}
	return finish_outcome(argv, res.output, res.exit_code, opts)
}

// run_command runs argv, compresses its output unless bypass is set, records
// the savings, prints the result and returns the command's exit code.
pub fn run_command(argv []string, bypass bool) !int {
	return run_command_with(argv, RunOptions{
		bypass: bypass
	})
}

// run_command_with is run_command with the JSON envelope option.
pub fn run_command_with(argv []string, opts RunOptions) !int {
	outcome := run_outcome(argv, opts) or {
		eprintln('vtok: ${err.msg()}')
		return 127
	}
	if opts.json {
		print(json2.encode(outcome, escape_unicode: true))
	} else {
		print(outcome.text)
	}
	return outcome.exit
}
