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
