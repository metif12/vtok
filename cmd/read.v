module cmd

import cache
import filter
import json2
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
	return ReadOutcome{
		code: 0
		text: read_text(path, content)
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
	for i in 0 .. content.len {
		if content[i] == 0 {
			return true
		}
	}
	return false
}

// line_brace_delta returns the net brace change of one line, ignoring braces
// inside string literals and line comments: `println('{')` must not open a
// block that never closes.
fn line_brace_delta(line string) int {
	mut delta := 0
	mut quote := u8(0)
	mut escaped := false
	mut i := 0
	for i < line.len {
		ch := line[i]
		if escaped {
			escaped = false
			i++
			continue
		}
		if quote != 0 {
			if ch == `\\` {
				escaped = true
			} else if ch == quote {
				quote = 0
			}
			i++
			continue
		}
		if ch == `'` || ch == `"` || ch == 96 {
			quote = ch
			i++
			continue
		}
		if ch == `/` && i + 1 < line.len && line[i + 1] == `/` {
			break
		}
		if ch == `{` {
			delta++
		} else if ch == `}` {
			delta--
		}
		i++
	}
	return delta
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
			fn_depth += line_brace_delta(line)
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
			opens := line_brace_delta(line)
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
			opens := line_brace_delta(line)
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

// read_text picks the compaction for a file: V, Python, a brace language,
// JSON, or a plain head/tail window.
fn read_text(path string, content string) string {
	if path.ends_with('.v') {
		return read_summarize_v(content)
	}
	if path.ends_with('.py') {
		return read_summarize_py(content)
	}
	if read_is_brace_lang(path) {
		return read_summarize_braces(content)
	}
	if path.ends_with('.json') {
		if compact := read_compact_json(content) {
			return compact
		}
	}
	return read_window(content, path)
}

// read_summarize_py keeps imports, classes and function signatures and drops
// function bodies by indentation.
fn read_summarize_py(content string) string {
	lines := content.split_into_lines()
	mut out := []string{}
	mut skip_indent := -1
	mut omitted := 0
	mut total := 0
	for line in lines {
		trimmed := line.trim_space()
		indent := line.len - line.trim_left(' \t').len
		if skip_indent >= 0 {
			if trimmed == '' || indent > skip_indent {
				omitted++
				continue
			}
			out << '${' '.repeat(skip_indent + 4)}# ... ${omitted} body lines omitted'
			total += omitted
			omitted = 0
			skip_indent = -1
		}
		out << line
		if (trimmed.starts_with('def ') || trimmed.starts_with('async def '))
			&& trimmed.ends_with(':') {
			skip_indent = indent
		}
	}
	if skip_indent >= 0 {
		out << '${' '.repeat(skip_indent + 4)}# ... ${omitted} body lines omitted'
		total += omitted
	}
	mut text := out.join('\n')
	if content.ends_with('\n') {
		text += '\n'
	}
	if total > 0 {
		text += '# [vtok] ${total} body lines omitted in total; re-run with --full for everything\n'
	}
	if text.len >= content.len {
		return content
	}
	return text
}

// read_is_brace_lang reports whether path is a language whose blocks use
// braces and whose functions start with a recognizable keyword.
fn read_is_brace_lang(path string) bool {
	return path.ends_with('.go') || path.ends_with('.rs') || path.ends_with('.js')
		|| path.ends_with('.ts') || path.ends_with('.jsx') || path.ends_with('.tsx')
		|| path.ends_with('.java') || path.ends_with('.cs') || path.ends_with('.kt')
}

// read_is_brace_fn reports whether a trimmed line opens a function.
fn read_is_brace_fn(line string) bool {
	if line.starts_with('func ') || line.starts_with('fn ')
		|| line.starts_with('pub fn ') || line.starts_with('async fn ')
		|| line.starts_with('pub async fn ') || line.starts_with('function ')
		|| line.starts_with('export function ') || line.starts_with('async function ')
		|| line.starts_with('export async function ') || line.contains(' => {')
		|| line.starts_with('fun ') {
		return true
	}
	// Java, C# and Kotlin methods: a visibility or modifier keyword, a
	// parameter list and an opening brace. Control flow is excluded by name.
	if !line.ends_with('{') || !line.contains('(') {
		return false
	}
	for prefix in ['if ', 'for ', 'while ', 'switch ', 'catch ', 'else '] {
		if line.starts_with(prefix) {
			return false
		}
	}
	return line.starts_with('public ') || line.starts_with('private ')
		|| line.starts_with('protected ') || line.starts_with('internal ')
		|| line.starts_with('static ') || line.starts_with('override ')
		|| line.starts_with('async ')
}

// read_summarize_braces keeps declarations and drops recognized function
// bodies, noting how many lines each hid.
fn read_summarize_braces(content string) string {
	lines := content.split_into_lines()
	mut out := []string{}
	mut in_body := false
	mut depth := 0
	mut omitted := 0
	mut total := 0
	for line in lines {
		if in_body {
			depth += line_brace_delta(line)
			omitted++
			if depth <= 0 {
				in_body = false
				body := omitted - 1
				if body > 0 {
					out << '// ... ${body} body lines omitted'
					total += body
				}
				omitted = 0
			}
			continue
		}
		out << line
		if read_is_brace_fn(line.trim_space()) {
			opens := line_brace_delta(line)
			if opens > 0 {
				in_body = true
				depth = opens
			}
		}
	}
	if in_body {
		body := omitted - 1
		if body > 0 {
			out << '// ... ${body} body lines omitted (unclosed function)'
			total += body
		}
	}
	mut text := out.join('\n')
	if content.ends_with('\n') {
		text += '\n'
	}
	if total > 0 {
		text += '// [vtok] ${total} body lines omitted in total; re-run with --full for everything\n'
	}
	if text.len >= content.len {
		return content
	}
	return text
}

// read_compact_json minifies valid JSON, or returns none when it does not
// parse.
fn read_compact_json(content string) ?string {
	value := json2.decode[json2.Any](content.trim_space()) or { return none }
	return json2.encode(value)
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
	out << '... [${hidden} lines hidden, run ${filter.command_text(['vtok', 'read', path, '--full'])} for everything]'
	for i in lines.len - read_tail .. lines.len {
		out << lines[i]
	}
	mut text := out.join('\n')
	if content.ends_with('\n') {
		text += '\n'
	}
	if text.len >= content.len {
		return content
	}
	return text
}

fn read_help() string {
	return 'usage: vtok read <file> [--full] [--lines FROM:TO]\n' +
		'\n' +
		'Prints a file compactly: V files keep declarations and lose function\n' +
		'bodies, other text keeps its head and tail. --full prints every byte.\n'
}
