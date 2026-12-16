module cmd

import filter
import runner
import stats
import time

// run_command runs argv, compresses its output unless bypass is set, records
// the savings, prints the result and returns the command's exit code.
pub fn run_command(argv []string, bypass bool) !int {
	if argv.len == 0 {
		return error('no command given')
	}
	cmd_text := argv.join(' ')
	res := runner.run(argv) or {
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
