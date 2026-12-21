module cmd

import cache
import os

// mcp_test_data_dir points stats and the cache at a fresh temp directory.
// Every test in this file sets its own, so no restore is needed.
fn mcp_test_data_dir(name string) string {
	dir := os.join_path(os.vtmp_dir(), 'vtok_mcp_${name}_${os.getpid()}')
	os.rmdir_all(dir) or {}
	os.mkdir_all(dir) or { panic(err) }
	os.setenv('VTOK_DATA_DIR', dir, true)
	return dir
}

fn test_mcp_initialize() {
	got := mcp_handle('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}')
	// The server always answers with the revision it implements.
	assert got.contains('"protocolVersion":"2024-11-05"')
	assert got.contains('"tools"')
	assert got.contains('"resources"')
	assert got.contains('"prompts"')
	assert got.contains('"name":"vtok"')
	assert got.contains('"id":1')
}

fn test_mcp_notification_has_no_response() {
	assert mcp_handle('{"jsonrpc":"2.0","method":"notifications/initialized"}') == ''
	// Any message without an id is a notification, even a known method.
	assert mcp_handle('{"jsonrpc":"2.0","method":"ping"}') == ''
	assert mcp_handle('{"jsonrpc":"2.0","method":"tools/list"}') == ''
}

fn test_mcp_response_is_never_answered() {
	assert mcp_handle('{"jsonrpc":"2.0","id":1,"result":{}}') == ''
	assert mcp_handle('{"jsonrpc":"2.0","id":1,"error":{"code":-32601,"message":"x"}}') == ''
}

fn test_mcp_invalid_request() {
	got := mcp_handle('{"jsonrpc":"2.0","id":7}')
	assert got.contains('-32600')
	assert got.contains('Invalid Request')
	scalar := mcp_handle('"just a string"')
	assert scalar.contains('-32600')
}

fn test_mcp_tools_list() {
	got := mcp_handle('{"jsonrpc":"2.0","id":2,"method":"tools/list"}')
	for name in ['run_command', 'recall', 'read', 'stats'] {
		assert got.contains('"${name}"')
	}
	assert got.contains('"inputSchema"')
}

fn test_mcp_unknown_method() {
	got := mcp_handle('{"jsonrpc":"2.0","id":3,"method":"nope"}')
	assert got.contains('-32601')
	assert got.contains('Method not found')
}

fn test_mcp_parse_error() {
	got := mcp_handle('not json')
	assert got.contains('-32700')
	assert got.contains('Parse error')
}

fn test_mcp_ping() {
	got := mcp_handle('{"jsonrpc":"2.0","id":4,"method":"ping"}')
	assert got.contains('"result":{}')
}

fn test_mcp_stats_tool() {
	dir := mcp_test_data_dir('stats')
	defer {
		os.rmdir_all(dir) or {}
	}
	got := mcp_handle('{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"stats","arguments":{}}}')
	assert got.contains('records:')
	assert got.contains('"isError":false')
}

fn test_mcp_recall_tool_on_empty_cache() {
	dir := mcp_test_data_dir('recall')
	defer {
		os.rmdir_all(dir) or {}
	}
	got := mcp_handle('{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"recall","arguments":{"list":true}}}')
	assert got.contains('no cached output')
	assert got.contains('"isError":false')
}

fn test_mcp_run_command_tool() {
	dir := mcp_test_data_dir('run')
	defer {
		os.rmdir_all(dir) or {}
	}
	$if windows {
		got := mcp_handle('{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"run_command","arguments":{"command":["cmd","/c","echo hi"]}}}')
		assert got.contains('hi')
		assert got.contains('"isError":false')
	} $else {
		got := mcp_handle('{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"run_command","arguments":{"command":["sh","-c","echo hi"]}}}')
		assert got.contains('hi')
		assert got.contains('"isError":false')
	}
}

fn test_mcp_run_command_reports_failures_and_json() {
	dir := mcp_test_data_dir('run_fail')
	defer {
		os.rmdir_all(dir) or {}
	}
	$if windows {
		failed := mcp_handle('{"jsonrpc":"2.0","id":20,"method":"tools/call","params":{"name":"run_command","arguments":{"command":["cmd","/c","exit 3"]}}}')
		assert failed.contains('"isError":true')
		env := mcp_handle('{"jsonrpc":"2.0","id":21,"method":"tools/call","params":{"name":"run_command","arguments":{"command":["cmd","/c","echo hi"],"json":true}}}')
		assert env.contains('saved')
	} $else {
		failed := mcp_handle('{"jsonrpc":"2.0","id":20,"method":"tools/call","params":{"name":"run_command","arguments":{"command":["sh","-c","exit 3"]}}}')
		assert failed.contains('"isError":true')
		env := mcp_handle('{"jsonrpc":"2.0","id":21,"method":"tools/call","params":{"name":"run_command","arguments":{"command":["sh","-c","echo hi"],"json":true}}}')
		assert env.contains('saved')
	}
}

fn test_mcp_run_command_accepts_a_string() {
	dir := mcp_test_data_dir('run_string')
	defer {
		os.rmdir_all(dir) or {}
	}
	$if !windows {
		got := mcp_handle('{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"run_command","arguments":{"command":"echo hi"}}}')
		assert got.contains('hi')
	}
}

fn test_mcp_read_tool() {
	dir := mcp_test_data_dir('read')
	defer {
		os.rmdir_all(dir) or {}
	}
	path := os.join_path(dir, 'a.txt')
	os.write_file(path, 'hello\nworld\n') or { panic(err) }
	escaped := path.replace('\\', '\\\\')
	got := mcp_handle('{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"read","arguments":{"path":"${escaped}","lines":"1:1"}}}')
	assert got.contains('hello')
	assert !got.contains('world')
}

fn test_mcp_read_tool_requires_a_path() {
	got := mcp_handle('{"jsonrpc":"2.0","id":10,"method":"tools/call","params":{"name":"read","arguments":{}}}')
	assert got.contains('path is required')
	assert got.contains('"isError":true')
}

fn test_mcp_resources_list_and_read() {
	dir := mcp_test_data_dir('resources')
	defer {
		os.rmdir_all(dir) or {}
	}
	id := cache.store('raw text\n', 'ls -la') or { panic(err) }
	list := mcp_handle('{"jsonrpc":"2.0","id":12,"method":"resources/list"}')
	assert list.contains('vtok://recall/${id}')
	assert list.contains('ls -la')
	read := mcp_handle('{"jsonrpc":"2.0","id":13,"method":"resources/read","params":{"uri":"vtok://recall/${id}"}}')
	assert read.contains('raw text')
	missing := mcp_handle('{"jsonrpc":"2.0","id":14,"method":"resources/read","params":{"uri":"vtok://recall/999999"}}')
	assert missing.contains('-32602')
}

fn test_mcp_prompts() {
	list := mcp_handle('{"jsonrpc":"2.0","id":15,"method":"prompts/list"}')
	assert list.contains('compress-command')
	got := mcp_handle('{"jsonrpc":"2.0","id":16,"method":"prompts/get","params":{"name":"compress-command","arguments":{"command":"git status"}}}')
	assert got.contains('git status')
	assert got.contains('"role":"user"')
	missing := mcp_handle('{"jsonrpc":"2.0","id":17,"method":"prompts/get","params":{"name":"nope"}}')
	assert missing.contains('-32602')
}

fn test_mcp_unknown_tool() {
	got := mcp_handle('{"jsonrpc":"2.0","id":11,"method":"tools/call","params":{"name":"nope","arguments":{}}}')
	assert got.contains('unknown tool')
	assert got.contains('"isError":true')
}
