module filter

fn test_log_matches() {
	assert LogFilter{}.matches(['journalctl', '-u', 'nginx'])
	assert LogFilter{}.matches(['dmesg'])
	assert LogFilter{}.matches(['docker', 'logs', 'web'])
	assert LogFilter{}.matches(['kubectl', 'logs', 'pod'])
	assert !LogFilter{}.matches(['docker', 'ps'])
	assert !LogFilter{}.matches(['kubectl', 'get', 'pods'])
}

fn test_log_short_input_is_left_alone() {
	raw := 'line one\nline two\n'
	assert LogFilter{}.compress(raw, ['dmesg'])! == raw
}

fn test_log_dedupes_keeps_errors_and_drops_debug() {
	mut raw := ''
	for i in 0 .. 40 {
		raw += 'debug: frame ${i}\n'
	}
	for i in 0 .. 20 {
		raw += 'request handled ${i}\n'
	}
	raw += 'error: database is down\n'
	raw += 'error: database is down\n'
	raw += 'error: database is down\n'
	got := LogFilter{}.compress(raw, ['journalctl'])!
	assert got.contains('error: database is down (x3)')
	assert got.contains('request handled 0')
	assert !got.contains('debug: frame 20')
	assert got.contains('vtok bypass journalctl')
	assert got.len < raw.len
}

fn test_log_registered() {
	mut labels := []string{}
	for f in all() {
		labels << f.label()
	}
	assert 'log' in labels
}
