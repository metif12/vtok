module stats

import json2
import time

// CommandTotal is the aggregate for one command.
pub struct CommandTotal {
pub mut:
	cmd   string
	count int
	raw   int
	out   int
}

// Summary aggregates every record.
pub struct Summary {
pub mut:
	count    int
	raw      int
	out      int
	commands []CommandTotal
}

// DayTotal is the aggregate for one calendar day.
pub struct DayTotal {
pub mut:
	date  string
	count int
	raw   int
	out   int
}

// GainJSON is the machine readable form of a Summary.
struct GainJSON {
	records      int
	commands     int
	raw          int
	kept         int
	saved        int
	saved_pct    f64
	tokens_kept  int
	tokens_saved int
	top          []CommandTotal
}

// history_limit caps how many records `vtok gain --history` prints.
pub const history_limit = 20

// top_commands_limit caps the table in the plain summary.
const top_commands_limit = 10

// graph_days is how many day buckets the graph shows.
const graph_days = 30

// graph_width is the longest bar, in characters.
const graph_width = 40

// saved returns the bytes vtok removed from the agent's view.
pub fn (s Summary) saved() int {
	return s.raw - s.out
}

// saved_pct returns the share of raw bytes removed, 0 when nothing ran.
pub fn (s Summary) saved_pct() f64 {
	if s.raw == 0 {
		return 0
	}
	return f64(s.saved()) * 100.0 / f64(s.raw)
}

// saved returns the bytes vtok removed for one command.
pub fn (c CommandTotal) saved() int {
	return c.raw - c.out
}

// saved returns the bytes vtok removed for one day.
pub fn (d DayTotal) saved() int {
	return d.raw - d.out
}

// summarize aggregates records per command, largest saving first.
pub fn summarize(records []Record) Summary {
	mut by_cmd := map[string]int{}
	mut totals := []CommandTotal{}
	mut s := Summary{}
	for r in records {
		s.count++
		s.raw += r.raw
		s.out += r.out
		idx := by_cmd[r.cmd] or {
			by_cmd[r.cmd] = totals.len
			totals << CommandTotal{
				cmd: r.cmd
			}
			totals.len - 1
		}
		totals[idx].count++
		totals[idx].raw += r.raw
		totals[idx].out += r.out
	}
	totals.sort_with_compare(fn (a &CommandTotal, b &CommandTotal) int {
		return (b.raw - b.out) - (a.raw - a.out)
	})
	s.commands = totals
	return s
}

// day_key returns the day a record belongs to: YYYY-MM-DD in UTC, or
// 'unknown' when the record carries no timestamp.
pub fn day_key(r Record) string {
	if r.ts == 0 {
		return 'unknown'
	}
	return time.unix(r.ts).ymmdd()
}

// daily_totals groups records by day, oldest first.
pub fn daily_totals(records []Record) []DayTotal {
	mut by_day := map[string]int{}
	mut days := []DayTotal{}
	for r in records {
		key := day_key(r)
		idx := by_day[key] or {
			by_day[key] = days.len
			days << DayTotal{
				date: key
			}
			days.len - 1
		}
		days[idx].count++
		days[idx].raw += r.raw
		days[idx].out += r.out
	}
	days.sort_with_compare(fn (a &DayTotal, b &DayTotal) int {
		return a.date.compare(b.date)
	})
	return days
}

// last_days returns the newest n day buckets, keeping their order.
pub fn last_days(days []DayTotal, n int) []DayTotal {
	if n <= 0 || days.len == 0 {
		return []DayTotal{}
	}
	start := if days.len > n { days.len - n } else { 0 }
	return days[start..]
}

// recent_records returns up to limit records, newest first. Records are
// appended in order, so file order is age order.
pub fn recent_records(records []Record, limit int) []Record {
	mut out := []Record{}
	if limit <= 0 {
		return out
	}
	for idx in 0 .. records.len {
		if out.len >= limit {
			break
		}
		out << records[records.len - 1 - idx]
	}
	return out
}

fn pad_right(s string, width int) string {
	if s.len >= width {
		return s
	}
	return s + ' '.repeat(width - s.len)
}

fn pad_left(s string, width int) string {
	if s.len >= width {
		return s
	}
	return ' '.repeat(width - s.len) + s
}

// render_summary formats the overall savings and the top commands with the
// estimator from the environment.
pub fn render_summary(s Summary) string {
	return render_summary_with(s, estimator_from_env())
}

// render_summary_with formats the overall savings using est.
pub fn render_summary_with(s Summary, est Estimator) string {
	mut lines := []string{}
	lines << '${pad_right('records:', 9)} ${s.count}'
	lines << '${pad_right('commands:', 9)} ${s.commands.len}'
	lines << '${pad_right('raw:', 9)} ${s.raw} B'
	lines << '${pad_right('kept:', 9)} ${s.out} B'
	lines << '${pad_right('saved:', 9)} ${s.saved()} B (${s.saved_pct():.1f}%)'
	lines << '${pad_right('tokens:', 9)} ~${est.estimate(s.out)} kept, ~${est.estimate(s.saved())} saved (${est.name()})'
	lines << ''
	lines << 'top commands:'
	if s.commands.len == 0 {
		lines << '  (none)'
	} else {
		lines << '  ${pad_left('RUNS', 6)} ${pad_left('RAW', 9)} ${pad_left('KEPT', 9)} ${pad_left('SAVED', 9)}  COMMAND'
		n := if s.commands.len > top_commands_limit { top_commands_limit } else { s.commands.len }
		for c in s.commands[..n] {
			lines << '  ${pad_left('${c.count}', 6)} ${pad_left('${c.raw}', 9)} ${pad_left('${c.out}', 9)} ${pad_left('${c.saved()}', 9)}  ${c.cmd}'
		}
		if s.commands.len > n {
			lines << '  ... ${s.commands.len - n} more commands (use --json for all)'
		}
	}
	return lines.join('\n')
}

// render_daily formats a day-by-day table of the records.
pub fn render_daily(records []Record) string {
	days := daily_totals(records)
	if days.len == 0 {
		return 'no records yet'
	}
	mut lines := []string{}
	lines << '${pad_right('date', 10)} ${pad_left('commands', 8)} ${pad_left('raw', 10)} ${pad_left('kept', 10)} ${pad_left('saved', 10)}'
	mut total := DayTotal{
		date: 'total'
	}
	for d in days {
		lines << '${pad_right(d.date, 10)} ${pad_left('${d.count}', 8)} ${pad_left('${d.raw}', 10)} ${pad_left('${d.out}', 10)} ${pad_left('${d.saved()}', 10)}'
		total.count += d.count
		total.raw += d.raw
		total.out += d.out
	}
	lines << '${pad_right(total.date, 10)} ${pad_left('${total.count}', 8)} ${pad_left('${total.raw}', 10)} ${pad_left('${total.out}', 10)} ${pad_left('${total.saved()}', 10)}'
	return lines.join('\n')
}

// render_graph draws one ASCII bar per day of saved bytes.
pub fn render_graph(records []Record) string {
	days := last_days(daily_totals(records), graph_days)
	if days.len == 0 {
		return 'no records yet'
	}
	mut max_saved := 0
	for d in days {
		if d.saved() > max_saved {
			max_saved = d.saved()
		}
	}
	mut lines := []string{}
	lines << 'saved bytes per day (last ${graph_days} days)'
	lines << ''
	for d in days {
		saved := d.saved()
		mut width := 0
		if saved > 0 && max_saved > 0 {
			width = int(f64(saved) * f64(graph_width) / f64(max_saved))
			if width == 0 {
				width = 1
			}
		}
		mut line := '${pad_right(d.date, 10)} ${pad_left('${saved}', 10)}'
		if width > 0 {
			line += '  ${'#'.repeat(width)}'
		}
		lines << line
	}
	return lines.join('\n')
}

// render_history formats the newest records, one line each.
pub fn render_history(records []Record, limit int) string {
	recent := recent_records(records, limit)
	if recent.len == 0 {
		return 'no records yet'
	}
	mut lines := []string{}
	lines << '${pad_right('TIME', 16)} ${pad_left('EXIT', 4)} ${pad_left('RAW', 9)} ${pad_left('KEPT', 9)} ${pad_left('SAVED', 9)}  COMMAND'
	for r in recent {
		mut stamp := 'unknown'
		if r.ts != 0 {
			t := time.unix(r.ts)
			stamp = '${t.ymmdd()} ${t.hhmm()}'
		}
		lines << '${pad_right(stamp, 16)} ${pad_left('${r.exit}', 4)} ${pad_left('${r.raw}', 9)} ${pad_left('${r.out}', 9)} ${pad_left('${r.raw - r.out}', 9)}  ${r.cmd}'
	}
	return lines.join('\n')
}

// render_json formats a summary as one line of JSON with the estimator from
// the environment.
pub fn render_json(s Summary) string {
	return render_json_with(s, estimator_from_env())
}

// render_json_with formats a summary as one line of JSON using est.
pub fn render_json_with(s Summary, est Estimator) string {
	g := GainJSON{
		records:      s.count
		commands:     s.commands.len
		raw:          s.raw
		kept:         s.out
		saved:        s.saved()
		saved_pct:    s.saved_pct()
		tokens_kept:  est.estimate(s.out)
		tokens_saved: est.estimate(s.saved())
		top:          s.commands
	}
	return json2.encode(g)
}
