module stats

import json2

fn test_saved_and_pct() {
	s := Summary{
		raw: 100
		out: 25
	}
	assert s.saved() == 75
	assert s.saved_pct() == 75.0
	assert Summary{}.saved_pct() == 0
	overflow := Summary{
		raw: 100
		out: 120
	}
	assert overflow.saved() == -20
	assert overflow.saved_pct() == -20.0
}

fn test_map_missing_key_returns_zero_value() {
	// summarize() relies on this: reading a missing map key yields the value
	// type's zero value, and only a miss runs the `or` block.
	m := {
		'a': 7
	}
	assert m['a'] == 7
	assert m['missing'] == 0
	assert m.len == 1
}

fn test_summarize_two_commands_keeps_them_apart() {
	records := [
		Record{
			cmd: 'git status'
			raw: 100
			out: 40
		},
		Record{
			cmd: 'v test'
			raw: 200
			out: 50
		},
		Record{
			cmd: 'git status'
			raw: 50
			out: 10
		},
	]
	s := summarize(records)
	assert s.count == 3
	assert s.raw == 350
	assert s.out == 100
	assert s.saved() == 250
	assert s.commands.len == 2
	mut git := CommandTotal{}
	mut vtest := CommandTotal{}
	for c in s.commands {
		if c.cmd == 'git status' {
			git = c
		}
		if c.cmd == 'v test' {
			vtest = c
		}
	}
	assert git.count == 2
	assert git.raw == 150
	assert git.out == 50
	assert git.saved() == 100
	assert vtest.count == 1
	assert vtest.raw == 200
	assert vtest.out == 50
	// largest saving first: v test saved 150, git status saved 100
	assert s.commands[0].cmd == 'v test'
}

fn test_summarize_empty() {
	s := summarize([]Record{})
	assert s.count == 0
	assert s.commands.len == 0
	assert s.saved() == 0
	assert render_summary(s).contains('records:  0')
}

fn test_daily_totals_groups_by_day() {
	records := [
		Record{
			ts:  1704067200 // 2024-01-01 00:00 UTC
			cmd: 'a'
			raw: 100
			out: 40
		},
		Record{
			ts:  1704070800 // 2024-01-01 01:00 UTC
			cmd: 'b'
			raw: 10
			out: 5
		},
		Record{
			ts:  1704153600 // 2024-01-02 00:00 UTC
			cmd: 'a'
			raw: 50
			out: 10
		},
		Record{
			ts:  0
			cmd: 'c'
			raw: 20
			out: 20
		},
	]
	days := daily_totals(records)
	assert days.len == 3
	assert days[0].date == '2024-01-01'
	assert days[0].count == 2
	assert days[0].raw == 110
	assert days[0].out == 45
	assert days[0].saved() == 65
	assert days[1].date == '2024-01-02'
	assert days[1].count == 1
	assert days[2].date == 'unknown'
	assert days[2].count == 1
	assert days[2].saved() == 0
}

fn test_last_days() {
	days := [
		DayTotal{
			date: '2024-01-01'
		},
		DayTotal{
			date: '2024-01-02'
		},
		DayTotal{
			date: '2024-01-03'
		},
		DayTotal{
			date: '2024-01-04'
		},
		DayTotal{
			date: '2024-01-05'
		},
	]
	last := last_days(days, 3)
	assert last.len == 3
	assert last[0].date == '2024-01-03'
	assert last[2].date == '2024-01-05'
	assert last_days(days, 10).len == 5
	assert last_days(days, 0).len == 0
	assert last_days([]DayTotal{}, 3).len == 0
}

fn test_render_daily_aligns_columns() {
	records := [
		Record{
			ts:  1704067200
			cmd: 'a'
			raw: 100
			out: 40
		},
		Record{
			ts:  1704070800
			cmd: 'b'
			raw: 10
			out: 5
		},
		Record{
			ts:  1704153600
			cmd: 'a'
			raw: 50
			out: 10
		},
		Record{
			ts:  0
			cmd: 'c'
			raw: 20
			out: 20
		},
	]
	lines := render_daily(records).split_into_lines()
	assert lines.len == 5
	assert lines[0].starts_with('date')
	assert lines[0].contains('commands')
	assert lines[0].contains('kept')
	for line in lines {
		assert line.len == lines[0].len
	}
	assert lines[1].starts_with('2024-01-01')
	assert lines[1].ends_with('65')
	assert lines[2].starts_with('2024-01-02')
	assert lines[3].starts_with('unknown')
	assert lines[4].starts_with('total')
	assert lines[4].ends_with('105')
}

fn test_render_graph_bars_scale() {
	records := [
		Record{
			ts:  1704067200
			raw: 100
			out: 90
		},
		Record{
			ts:  1704153600
			raw: 100
			out: 50
		},
		Record{
			ts:  1704240000
			raw: 100
			out: 0
		},
	]
	text := render_graph(records)
	assert text.contains('2024-01-01')
	assert text.contains('2024-01-02')
	assert text.contains('2024-01-03')
	mut bars := []int{}
	for line in text.split_into_lines() {
		if line.contains('#') {
			bars << line.count('#')
		}
	}
	assert bars.len == 3
	assert bars[0] < bars[1]
	assert bars[1] < bars[2]
	assert bars[2] == 40
}

fn test_render_graph_shows_last_30_days() {
	mut records := []Record{}
	for i in 0 .. 35 {
		records << Record{
			ts:  i64(1704067200) + i64(i) * 86400
			raw: 100
			out: 50
		}
	}
	lines := render_graph(records).split_into_lines()
	assert lines.len == 2 + 30
	assert lines[2].starts_with('2024-01-06')
	assert lines.last().starts_with('2024-02-04')
}

fn test_render_history_newest_first_and_capped() {
	records := [
		Record{
			ts:   1704067200
			cmd:  'first'
			raw:  100
			out:  40
			exit: 0
		},
		Record{
			ts:   1704153600
			cmd:  'second'
			raw:  10
			out:  10
			exit: 1
		},
		Record{
			ts:   1704240000
			cmd:  'third'
			raw:  5
			out:  1
			exit: 2
		},
	]
	text := render_history(records, 2)
	lines := text.split_into_lines()
	assert lines.len == 3
	assert lines[0].starts_with('TIME')
	assert lines[1].starts_with('2024-01-03 00:00')
	assert lines[1].contains('third')
	assert lines[2].contains('second')
	assert !text.contains('first')
}

fn test_render_json_roundtrip() {
	s := summarize([
		Record{
			cmd: 'git status'
			raw: 100
			out: 40
		},
		Record{
			cmd: 'v test'
			raw: 200
			out: 50
		},
	])
	g := json2.decode[GainJSON](render_json(s)) or { panic(err) }
	assert g.records == 2
	assert g.commands == 2
	assert g.raw == 300
	assert g.kept == 90
	assert g.saved == 210
	assert g.saved_pct == 70.0
	assert g.tokens_kept == 22
	assert g.tokens_saved == 52
	assert g.top.len == 2
}

fn test_render_summary_columns() {
	s := summarize([
		Record{
			cmd: 'git status'
			raw: 100
			out: 40
		},
		Record{
			cmd: 'v test'
			raw: 200
			out: 50
		},
	])
	lines := render_summary(s).split_into_lines()
	assert lines[0] == 'records:  2'
	assert lines[1] == 'commands: 2'
	assert lines[2] == 'raw:      300 B'
	assert lines[3] == 'kept:     90 B'
	assert lines[4] == 'saved:    210 B (70.0%)'
	assert lines[5] == 'tokens:   ~22 kept, ~52 saved (bytes/4)'
	assert lines[7] == 'top commands:'
	assert lines[8].contains('COMMAND')
}
