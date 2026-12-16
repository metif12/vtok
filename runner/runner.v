module runner

import os

// RunResult is the merged output of a finished command and its exit code.
pub struct RunResult {
pub:
	output    string
	exit_code int
}

// run executes argv literally, without a shell, and returns its merged
// stdout+stderr output with LF line endings and the command's exit code.
// It fails only when the command cannot be started at all.
pub fn run(argv []string) !RunResult {
	if argv.len == 0 {
		return error('no command given')
	}
	mut c := os.start_new_command_args(argv)!
	mut lines := []string{}
	for {
		line := c.read_line()
		lines << line.trim_right('\r')
		if c.eof {
			break
		}
	}
	mut output := lines.join('\n')
	c.close() or { output += '\n[vtok] could not wait for the command: ${err.msg()}' }
	return RunResult{
		output:    output
		exit_code: c.exit_code
	}
}
