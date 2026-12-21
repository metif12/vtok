module filter

import config
import os

fn custom_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_custom_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	os.setenv('VTOK_DATA_DIR', dir, true)
	return dir
}

fn test_custom_filter_compresses_and_matches() {
	dir := custom_test_dir('basic')
	defer {
		os.rmdir_all(dir) or {}
	}
	config.save(config.Config{
		custom_filters: [config.CustomFilterSpec{
			name:      'my-tool'
			commands:  ['MyTool']
			keep:      ['error']
			drop:      ['progress']
			max_lines: 3
		}]
	}) or { panic(err) }
	mut raw := ''
	for i in 0 .. 20 {
		raw += 'progress ${i}\n'
	}
	raw += 'error: boom\n'
	for i in 0 .. 20 {
		raw += 'item ${i}\n'
	}
	got := compress(['mytool', '--x'], raw)
	assert got.applied
	assert got.label == 'my-tool'
	assert got.text.contains('error: boom')
	assert !got.text.contains('progress 0')
	assert got.text.contains('item 2')
	assert !got.text.contains('item 3')
	assert got.text.contains('vtok bypass mytool --x')
	assert wants(['mytool'])
	assert !wants(['othertool'])
}

fn test_custom_filter_can_be_disabled() {
	dir := custom_test_dir('disabled')
	defer {
		os.rmdir_all(dir) or {}
	}
	config.save(config.Config{
		disabled_filters: ['my-tool']
		custom_filters:   [config.CustomFilterSpec{
			name:     'my-tool'
			commands: ['mytool']
		}]
	}) or { panic(err) }
	raw := 'a\nb\n'
	got := compress(['mytool'], raw)
	assert !got.applied
	assert !wants(['mytool'])
}

fn test_custom_filter_stages() {
	dir := custom_test_dir('stages')
	defer {
		os.rmdir_all(dir) or {}
	}
	config.save(config.Config{
		custom_filters: [config.CustomFilterSpec{
			name:       'staged'
			commands:   ['staged']
			strip_ansi: true
			dedupe:     true
			max_line:   20
			head:       3
			max_lines:  100
		}]
	}) or { panic(err) }
	mut raw := ''
	for _ in 0 .. 10 {
		raw += '\x1b[31mrepeat\x1b[0m\n'
	}
	raw += 'a_very_long_line_that_should_be_cut\n'
	raw += 'short\n'
	raw += 'another\n'
	raw += 'last\n'
	got := compress(['staged'], raw)
	assert got.applied
	assert !got.text.contains('\x1b')
	assert got.text.contains('repeat (x10)')
	assert got.text.contains('a_very_long_line_tha...')
	assert !got.text.contains('another')
	assert got.text.contains('vtok bypass staged')
}

fn test_custom_filter_tail_stage() {
	dir := custom_test_dir('tail')
	defer {
		os.rmdir_all(dir) or {}
	}
	config.save(config.Config{
		custom_filters: [config.CustomFilterSpec{
			name:     'last-only'
			commands: ['lastonly']
			tail:     2
		}]
	}) or { panic(err) }
	mut raw := ''
	for i in 0 .. 20 {
		raw += 'row ${i}\n'
	}
	got := compress(['lastonly'], raw)
	assert got.applied
	assert got.text.contains('row 18')
	assert got.text.contains('row 19')
	assert !got.text.contains('row 17')
}

fn test_custom_filter_stage_without_hidden_lines() {
	dir := custom_test_dir('stage_nohide')
	defer {
		os.rmdir_all(dir) or {}
	}
	config.save(config.Config{
		custom_filters: [config.CustomFilterSpec{
			name:       'ansi-only'
			commands:   ['ansionly']
			strip_ansi: true
		}]
	}) or { panic(err) }
	raw := '\x1b[31mred\x1b[0m\n\x1b[32mgreen\x1b[0m\n'
	got := compress(['ansionly'], raw)
	assert got.applied
	assert !got.text.contains('\x1b')
	assert got.text == 'red\ngreen\n'
}

fn test_custom_filter_keep_wins_over_drop() {
	dir := custom_test_dir('keep_wins')
	defer {
		os.rmdir_all(dir) or {}
	}
	config.save(config.Config{
		custom_filters: [config.CustomFilterSpec{
			name:     'both'
			commands: ['both']
			drop:     ['debug']
			keep:     ['error']
		}]
	}) or { panic(err) }
	mut raw := ''
	for i in 0 .. 10 {
		raw += 'debug line ${i}\n'
	}
	raw += 'error: debug info unavailable\n'
	got := compress(['both'], raw)
	assert got.applied
	assert got.text.contains('error: debug info unavailable')
	assert !got.text.contains('debug line 0')
}

fn test_custom_filter_never_grows() {
	dir := custom_test_dir('nogrow')
	defer {
		os.rmdir_all(dir) or {}
	}
	config.save(config.Config{
		custom_filters: [config.CustomFilterSpec{
			name:      'tiny'
			commands:  ['tiny']
			max_lines: 100
		}]
	}) or { panic(err) }
	raw := 'a\nb\n'
	assert compress(['tiny'], raw).text == raw
}
