module cmd

import os

// opencode_plugin_ts is the OpenCode plugin vtok init installs.
const opencode_plugin_ts = $embed_file('../plugin/opencode/vtok.ts')

// init_hook installs an agent hook (the OpenCode plugin by default) or prints
// a rules snippet for agents that have no hook.
pub fn init_hook(args []string) !int {
	mut dry_run := false
	mut force := false
	mut rules := false
	mut claude := false
	for a in args {
		match a {
			'--opencode' {
				rules = false
				claude = false
			}
			'--claude' {
				claude = true
				rules = false
			}
			'--rules' { rules = true }
			'--dry-run' { dry_run = true }
			'--force' { force = true }
			else {
				eprintln('vtok init: unknown option ${a}')
				eprintln('usage: vtok init [--opencode|--claude|--rules] [--dry-run] [--force]')
				return 2
			}
		}
	}
	if rules {
		println(rules_snippet())
		return 0
	}
	if claude {
		return install_claude_hook(dry_run)!
	}
	path := opencode_plugin_path()
	content := opencode_plugin_ts.to_string()
	if os.exists(path) {
		existing := os.read_file(path) or { '' }
		if existing == content {
			println('vtok: OpenCode plugin already up to date at ${path}')
			return 0
		}
		if !force {
			eprintln('vtok: ${path} already exists and differs; re-run with --force to overwrite it')
			return 1
		}
	}
	if dry_run {
		println('would write ${path}:')
		println(content)
		return 0
	}
	os.mkdir_all(os.dir(path))!
	os.write_file(path, content)!
	println('vtok: wrote the OpenCode plugin to ${path}')
	println('Reload OpenCode to activate it (plugins reload on config change).')
	return 0
}

// opencode_plugin_path returns where the OpenCode plugin is installed.
// OPENCODE_CONFIG_DIR overrides the default ~/.config/opencode.
fn opencode_plugin_path() string {
	base := os.getenv('OPENCODE_CONFIG_DIR')
	if base != '' {
		return os.join_path(base, 'plugins', 'vtok.ts')
	}
	return os.join_path(os.home_dir(), '.config', 'opencode', 'plugins', 'vtok.ts')
}

// rules_snippet returns Markdown asking an agent to prefer vtok commands.
fn rules_snippet() string {
	return '## Prefer vtok for shell output\n' +
		'\n' +
		'When you run shell commands whose output you will read, prefer the vtok\n' +
		'form: it compresses noisy output before it reaches you.\n' +
		'\n' +
		'- `vtok v test ./...` instead of `v test ./...`\n' +
		'- `vtok v build .` and `vtok v check .` instead of the plain command\n' +
		'- `vtok git status`, `vtok git diff`, `vtok git log`\n' +
		'- `vtok ls`, `vtok grep <pattern> <path>`\n' +
		'\n' +
		'If vtok is not installed, run the plain command.\n'
}
