module cmd

import cache
import os

// Caps for the plain-text read window.
const read_head = 120
const read_tail = 20

// ReadOutcome is one file read rendered, ready to print or to serve over MCP.
pub struct ReadOutcome {
pub:
	code  int
	text  string
	error bool
}

// read_cmd prints a file, compacted by default: V files keep their
// declarations and lose function bodies, other text keeps a head and tail.
pub fn read_cmd(args []string) !int {
	outcome := read_render(args)
	if outcome.error {
		eprintln(outcome.text.trim_right('\n'))
	} else {
		print(outcome.text)
	}
	return outcome.code
}

// read_render resolves args against the filesystem without printing.
pub fn read_render(args []string) ReadOutcome {
	mut path := ''
	mut full := false
	mut range := LineRange{}
	mut has_range := false
	mut i := 0
	for i < args.len {
		arg := args[i]
		match arg {
			'--full' {
				full = true
			}
			'--lines' {
				if i + 1 >= args.len {
					return read_error('vtok read: --lines needs a range like 10:20', 2)
				}
				i++
				range = recall_parse_range(args[i]) or {
					return read_error("vtok read: invalid line range '${args[i]}' (want FROM:TO)", 2)
				}
				has_range = true
			}
			'-h', '--help' {
				return ReadOutcome{
					code: 0
					text: read_help()
				}
			}
			else {
				if arg.starts_with('-') {
					return read_error("vtok read: unknown option '${arg}'", 2)
				}
				path = arg
			}
		}
		i++
	}
	if path == '' {
		return read_error('vtok read: no file given', 2)
	}
	content := os.read_file(path) or { return read_error('vtok read: ${path}: ${err.msg()}', 1) }
	if read_is_binary(content) {
		return read_error('vtok read: ${path}: binary file, refusing to print it', 1)
	}
	if has_range {
		return ReadOutcome{
			code: 0
			text: cache.slice_lines(content, range.from, range.to)
		}
	}
	if full {
		return ReadOutcome{
			code: 0
			text: content
		}
	}
	text := if path.ends_with('.v') {
		read_summarize_v(content)
	} else {
		read_window(content, path)
	}
	return ReadOutcome{
		code: 0
		text: text
	}
}

fn read_error(message string, code int) ReadOutcome {
	return ReadOutcome{
		code:  code
		text:  message + '\n'
		error: true
	}
}

// read_is_binary reports whether the first block of content has a NUL byte.
fn read_is_binary(content string) bool {
	limit := if content.len > 8000 { 8000 } else { content.len }
	for i in 0 .. limit {
		if content[i] == 0 {
			return true
		}
	}
	return false
}

// read_is_fn_start reports whether a trimmed line opens a function.
fn read_is_fn_start(line string) bool {
	return line.starts_with('fn ') || line.starts_with('pub fn ')
}

// read_summarize_v keeps a V file's declarations and drops function bodies,
// noting how many lines each body hid. Unparseable structure is never a
// reason to lose text silently: the note names --full.
fn read_summarize_v(content string) string {
	lines := content.split_into_lines()
	mut out := []string{}
	mut in_fn := false
	mut fn_depth := 0
	mut pending_sig := false
	mut omitted := 0
	mut total_omitted := 0
	for line in lines {
		if in_fn {
			fn_depth += line.count('{') - line.count('}')
			omitted++
			if fn_depth <= 0 {
				in_fn = false
				body := omitted - 1
				if body > 0 {
					out << '// ... ${body} body lines omitted'
					total_omitted += body
				}
				omitted = 0
			}
			continue
		}
		if pending_sig {
			out << line
			opens := line.count('{') - line.count('}')
			if opens > 0 {
				in_fn = true
				fn_depth = opens
				pending_sig = false
			} else if line.count(')') >= line.count('(') && !line.trim_space().ends_with(',') {
				pending_sig = false
			}
			continue
		}
		out << line
		trimmed := line.trim_space()
		if read_is_fn_start(trimmed) {
			opens := line.count('{') - line.count('}')
			if opens > 0 {
				in_fn = true
				fn_depth = opens
			} else if line.count('(') > line.count(')') {
				pending_sig = true
			}
		}
	}
	if in_fn {
		body := omitted - 1
		if body > 0 {
			out << '// ... ${body} body lines omitted (unclosed function)'
			total_omitted += body
		}
	}
	mut text := out.join('\n')
	if content.ends_with('\n') {
		text += '\n'
	}
	if total_omitted > 0 {
		text += '// [vtok] ${total_omitted} body lines omitted in total; re-run with --full for everything\n'
	}
	if text.len >= content.len {
		return content
	}
	return text
}

// read_window keeps the head and tail of a long text file.
fn read_window(content string, path string) string {
	lines := content.split_into_lines()
	if lines.len <= read_head + read_tail {
		return content
	}
	hidden := lines.len - read_head - read_tail
	mut out := []string{}
	for i in 0 .. read_head {
		out << lines[i]
	}
	out << '... [${hidden} lines hidden, vtok read ${path} --full for everything]'
	for i in lines.len - read_tail .. lines.len {
		out << lines[i]
	}
	mut text := out.join('\n')
	if content.ends_with('\n') {
		text += '\n'
	}
	return text
}

fn read_help() string {
	return 'usage: vtok read <file> [--full] [--lines FROM:TO]\n' +
		'\n' +
		'Prints a file compactly: V files keep declarations and lose function\n' +
		'bodies, other text keeps its head and tail. --full prints every byte.\n'
}
