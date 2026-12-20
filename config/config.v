module config

import json2
import os
import stats

// Defaults are the values used when config.json is missing or a field is
// absent or invalid.
pub const default_cache_entries = 100
pub const default_cache_bytes = i64(64 * 1024 * 1024)
pub const default_max_ls_names = 10
pub const default_token_estimator = 'bytes/4'

// CustomFilterSpec declares one user-defined output filter. Matching is
// literal and case-insensitive: a line is dropped when it contains any drop
// string, and always kept when it contains any keep string.
pub struct CustomFilterSpec {
pub mut:
	name       string
	commands   []string
	keep       []string
	drop       []string
	max_lines  int = 40
	strip_ansi bool
	dedupe     bool
	max_line   int
	head       int
	tail       int
}

// Config is the user's vtok settings, read from config.json in the data dir.
pub struct Config {
pub mut:
	disabled_filters []string
	custom_filters   []CustomFilterSpec
	generic          bool   = true
	cache_entries    int    = default_cache_entries
	cache_bytes      i64    = default_cache_bytes
	max_ls_names     int    = default_max_ls_names
	token_estimator  string = default_token_estimator
}

// path returns where config.json lives.
pub fn path() string {
	return os.join_path(stats.data_dir(), 'config.json')
}

// load reads the config, falling back to defaults when it is missing or not
// valid JSON. It never fails a command.
pub fn load() Config {
	text := os.read_file(path()) or { return Config{} }
	cfg := json2.decode[Config](text) or { return Config{} }
	return cfg.normalized()
}

// normalized replaces out-of-range values with the defaults.
pub fn (c Config) normalized() Config {
	mut out := c
	if out.cache_entries <= 0 {
		out.cache_entries = default_cache_entries
	}
	if out.cache_bytes <= 0 {
		out.cache_bytes = default_cache_bytes
	}
	if out.max_ls_names <= 0 {
		out.max_ls_names = default_max_ls_names
	}
	if out.token_estimator.trim_space() == '' {
		out.token_estimator = default_token_estimator
	}
	mut specs := []CustomFilterSpec{}
	for spec in out.custom_filters {
		mut s := spec
		if s.name.trim_space() == '' || s.commands.len == 0 {
			continue
		}
		if s.max_lines <= 0 {
			s.max_lines = 40
		}
		specs << s
	}
	out.custom_filters = specs
	return out
}

// disabled reports whether a filter label is switched off.
pub fn (c Config) disabled(label string) bool {
	return label in c.disabled_filters
}

// save writes the config back, creating the data dir.
pub fn save(c Config) ! {
	os.mkdir_all(stats.data_dir())!
	os.write_file(path(), json2.encode(c.normalized(), escape_unicode: true))!
}
