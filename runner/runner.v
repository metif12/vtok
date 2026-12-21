module runner

import os

// Bounds for child output kept in memory: the head and the tail, with a
// marker for whatever the middle dropped. A runaway command cannot exhaust
// memory, and the end of the output, where errors usually are, survives.
const runner_max_head = 8 * 1024 * 1024
const runner_max_tail = 4 * 1024 * 1024

// RunResult is the merged output of a finished command and its exit code.
pub struct RunResult {
pub:
	output    string
	exit_code int
}

// Capture keeps a bounded head and tail of a stream of lines.
pub struct Capture {
pub mut:
	max_head   int
	max_tail   int
	head       []string
	tail       []string
	head_bytes int
	tail_bytes int
	total      int
}

// new_capture makes a Capture with the given byte budgets.
pub fn new_capture(max_head int, max_tail int) Capture {
	return Capture{
		max_head: max_head
		max_tail: max_tail
	}
}

// add appends one line, moving it to the bounded tail once the head is full.
pub fn (mut c Capture) add(line string) {
	c.total++
	size := line.len + 1
	if c.head_bytes + size <= c.max_head || c.head.len == 0 {
		c.head << line
		c.head_bytes += size
		return
	}
	c.tail << line
	c.tail_bytes += size
	if c.tail_bytes > c.max_tail && c.tail.len > 1 {
		// Drop half at once: one big shift instead of one per line.
		keep := c.tail.len / 2
		c.tail = c.tail[keep..].clone()
		c.tail_bytes = 0
		for kept in c.tail {
			c.tail_bytes += kept.len + 1
		}
	}
}

// text renders the captured lines, with a marker when the middle was dropped.
pub fn (c Capture) text() string {
	if c.total == c.head.len + c.tail.len {
		mut all := c.head.clone()
		all << c.tail
		return all.join('\n')
	}
	mut out := c.head.clone()
	hidden := c.total - c.head.len - c.tail.len
	noun := if hidden == 1 { 'line' } else { 'lines' }
	out << '... [${hidden} ${noun} dropped by vtok: output exceeded the capture limit]'
	out << c.tail
	return out.join('\n')
}

// resolvable reports whether exe can be started: a path that exists, or a
// bare name found on PATH.
pub fn resolvable(exe string) bool {
	if exe == '' {
		return false
	}
	if exe.contains('/') || exe.contains('\\') {
		return os.exists(exe)
	}
	return os.exists_in_system_path(exe)
}

// run executes argv literally, without a shell, and returns its merged
// stdout+stderr output with LF line endings and the command's exit code.
// It fails only when the command cannot be started at all.
pub fn run(argv []string) !RunResult {
	if argv.len == 0 {
		return error('no command given')
	}
	mut c := os.start_new_command_args(argv)!
	mut capture := new_capture(runner_max_head, runner_max_tail)
	for {
		line := c.read_line()
		capture.add(line.trim_right('\r'))
		if c.eof {
			break
		}
	}
	mut output := capture.text()
	c.close() or { output += '\n[vtok] could not wait for the command: ${err.msg()}' }
	return RunResult{
		output:    output
		exit_code: c.exit_code
	}
}
