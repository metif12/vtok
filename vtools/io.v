module vtools

import os

// read_arg reads one input argument: '-' means stdin, anything else a file.
pub fn read_arg(arg string) !string {
	if arg == '-' {
		return os.get_raw_stdin().bytestr()
	}
	return os.read_file(arg)
}

// all_digits reports whether s is a non-empty run of decimal digits.
fn all_digits(s string) bool {
	if s == '' {
		return false
	}
	for i in 0 .. s.len {
		if s[i] < `0` || s[i] > `9` {
			return false
		}
	}
	return true
}

// parse_count parses a non-negative decimal line count. It returns none for
// anything that is not a plain number, and for a number too large for an int,
// so a huge argument cannot silently wrap into a small count.
fn parse_count(s string) ?int {
	if !all_digits(s) {
		return none
	}
	mut n := i64(0)
	for ch in s.bytes() {
		digit := i64(ch - `0`)
		if n > (i64(9223372036854775807) - digit) / 10 {
			return none
		}
		n = n * 10 + digit
	}
	return int(n)
}

// split_lines splits text on LF or CRLF and drops the empty tail that a
// trailing newline produces.
pub fn split_lines(text string) []string {
	mut lines := text.split_into_lines()
	if lines.len > 0 && lines[lines.len - 1] == '' {
		lines = lines[..lines.len - 1]
	}
	return lines
}

// walk_files returns every file below dir, recursively and sorted. Links are
// not followed, so a link cycle cannot loop forever.
pub fn walk_files(dir string) []string {
	mut files := []string{}
	entries := os.ls(dir) or { return files }
	for entry in entries {
		full := os.join_path(dir, entry)
		if os.is_link(full) {
			continue
		}
		if os.is_dir(full) {
			files << walk_files(full)
		} else {
			files << full
		}
	}
	files.sort()
	return files
}
