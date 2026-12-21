module cmd

import os

fn history_fixture() string {
	return [
		'git status',
		'git status',
		'ls -la',
		': 1700000000:0;git diff HEAD',
		'#1700000001',
		'rm -rf build',
		'- cmd: cargo test',
		'  when: 1700000002',
		'',
		'git status',
	].join('\n') + '\n'
}

fn test_discover_command_forms() {
	assert discover_command(': 1700000000:0;ls -la') == 'ls -la'
	assert discover_command('#1700000001') == ''
	assert discover_command('- cmd: go test') == 'go test'
	assert discover_command('  when: 1700000002') == ''
	assert discover_command('   ') == ''
}

fn test_discover_scan_counts_and_rewrites() {
	items := discover_scan(history_fixture())
	mut by_command := map[string]Discovered{}
	for item in items {
		by_command[item.command] = item
	}
	assert by_command['git status'].count == 3
	assert by_command['git status'].vtok == 'vtok git status'
	assert by_command['git diff HEAD'].vtok == 'vtok git diff HEAD'
	assert by_command['cargo test'].vtok == 'vtok cargo test'
	assert by_command['ls -la'].vtok == 'vtok ls -la'
	assert by_command['rm -rf build'].vtok == ''
	assert items[0].command == 'git status'
}

fn test_discover_render() {
	items := discover_scan(history_fixture())
	text := discover_render(discover_select(items, false, 20))
	assert text.starts_with('discover: 6 commands shown, 6 compressible (100.0%)')
	assert text.contains('git status')
	assert !text.contains('rm -rf build')
	everything := discover_render(discover_select(items, true, 20))
	assert everything.contains('rm -rf build')
	// --top limits the selection for text and JSON alike.
	capped := discover_select(items, true, 1)
	assert capped.len == 1
	assert capped[0].command == 'git status'
}

fn test_discover_cmd_reads_a_file() {
	dir := os.join_path(os.vtmp_dir(), 'vtok_discover_cmd_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'history.txt')
	os.write_file(path, history_fixture()) or { panic(err) }
	assert discover_cmd(['--file', path, '--top', '1'])! == 0
	assert discover_cmd(['--file', os.join_path(dir, 'missing.txt')])! == 1
	assert discover_cmd(['--top', 'x'])! == 2
	assert discover_cmd(['--nope'])! == 2
}
