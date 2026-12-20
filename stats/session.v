module stats

// FilterTotal aggregates one filter label.
pub struct FilterTotal {
pub mut:
	label string
	count int
	raw   int
	out   int
}

// SessionSummary is the adoption view over a set of records.
pub struct SessionSummary {
pub mut:
	runs    int
	applied int
	raw     int
	out     int
	filters []FilterTotal
}

// saved returns the bytes vtok removed across the records.
pub fn (s SessionSummary) saved() int {
	return s.raw - s.out
}

// applied_pct returns the share of runs a filter actually compressed.
pub fn (s SessionSummary) applied_pct() f64 {
	if s.runs == 0 {
		return 0
	}
	return f64(s.applied) * 100.0 / f64(s.runs)
}

// session_summary groups records by filter and counts how often a filter
// applied versus passing output through.
pub fn session_summary(records []Record) SessionSummary {
	mut by_label := map[string]int{}
	mut s := SessionSummary{}
	for r in records {
		s.runs++
		s.raw += r.raw
		s.out += r.out
		if r.filter != 'passthrough' {
			s.applied++
		}
		idx := by_label[r.filter] or {
			by_label[r.filter] = s.filters.len
			s.filters << FilterTotal{
				label: r.filter
			}
			s.filters.len - 1
		}
		s.filters[idx].count++
		s.filters[idx].raw += r.raw
		s.filters[idx].out += r.out
	}
	s.filters.sort_with_compare(fn (a &FilterTotal, b &FilterTotal) int {
		sa := a.raw - a.out
		sb := b.raw - b.out
		if sa != sb {
			return sb - sa
		}
		return a.label.compare(b.label)
	})
	return s
}

// render_session formats the adoption summary and the per-filter table.
pub fn render_session(s SessionSummary) string {
	mut lines := []string{}
	lines << '${pad_right('runs:', 9)} ${s.runs}'
	lines << '${pad_right('applied:', 9)} ${s.applied} (${s.applied_pct():.1f}%)'
	lines << '${pad_right('raw:', 9)} ${s.raw} B'
	lines << '${pad_right('kept:', 9)} ${s.out} B'
	lines << '${pad_right('saved:', 9)} ${s.saved()} B'
	lines << ''
	lines << 'filters:'
	if s.filters.len == 0 {
		lines << '  (none)'
		return lines.join('\n')
	}
	lines << '  ${pad_right('FILTER', 14)} ${pad_left('RUNS', 6)} ${pad_left('RAW', 9)} ${pad_left('KEPT', 9)} ${pad_left('SAVED', 9)}'
	for f in s.filters {
		lines << '  ${pad_right(f.label, 14)} ${pad_left('${f.count}', 6)} ${pad_left('${f.raw}', 9)} ${pad_left('${f.out}', 9)} ${pad_left('${f.raw - f.out}', 9)}'
	}
	return lines.join('\n')
}
