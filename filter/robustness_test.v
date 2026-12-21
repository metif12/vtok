module filter

// robustness_inputs returns adversarial inputs: empty, binary, invalid UTF-8,
// ANSI noise, malformed structured output and very large text.
fn robustness_inputs() []string {
	mut many := []string{}
	for i in 0 .. 5000 {
		many << 'line ${i} some ordinary log text with numbers ${i * 7}'
	}
	invalid_utf8 := [u8(0xff), u8(0xfe), u8(0x41), u8(0xc3)].bytestr()
	return [
		'',
		'\n',
		'\r\n\r\n',
		'\x00binary\x00payload\x00',
		'no newline at all',
		invalid_utf8,
		'\x1b[31mred\x1b[0m\n\x1b]0;title\x07progress\r100%\n',
		'commit 0123456789abcdef\nAuthor: X\n\n    subject\n\ndiff --git a b\n@@ -1 +1 @@\n-old\n+new\n',
		'total 4\ndrwxr-xr-x 2 u g 0 Jan 1 00:00 dir\n-rw-r--r-- 1 u g 3 Jan 1 00:00 a.txt\n',
		'filter:\nfilter.v\nfs.v\n\nfilter/sub:\nx.txt\n',
		'a very long line ' + 'x'.repeat(200000),
		many.join('\n'),
		'{"a":1}',
		'[1,2,',
		'{"a": {"b": [1, 2, {"c": "d"}]}}\n',
		'--- FAIL: TestX (0.00s)\n    x_test.go:10: boom\nerror: something\nwarning: else\n',
	]
}

// robustness_argvs covers every filter family, plus one vtok has no filter for.
fn robustness_argvs() [][]string {
	return [
		['ls'],
		['dir'],
		['git', 'status'],
		['git', 'diff'],
		['git', 'log'],
		['git', 'show'],
		['git', 'branch'],
		['grep', 'x'],
		['rg', 'x'],
		['cat'],
		['head'],
		['tail'],
		['cargo', 'test'],
		['cargo', 'build'],
		['cargo', 'clippy'],
		['npm', 'install'],
		['docker', 'ps'],
		['kubectl', 'get', 'pods'],
		['gh', 'pr', 'list'],
		['ps'],
		['journalctl'],
		['docker', 'logs', 'x'],
		['jq', '.'],
		['v', 'test'],
		['v', 'build'],
		['v', 'vet'],
		['v', 'fmt', '-verify'],
		['rm', '-rf', 'x'],
	]
}

fn test_filters_never_panic_or_grow_on_adversarial_input() {
	for argv in robustness_argvs() {
		for raw in robustness_inputs() {
			c := compress_with(all(), argv, raw)
			assert c.text.len <= raw.len, '${argv} grew ${raw.len} -> ${c.text.len}'
			if raw != '' {
				assert c.text != '', '${argv} erased non-empty output'
			}
			again := compress_with(all(), argv, raw)
			assert again.text == c.text, '${argv} is not deterministic'
			assert again.label == c.label
		}
	}
}

fn test_generic_never_panics_on_adversarial_input() {
	for raw in robustness_inputs() {
		got := compress_generic(raw, 'cmd')
		assert got.len <= raw.len
		assert compress_generic(raw, 'cmd') == got
	}
}
