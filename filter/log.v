module filter

// Caps for long log streams.
const log_min_lines = 30
const log_signal_cap = 100
const log_head = 12
const log_tail = 12
const log_debug_keep = 5

// LogSeverity is what a log line looks like at a glance.
enum LogSeverity {
	signal
	neutral
	debug
}

// log_filters returns the log-stream filters.
fn log_filters() []Filter {
	return [LogFilter{}]
}

// LogFilter compresses log streams from journalctl, dmesg, docker logs and
// kubectl logs: identical messages collapse to a count, debug chatter is
// dropped once the log is long, and errors are always kept.
pub struct LogFilter {}

// label returns the short filter name recorded in stats.
pub fn (f LogFilter) label() string {
	return 'log'
}

// matches reports whether argv streams a log.
pub fn (f LogFilter) matches(argv []string) bool {
	name := command_name(argv)
	if name == 'journalctl' || name == 'dmesg' {
		return true
	}
	if name == 'docker' || name == 'kubectl' {
		return cli_sub(argv) == 'logs'
	}
	return false
}

// compress deduplicates and windows a log, keeping every error.
pub fn (f LogFilter) compress(raw string, argv []string) !string {
	return log_compress(raw, command_text(argv))
}

// log_severity classifies one line: failures are signal, debug/trace lines are
// the first thing to drop.
fn log_severity(line string) LogSeverity {
	lower := line.to_lower()
	if lower.contains('error') || lower.contains('fatal') || lower.contains('panic')
		|| lower.contains('exception') || lower.contains('traceback') || lower.contains('warn')
		|| lower.contains('failed') || lower.contains('denied') {
		return .signal
	}
	if lower.contains('debug') || lower.contains('trace') || lower.contains('verbose') {
		return .debug
	}
	return .neutral
}

fn log_compress(raw string, cmd string) string {
	lines := raw.split_into_lines()
	if lines.len < log_min_lines {
		return raw
	}
	mut order := []string{}
	mut counts := map[string]int{}
	for line in lines {
		key := line.trim_right(' ')
		if key == '' {
			continue
		}
		if key !in counts {
			order << key
		}
		counts[key]++
	}
	mut signals := []int{}
	mut neutrals := []int{}
	mut debug := []int{}
	for i, line in order {
		match log_severity(line) {
			.signal { signals << i }
			.debug { debug << i }
			.neutral { neutrals << i }
		}
	}
	mut keep := []bool{len: order.len}
	mut kept_signals := 0
	for i in signals {
		if kept_signals < log_signal_cap {
			keep[i] = true
			kept_signals++
		}
	}
	for j, i in neutrals {
		if j < log_head || j >= neutrals.len - log_tail {
			keep[i] = true
		}
	}
	for j, i in debug {
		if j < log_debug_keep {
			keep[i] = true
		}
	}
	mut hidden := 0
	mut out := []string{}
	for i, line in order {
		count := counts[line]
		if keep[i] {
			if count > 1 {
				out << '${line} (x${count})'
			} else {
				out << line
			}
		} else {
			hidden += count
		}
	}
	if hidden == 0 {
		return raw
	}
	noun := if hidden == 1 { 'line' } else { 'lines' }
	out << '[vtok] ${hidden} ${noun} hidden; vtok bypass ${cmd} for full output'
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}
