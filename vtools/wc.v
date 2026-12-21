module vtools

import os

// wc counts lines, words and bytes like wc(1), with the small flag set
// -l, -w, -c. '-' or no file reads stdin and prints no name. When several
// files are given a total line follows. Columns are separated by single
// spaces (GNU pads them into aligned columns instead).
pub fn wc(args []string) ToolResult {
	mut show_lines := false
	mut show_words := false
	mut show_bytes := false
	mut files := []string{}
	mut options_done := false
	for arg in args {
		if options_done {
			files << arg
			continue
		}
		if arg == '--' {
			options_done = true
			continue
		}
		if arg == '-' || !arg.starts_with('-') {
			files << arg
			continue
		}
		for ch in arg[1..] {
			if ch == u8(`l`) {
				show_lines = true
			} else if ch == u8(`w`) {
				show_words = true
			} else if ch == u8(`c`) {
				show_bytes = true
			} else {
				return ToolResult{
					output:    'wc: unsupported option ${arg} (install the real tool for full support)\n'
					exit_code: 2
				}
			}
		}
	}
	all := !show_lines && !show_words && !show_bytes
	if files.len == 0 {
		files = ['-']
	}
	mut out := ''
	mut exit_code := 0
	mut total_lines := 0
	mut total_words := 0
	mut total_bytes := 0
	for path in files {
		if os.is_dir(path) {
			out += 'wc: ${path}: Is a directory\n'
			exit_code = 1
			continue
		}
		mut reader := new_line_reader(path) or {
			out += 'wc: ${path}: No such file or directory\n'
			exit_code = 1
			continue
		}
		mut line_count := 0
		mut word_count := 0
		mut byte_count := 0
		mut in_word := false
		for {
			raw := reader.next() or { break }
			byte_count += raw.len
			for ch in raw.bytes() {
				if ch == u8(`\n`) {
					line_count++
				}
				if wc_is_space(ch) {
					in_word = false
				} else if !in_word {
					in_word = true
					word_count++
				}
			}
		}
		reader.close()
		lines := line_count
		words := word_count
		bytes := byte_count
		total_lines += lines
		total_words += words
		total_bytes += bytes
		mut parts := []string{}
		if all || show_lines {
			parts << '${lines}'
		}
		if all || show_words {
			parts << '${words}'
		}
		if all || show_bytes {
			parts << '${bytes}'
		}
		if path != '-' {
			parts << path
		}
		out += parts.join(' ') + '\n'
	}
	if files.len > 1 {
		mut parts := []string{}
		if all || show_lines {
			parts << '${total_lines}'
		}
		if all || show_words {
			parts << '${total_words}'
		}
		if all || show_bytes {
			parts << '${total_bytes}'
		}
		parts << 'total'
		out += parts.join(' ') + '\n'
	}
	return ToolResult{
		output:    out
		exit_code: exit_code
	}
}

// wc_is_space reports whether ch is whitespace for word counting.
fn wc_is_space(ch u8) bool {
	return ch == u8(` `) || ch == u8(`\t`) || ch == u8(`\n`) || ch == u8(`\r`) || ch == u8(11) || ch == u8(12)
}
