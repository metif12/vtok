module cmd

import filter
import runner
import stats
import time
import vtools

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

// run_command runs argv, compresses its output unless bypass is set, records
// the savings, prints the result and returns the command's exit code.
pub fn run_command(argv []string, bypass bool) !int {
	if argv.len == 0 {
		return error('no command given')
	}
	cmd_text := argv.join(' ')
	res := execute(argv) or {
		eprintln("vtok: cannot run '${cmd_text}': ${err.msg()}")
		return 127
	}
	mut text := res.output
	mut label := 'passthrough'
	if !bypass {
		c := filter.compress(argv, res.output)
		text = c.text
		label = c.label
	}
	print(text)
	stats.record(stats.Record{
		ts:     time.now().unix()
		cmd:    cmd_text
		filter: label
		raw:    res.output.len
		out:    text.len
		exit:   res.exit_code
	}) or { eprintln('vtok: stats not recorded: ${err.msg()}') }
	return res.exit_code
}
