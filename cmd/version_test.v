module cmd

import os

fn test_version_number_is_not_unknown() {
	assert version_number() != 'unknown'
	assert version_number().contains('.')
}

fn test_version_number_matches_vmod_file() {
	content := version_number()
	assert content.len > 0
	// The embedded copy and the file on disk must agree: one source of truth.
	vmod := os.read_file(os.join_path(@DIR, '..', 'v.mod'))!
	mut found := false
	for line in vmod.split_into_lines() {
		if line.trim_space().starts_with('version:') {
			assert line.contains(content)
			found = true
		}
	}
	assert found, 'no version field in v.mod'
}
