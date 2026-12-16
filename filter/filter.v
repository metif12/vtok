module filter

import os

// Filter compresses the merged output of one command family.
pub interface Filter {
	// label is the short name recorded in stats.
	label() string
	// matches reports whether this filter handles argv.
	matches(argv []string) bool
	// compress returns the reduced output, or an error when it refuses.
	compress(raw string) !string
}

// all returns every registered filter, most specific first.
pub fn all() []Filter {
	mut fs := []Filter{}
	fs << vlang_filters()
	fs << git_filters()
	fs << fs_filters()
	return fs
}

// command_name returns argv[0] without its directory and .exe suffix.
pub fn command_name(argv []string) string {
	if argv.len == 0 {
		return ''
	}
	name := os.base(argv[0])
	if name.to_lower().ends_with('.exe') {
		return name[..name.len - 4]
	}
	return name
}

// wants reports whether any registered filter handles argv.
pub fn wants(argv []string) bool {
	for f in all() {
		if f.matches(argv) {
			return true
		}
	}
	return false
}
