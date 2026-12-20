module cmd

fn test_recall_parse_range() {
	r := recall_parse_range('10:20') or { panic('range') }
	assert r.from == 10
	assert r.to == 20
	open := recall_parse_range(':5') or { panic('open range') }
	assert open.from == 0
	assert open.to == 5
	tail := recall_parse_range('7:') or { panic('tail range') }
	assert tail.from == 7
	assert tail.to == 0
	if _ := recall_parse_range('x:2') {
		assert false, 'a non-numeric bound must be rejected'
	}
	if _ := recall_parse_range('1') {
		assert false, 'a range needs a colon'
	}
	if _ := recall_parse_range('1:2:3') {
		assert false, 'a range has exactly two bounds'
	}
}

fn test_cache_hint_only_when_it_stays_smaller() {
	text := 'x'.repeat(100)
	hinted := cache_hint(text, '000007', 200)
	assert hinted.starts_with(text)
	assert hinted.contains('vtok recall 000007')
	assert hinted.len < 200
	assert cache_hint(text, '000007', 120) == text
	assert cache_hint(text, '', 200) == text
}

fn test_cache_hint_keeps_existing_newline() {
	text := 'x'.repeat(100) + '\n'
	hinted := cache_hint(text, '000001', 200)
	assert !hinted.contains('\n\n')
}
