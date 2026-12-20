module filter

import os

// Filter compresses the merged output of one command family.
pub interface Filter {
	// label is the short name recorded in stats.
	label() string
	// matches reports whether this filter handles argv.
	matches(argv []string) bool
	// compress returns the reduced output, or an error when it refuses. argv
	// is the command as run, so a cut marker can name the exact command that
	// produced the full output.
	compress(raw string, argv []string) !string
}

// ExitAware is the optional Filter extension for compression that can use the
// command's exit code. Filters that do not implement it run through compress.
pub interface ExitAware {
	compress_exit(raw string, argv []string, exit_code int) !string
}

// all returns every registered filter, most specific first.
pub fn all() []Filter {
	mut fs := []Filter{}
	fs << vlang_filters()
	fs << git_filters()
	fs << cli_filters()
	fs << table_filters()
	fs << json_filters()
	fs << log_filters()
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

// wants reports whether any enabled filter handles argv.
pub fn wants(argv []string) bool {
	for f in enabled_filters() {
		if f.matches(argv) {
			return true
		}
	}
	return false
}

// command_text rebuilds argv as one command line for a cut marker, quoting the
// arguments a shell would otherwise split.
pub fn command_text(argv []string) string {
	mut parts := []string{}
	for arg in argv {
		parts << command_arg(arg)
	}
	return parts.join(' ')
}

// command_arg quotes one argument when it contains whitespace or quotes.
fn command_arg(arg string) string {
	if arg != '' && !arg.contains_any(' \t\r\n"\'') {
		return arg
	}
	return '"' + arg.replace('"', '\\"') + '"'
}
