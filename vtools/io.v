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

// LineReader streams a file line by line so a tool that needs only part of a
// huge file never holds all of it. Lines come back with their terminator, so
// callers can reproduce the input exactly.
pub struct LineReader {
mut:
	file      os.File
	owns_file bool
	buf       []u8
	pending   []u8
	eof       bool
}

// new_line_reader opens path for streaming; '-' reads stdin.
pub fn new_line_reader(path string) !LineReader {
	if path == '-' {
		return LineReader{
			pending: os.get_raw_stdin()
			eof:     true
		}
	}
	return LineReader{
		file:      os.open(path)!
		owns_file: true
		buf:       []u8{len: 64 * 1024}
	}
}

// next returns the next line including its line ending, or none at EOF.
pub fn (mut r LineReader) next() ?string {
	for {
		mut idx := -1
		for i in 0 .. r.pending.len {
			if r.pending[i] == `\n` {
				idx = i
				break
			}
		}
		if idx >= 0 {
			line := r.pending[..idx + 1].bytestr()
			r.pending = r.pending[idx + 1..].clone()
			return line
		}
		if r.eof {
			if r.pending.len == 0 {
				return none
			}
			line := r.pending.bytestr()
			r.pending = []u8{}
			return line
		}
		n := r.file.read(mut r.buf) or { 0 }
		if n <= 0 {
			r.eof = true
		} else {
			r.pending << r.buf[..n]
		}
	}
	return none
}

// close releases the file, if this reader opened one.
pub fn (mut r LineReader) close() {
	if r.owns_file {
		r.file.close()
	}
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
