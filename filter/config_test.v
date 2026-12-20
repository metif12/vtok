module filter

import config
import os

fn test_disabled_filter_is_skipped() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_filter_config_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	old := os.getenv('VTOK_DATA_DIR')
	os.setenv('VTOK_DATA_DIR', dir, true)
	defer {
		if old == '' {
			os.unsetenv('VTOK_DATA_DIR')
		} else {
			os.setenv('VTOK_DATA_DIR', old, true)
		}
		os.rmdir_all(dir) or {}
	}
	mut raw := ''
	for i in 0 .. 20 {
		raw += 'entry_${i}.txt\n'
	}
	config.save(config.Config{
		disabled_filters: ['ls']
	}) or { panic(err) }
	off := compress(['ls'], raw)
	assert !off.applied
	assert off.text == raw

	// Removing the entry from the config turns the same filter back on.
	config.save(config.Config{}) or { panic(err) }
	on := compress(['ls'], raw)
	assert on.applied
	assert on.label == 'ls'
	assert on.text.contains('entry_0.txt')
}
