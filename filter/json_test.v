module filter

fn test_json_minifies_pretty_output() {
	raw := '[\n  1,\n  2,\n  3\n]\n'
	assert json_minify(raw) == '[1,2,3]\n'
}

fn test_json_nested_object() {
	raw := '{\n  "a": {\n    "b": 1\n  }\n}\n'
	assert json_minify(raw) == '{"a":{"b":1}}\n'
}

fn test_json_leaves_invalid_alone() {
	raw := 'not json at all\n'
	assert json_minify(raw) == raw
}

fn test_json_leaves_minified_alone() {
	raw := '[1,2,3]\n'
	assert json_minify(raw) == raw
}

fn test_json_raw_output_is_not_minified() {
	raw := '{"a": 1}\n'
	assert JsonFilter{}.compress(raw, ['jq', '.'])! == '{"a":1}\n'
	assert JsonFilter{}.compress(raw, ['jq', '-r', '.'])! == raw
	assert JsonFilter{}.compress(raw, ['jq', '-rc', '.'])! == raw
	assert JsonFilter{}.compress(raw, ['jq', '--raw-output', '.'])! == raw
}

fn test_json_matches_jq() {
	assert JsonFilter{}.matches(['jq', '.'])
	assert JsonFilter{}.matches(['C:\\bin\\jq.exe', '-c'])
	assert !JsonFilter{}.matches(['cat', 'x.json'])
}

fn test_json_registered() {
	mut labels := []string{}
	for f in all() {
		labels << f.label()
	}
	assert 'json' in labels
}
