module stats

fn test_session_summary_groups_filters() {
	records := [
		Record{
			cmd:    'ls'
			filter: 'ls'
			raw:    100
			out:    20
		},
		Record{
			cmd:    'git status'
			filter: 'git-status'
			raw:    200
			out:    50
		},
		Record{
			cmd:    'ls -l'
			filter: 'ls'
			raw:    100
			out:    90
		},
		Record{
			cmd:    'cat x'
			filter: 'passthrough'
			raw:    50
			out:    50
		},
	]
	s := session_summary(records)
	assert s.runs == 4
	assert s.applied == 3
	assert s.raw == 450
	assert s.out == 210
	assert s.saved() == 240
	assert s.applied_pct() == 75.0
	assert s.filters.len == 3
	assert s.filters[0].label == 'git-status'
	assert s.filters[0].count == 1
	assert s.filters[1].label == 'ls'
	assert s.filters[1].count == 2
}

fn test_render_session() {
	s := session_summary([Record{
		cmd:    'ls'
		filter: 'ls'
		raw:    100
		out:    20
	}])
	lines := render_session(s).split_into_lines()
	assert lines[0] == 'runs:     1'
	assert lines[1] == 'applied:  1 (100.0%)'
	assert lines[2] == 'raw:      100 B'
	assert lines[3] == 'kept:     20 B'
	assert lines[4] == 'saved:    80 B'
	assert lines[8].contains('ls')
	assert lines[8].contains('80')
}

fn test_render_session_empty() {
	text := render_session(session_summary([]))
	assert text.contains('runs:     0')
	assert text.contains('(none)')
}
