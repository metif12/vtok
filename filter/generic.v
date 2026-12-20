module filter

// Caps for the generic compressor. It only touches output long enough to be
// worth windowing, and it keeps every signal-looking line it can find.
const generic_min_lines = 40
const generic_head = 30
const generic_tail = 15
const generic_max_line = 400
const generic_max_signal = 20

// generic_signal_words marks lines worth keeping from the hidden middle. The
// list is deliberately about failure and refusal, not ordinary prose.
const generic_signal_words = ['error', 'failed', 'failure', 'fail:', 'panic', 'exception', 'traceback',
	'assert', 'fatal', 'warning', 'denied', 'not found', 'no such file', 'timed out', 'timeout',
	'segmentation', 'undefined reference', 'cannot ', 'could not']

// generic_strip_ansi removes CSI color codes and OSC sequences from one line.
fn generic_strip_ansi(line string) string {
	if !line.contains('\x1b') {
		return line
	}
	mut out := ''
	mut i := 0
	for i < line.len {
		if line[i] != 0x1b {
			out += line[i..i + 1]
			i++
			continue
		}
		i++
		if i >= line.len {
			break
		}
		if line[i] == `[` {
			i++
			for i < line.len && !(line[i] >= u8(0x40) && line[i] <= u8(0x7e)) {
				i++
			}
			if i < line.len {
				i++
			}
		} else if line[i] == `]` {
			i++
			for i < line.len && line[i] != 7 {
				if line[i] == 0x1b && i + 1 < line.len && line[i + 1] == `\\` {
					i += 2
					break
				}
				i++
			}
			if i < line.len && line[i] == 7 {
				i++
			}
		} else {
			i++
		}
	}
	return out
}

// generic_collapse_carriage keeps only the final state of an in-place
// progress line. It works on physical lines before splitting, because
// split_into_lines treats a lone carriage return as a line break too.
fn generic_collapse_carriage(raw string) string {
	mut out := []string{}
	for physical in raw.split('\n') {
		mut line := physical.trim_right('\r')
		if line.contains('\r') {
			line = line.all_after_last('\r')
		}
		out << line
	}
	return out.join('\n')
}

// generic_clean_line strips escapes, carriage-return rewrites and trailing
// blanks, keeping only the final state of an in-place progress line.
fn generic_clean_line(line string) string {
	clean := generic_strip_ansi(line).trim_right('\r')
	if clean.contains('\r') {
		return clean.all_after_last('\r').trim_space()
	}
	return clean.trim_right(' ')
}

// generic_is_signal reports whether a line looks like a failure or warning.
fn generic_is_signal(line string) bool {
	lower := line.to_lower()
	for word in generic_signal_words {
		if lower.contains(word) {
			return true
		}
	}
	return false
}

// generic_run_line marks a run of identical lines instead of repeating them.
fn generic_run_line(line string, run int) string {
	if run <= 1 {
		return line
	}
	return '${line} (x${run})'
}

// compress_generic is the fallback for commands with no dedicated filter: it
// strips terminal control noise, collapses repeated lines and windows the
// result, always keeping failure-looking lines. Output that would not shrink
// is returned unchanged.
pub fn compress_generic(raw string, cmd string) string {
	if raw == '' {
		return raw
	}
	lines := generic_collapse_carriage(raw).split_into_lines()
	if lines.len < generic_min_lines {
		return raw
	}
	mut cleaned := []string{}
	for line in lines {
		cut, _ := fs_cut_line(generic_clean_line(line), generic_max_line)
		cleaned << cut
	}
	mut compact := []string{}
	mut dropped := 0
	mut run := 1
	for i in 1 .. cleaned.len {
		if cleaned[i] == cleaned[i - 1] {
			run++
			continue
		}
		if run > 1 {
			dropped += run - 1
		}
		compact << generic_run_line(cleaned[i - 1], run)
		run = 1
	}
	if run > 1 {
		dropped += run - 1
	}
	compact << generic_run_line(cleaned[cleaned.len - 1], run)
	mut spaced := []string{}
	for line in compact {
		if line == '' && spaced.len > 0 && spaced[spaced.len - 1] == '' {
			dropped++
			continue
		}
		spaced << line
	}
	if spaced.len <= generic_min_lines {
		result := spaced.join('\n')
		if result.len < raw.len {
			return result
		}
		return raw
	}
	head_n := if spaced.len < generic_head + generic_tail { spaced.len / 2 } else { generic_head }
	mut tail_n := spaced.len - head_n
	if tail_n > generic_tail {
		tail_n = generic_tail
	}
	mut out := []string{}
	for i in 0 .. head_n {
		out << spaced[i]
	}
	mut signal := []string{}
	for i in head_n .. spaced.len - tail_n {
		if generic_is_signal(spaced[i]) && signal.len < generic_max_signal {
			signal << spaced[i]
		}
	}
	if signal.len > 0 {
		out << '[signal lines from the hidden middle]'
		out << signal
	}
	hidden := dropped + (spaced.len - head_n - tail_n - signal.len)
	if hidden > 0 {
		noun := if hidden == 1 { 'line' } else { 'lines' }
		out << '... [${hidden} ${noun} hidden, run vtok bypass ${cmd} for the full output]'
	}
	for i in spaced.len - tail_n .. spaced.len {
		out << spaced[i]
	}
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}
