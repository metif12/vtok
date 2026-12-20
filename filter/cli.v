module filter

// CliKind selects the heuristic family shared by common non-V toolchains.
enum CliKind {
	test
	build
	lint
	install
}

// Caps for the shared CLI heuristic.
const cli_neutral_head = 6
const cli_neutral_tail = 6
const cli_signal_cap = 120
const cli_line_max = 300

// cli_filters returns the shared heuristic filters, most specific first.
fn cli_filters() []Filter {
	mut fs := []Filter{}
	fs << CliFilter{ kind: .test, name: 'tests' }
	fs << CliFilter{ kind: .lint, name: 'lint' }
	fs << CliFilter{ kind: .build, name: 'build' }
	fs << CliFilter{ kind: .install, name: 'install' }
	return fs
}

// CliFilter compresses one family of common toolchain output with shared,
// failure-first heuristics instead of a parser per tool.
pub struct CliFilter {
	kind CliKind
	name string
}

// label returns the short filter name recorded in stats.
pub fn (f CliFilter) label() string {
	return f.name
}

// matches reports whether argv belongs to this filter's command family.
pub fn (f CliFilter) matches(argv []string) bool {
	name := command_name(argv)
	sub := cli_sub(argv)
	match f.kind {
		.test { return cli_matches_test(name, sub, argv) }
		.build { return cli_matches_build(name, sub, argv) }
		.lint { return cli_matches_lint(name, sub, argv) }
		.install { return cli_matches_install(name, sub, argv) }
	}
}

// compress keeps failure and summary lines, drops progress noise and windows
// the neutral middle.
pub fn (f CliFilter) compress(raw string, argv []string) !string {
	return cli_compress(raw, f.kind, command_text(argv), false)
}

// compress_exit keeps twice the neutral context when the command failed, so a
// nonzero exit does not hide the lines around the failure.
pub fn (f CliFilter) compress_exit(raw string, argv []string, exit_code int) !string {
	return cli_compress(raw, f.kind, command_text(argv), exit_code != 0)
}

// cli_sub returns the first non-flag argument after argv[0].
fn cli_sub(argv []string) string {
	for i in 1 .. argv.len {
		if !argv[i].starts_with('-') {
			return argv[i]
		}
	}
	return ''
}

// cli_has_word reports whether word appears after argv[0].
fn cli_has_word(argv []string, word string) bool {
	for i in 1 .. argv.len {
		if argv[i] == word {
			return true
		}
	}
	return false
}

fn cli_matches_test(name string, sub string, argv []string) bool {
	if name in ['pytest', 'py.test', 'jest', 'vitest', 'mocha', 'phpunit', 'ctest', 'rspec', 'minitest'] {
		return true
	}
	if name in ['bun', 'deno'] {
		return sub == 'test'
	}
	if name == 'npx' {
		return sub in ['jest', 'vitest', 'mocha', 'pytest']
	}
	if name in ['npm', 'yarn', 'pnpm'] {
		return sub == 'test' || (sub == 'run' && cli_has_word(argv, 'test'))
	}
	if name in ['cargo', 'go', 'dotnet', 'gradle', 'gradlew', 'mvn', 'mvnw'] {
		return sub == 'test'
	}
	if name == 'zig' {
		return sub == 'test' || (sub == 'build' && cli_has_word(argv, 'test'))
	}
	if name in ['swift', 'mix', 'stack', 'cabal', 'dune', 'bazel', 'bazelisk'] {
		return sub == 'test'
	}
	if name == 'make' {
		return sub == 'test' || sub == 'check'
	}
	if name == 'xcodebuild' {
		return cli_has_word(argv, 'test')
	}
	return false
}

fn cli_matches_build(name string, sub string, argv []string) bool {
	if name in ['tsc', 'msbuild', 'xcodebuild'] {
		return true
	}
	if name == 'cmake' {
		return cli_has_word(argv, '--build')
	}
	if name in ['cargo', 'go', 'dotnet', 'zig'] {
		return sub == 'build'
	}
	if name in ['gradle', 'gradlew', 'mvn', 'mvnw'] {
		return sub in ['build', 'package', 'assemble', 'compile']
	}
	if name in ['npm', 'yarn', 'pnpm'] {
		return sub == 'build' || (sub == 'run' && cli_has_word(argv, 'build'))
	}
	if name in ['make', 'ninja', 'bazel', 'bazelisk'] {
		return sub == '' || sub == 'build'
	}
	if name == 'swift' {
		return sub == 'build'
	}
	if name == 'mix' {
		return sub == 'compile'
	}
	return false
}

fn cli_matches_lint(name string, sub string, argv []string) bool {
	if name in ['eslint', 'ruff', 'mypy', 'pylint', 'golangci-lint', 'staticcheck', 'shellcheck',
		'stylelint', 'rubocop', 'black', 'isort', 'prettier', 'gofmt', 'shfmt', 'ktlint', 'swiftlint'] {
		return true
	}
	if name == 'cargo' {
		return sub == 'clippy'
	}
	if name == 'go' {
		return sub == 'vet'
	}
	if name in ['npm', 'yarn', 'pnpm'] {
		return sub == 'lint' || (sub == 'run' && cli_has_word(argv, 'lint'))
	}
	if name in ['gradle', 'gradlew'] {
		return sub == 'check'
	}
	return false
}

fn cli_matches_install(name string, sub string, argv []string) bool {
	if name in ['npm', 'yarn', 'pnpm'] {
		return sub in ['install', 'i', 'add', 'ci']
	}
	if name in ['pip', 'pip3'] {
		return sub == 'install'
	}
	if name in ['cargo', 'go', 'dotnet', 'winget', 'choco', 'scoop'] {
		return sub in ['install', 'restore', 'get', 'add']
	}
	if name in ['apt', 'apt-get', 'brew', 'dnf', 'pacman', 'zypper'] {
		return sub == 'install'
	}
	if name == 'bun' {
		return sub in ['install', 'add']
	}
	if name == 'uv' {
		return cli_has_word(argv, 'install') || sub == 'sync'
	}
	if name in ['poetry', 'conda', 'nuget', 'gem', 'composer'] {
		return sub in ['install', 'add', 'require', 'sync']
	}
	return false
}

// CliLineClass is what the heuristic decided about one output line.
enum CliLineClass {
	neutral
	signal
	noise
}

fn cli_classify(line string, kind CliKind) CliLineClass {
	trimmed := line.trim_space()
	if trimmed == '' {
		return .noise
	}
	lower := trimmed.to_lower()
	if cli_is_noise(lower, kind) {
		return .noise
	}
	if cli_is_signal(lower, kind) {
		return .signal
	}
	return .neutral
}

fn cli_is_noise(lower string, kind CliKind) bool {
	if lower.starts_with('compiling ') || lower.starts_with('checking ')
		|| lower.starts_with('building ') || lower.starts_with('fetching ')
		|| lower.starts_with('updating ') || lower.starts_with('locking ')
		|| lower.starts_with('adding ') || lower.starts_with('downloading ')
		|| lower.starts_with('downloaded ') || lower.starts_with('preparing ')
		|| lower.starts_with('installing ') || lower.starts_with('finished ')
		|| lower.starts_with('npm warn') || lower.starts_with('npm http') {
		return true
	}
	if lower.trim_left(' -=-.·') == '' {
		return true
	}
	if lower.starts_with('[') && lower.contains('%]') {
		return true
	}
	match kind {
		.test {
			if lower.starts_with('=== run ') || lower.starts_with('=== pause')
				|| lower.starts_with('=== cont') {
				return true
			}
			if lower.starts_with('running ') && (lower.ends_with(' tests') || lower.ends_with(' test')) {
				return true
			}
			if lower.starts_with('collecting ') || lower.starts_with('collected ') {
				return true
			}
			if lower.starts_with('test ') && lower.ends_with(' ok') {
				return true
			}
			if lower.starts_with('ok ') || lower.starts_with('pass ') || lower == 'pass'
				|| lower.starts_with('pass:') || lower.starts_with('passing:') {
				return true
			}
			if lower.starts_with('✓') || lower.starts_with('√') {
				return true
			}
			if lower.starts_with('file ') || lower.starts_with('time: ')
				|| lower.starts_with('ran all test suites') {
				return true
			}
			if lower.starts_with('tests: ') && !lower.contains('failed') {
				return true
			}
		}
		.build {
			if lower.starts_with('make: nothing to be done') {
				return true
			}
		}
		.lint {}
		.install {
			if lower.starts_with('collecting ') || lower.starts_with('using cached ')
				|| lower.starts_with('requirement already satisfied') {
				return true
			}
		}
	}
	return false
}

fn cli_is_signal(lower string, kind CliKind) bool {
	if lower.contains('error') || lower.contains('failed') || lower.contains('failure')
		|| lower.contains('panic') || lower.contains('assert') || lower.contains('traceback')
		|| lower.contains('fatal') || lower.contains('warning') || lower.contains('✗')
		|| lower.contains('×') || lower.contains('✘') || lower.starts_with('●') {
		return true
	}
	if lower.contains('expected') || lower.contains('actual') {
		return true
	}
	if lower.starts_with('e   ') {
		return true
	}
	match kind {
		.test {
			if lower.starts_with('--- fail') {
				return true
			}
			if lower.contains('passed') && (lower.contains('failed') || lower.contains('skipped')) {
				return true
			}
			if lower.starts_with('test result:') {
				return true
			}
			if lower.contains(' passed') && lower.contains(' in ') {
				return true
			}
		}
		.build {
			if lower.contains('undefined reference') || lower.contains('cannot ') {
				return true
			}
		}
		.lint {
			if lower.contains(': line ') {
				return true
			}
		}
		.install {
			if lower.contains('successfully installed') || lower.starts_with('added ')
				|| lower.starts_with('audited ') || lower.contains('vulnerabilities') {
				return true
			}
		}
	}
	return false
}

fn cli_compress(raw string, kind CliKind, cmd string, failed bool) string {
	lines := raw.split_into_lines()
	if lines.len == 0 {
		return raw
	}
	mut classes := []CliLineClass{cap: lines.len}
	mut signals := 0
	mut noises := 0
	for line in lines {
		cls := cli_classify(line, kind)
		if cls == .signal {
			signals++
		} else if cls == .noise {
			noises++
		}
		classes << cls
	}
	if signals == 0 && noises == 0 {
		return raw
	}
	mut neutral := []int{}
	for i, cls in classes {
		if cls == .neutral {
			neutral << i
		}
	}
	mut keep := []bool{len: lines.len}
	mut hidden := noises
	mut kept_signals := 0
	for i, cls in classes {
		if cls != .signal {
			continue
		}
		if kept_signals >= cli_signal_cap {
			hidden++
			continue
		}
		keep[i] = true
		kept_signals++
	}
	head_keep := if failed { cli_neutral_head * 2 } else { cli_neutral_head }
	tail_keep := if failed { cli_neutral_tail * 2 } else { cli_neutral_tail }
	for j, idx in neutral {
		if j < head_keep || j >= neutral.len - tail_keep {
			keep[idx] = true
		} else {
			hidden++
		}
	}
	if hidden == 0 {
		return raw
	}
	mut out := []string{}
	for i, line in lines {
		if keep[i] {
			cut, _ := fs_cut_line(line, cli_line_max)
			out << cut
		}
	}
	noun := if hidden == 1 { 'line' } else { 'lines' }
	out << '[vtok] ${hidden} ${noun} hidden; vtok bypass ${cmd} for full output'
	result := out.join('\n')
	if result.len >= raw.len {
		return raw
	}
	return result
}
