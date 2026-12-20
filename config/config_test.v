module config

import os

// config_test_dir points the config at a fresh temp directory for one test.
fn config_test_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_config_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	os.setenv('VTOK_DATA_DIR', dir, true)
	return dir
}

fn test_defaults_when_missing() {
	dir := config_test_dir('missing')
	defer {
		os.rmdir_all(dir) or {}
	}
	cfg := load()
	assert cfg.generic
	assert cfg.cache_entries == default_cache_entries
	assert cfg.cache_bytes == default_cache_bytes
	assert cfg.disabled_filters.len == 0
}

fn test_reads_a_written_config() {
	dir := config_test_dir('roundtrip')
	defer {
		os.rmdir_all(dir) or {}
	}
	want := Config{
		disabled_filters: ['ls', 'cat']
		generic:          false
		cache_entries:    7
		cache_bytes:      1234
	}
	save(want)!
	got := load()
	assert got.disabled_filters == ['ls', 'cat']
	assert !got.generic
	assert got.cache_entries == 7
	assert got.cache_bytes == 1234
	assert got.disabled('ls')
	assert !got.disabled('grep')
}

fn test_normalized_replaces_invalid_values() {
	cfg := Config{
		cache_entries: -1
		cache_bytes:   0
	}.normalized()
	assert cfg.cache_entries == default_cache_entries
	assert cfg.cache_bytes == default_cache_bytes
}

fn test_custom_filters_roundtrip_and_validation() {
	dir := config_test_dir('custom')
	defer {
		os.rmdir_all(dir) or {}
	}
	save(Config{
		custom_filters: [
			CustomFilterSpec{
				name:      'my-tool'
				commands:  ['mytool']
				keep:      ['error']
				drop:      ['progress']
				max_lines: 5
			},
			CustomFilterSpec{
				name:     ''
				commands: ['x']
			},
			CustomFilterSpec{
				name: 'no-commands'
			},
		]
	})!
	got := load()
	assert got.custom_filters.len == 1
	assert got.custom_filters[0].name == 'my-tool'
	assert got.custom_filters[0].max_lines == 5
}

fn test_invalid_json_falls_back_to_defaults() {
	dir := config_test_dir('invalid')
	defer {
		os.rmdir_all(dir) or {}
	}
	os.write_file(path(), 'not json') or { panic(err) }
	cfg := load()
	assert cfg.generic
	assert cfg.cache_entries == default_cache_entries
}
