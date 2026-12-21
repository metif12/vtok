module proxy

import json2

fn test_shape_for_path() {
	assert shape_for_path('/v1/chat/completions') or { panic('openai') } == .openai
	assert shape_for_path('/v1/messages') or { panic('anthropic') } == .anthropic
	if _ := shape_for_path('/v1/models') {
		assert false, 'an unknown path has no shape'
	}
}

fn big(tag string) string {
	return '${tag} ' + 'x'.repeat(600)
}

fn openai_body(old_content string, recent_content string) string {
	return json2.encode(json2.Any(map[string]json2.Any{
		'model':    json2.Any('m')
		'messages': json2.Any([
			json2.Any(map[string]json2.Any{
				'role':    json2.Any('user')
				'content': json2.Any('hello')
			}),
			json2.Any(map[string]json2.Any{
				'role':    json2.Any('tool')
				'content': json2.Any(old_content)
			}),
			json2.Any(map[string]json2.Any{
				'role':    json2.Any('tool')
				'content': json2.Any(recent_content)
			}),
		])
	}))
}

fn test_openai_plan_replaces_only_old_tool_results() {
	old := big('old')
	recent := big('recent')
	body := openai_body(old, recent)
	p := plan(body, .openai, 1) or { panic('plan') }
	assert p.contents == [old]
	assert p.body.contains(placeholder(0))
	assert p.body.contains('recent')
	assert !p.body.contains(old)
	assert p.body.len < body.len
}

fn test_apply_inserts_recall_pointers() {
	body := openai_body(big('old'), 'short')
	p := plan(body, .openai, 1) or { panic('plan') }
	got := apply(p, ['000007'])
	assert got.contains('vtok recall 000007')
	assert !got.contains(placeholder_prefix)
	// The rest of the conversation survives.
	decoded := json2.decode[json2.Any](got) or { panic('decode') }
	messages := decoded.as_map()['messages'].as_array()
	assert (messages[0].as_map()['content'] or { json2.Any('') }).str() == 'hello'
	assert (messages[2].as_map()['content'] or { json2.Any('') }).str() == 'short'
}

fn test_recent_window_protects_everything() {
	body := openai_body(big('old'), big('recent'))
	if _ := plan(body, .openai, 2) {
		assert false, 'nothing is old enough to replace'
	}
}

fn test_small_tool_results_are_left_alone() {
	body := openai_body('tiny', 'tiny2')
	if _ := plan(body, .openai, 1) {
		assert false, 'small results are not worth replacing'
	}
}

fn test_invalid_body_is_none() {
	if _ := plan('not json', .openai, 1) {
		assert false
	}
	if _ := plan('{"model":"m"}', .openai, 1) {
		assert false, 'a body without messages is left alone'
	}
}

fn test_anthropic_plan_replaces_tool_result_blocks() {
	old := big('old anthropic')
	body := json2.encode(json2.Any(map[string]json2.Any{
		'messages': json2.Any([
			json2.Any(map[string]json2.Any{
				'role':    json2.Any('user')
				'content': json2.Any([
					json2.Any(map[string]json2.Any{
						'type':        json2.Any('tool_result')
						'tool_use_id': json2.Any('t1')
						'content':     json2.Any(old)
					}),
					json2.Any(map[string]json2.Any{
						'type': json2.Any('text')
						'text': json2.Any('keep me')
					}),
				])
			}),
			json2.Any(map[string]json2.Any{
				'role':    json2.Any('assistant')
				'content': json2.Any('recent')
			}),
		])
	}))
	p := plan(body, .anthropic, 1) or { panic('plan') }
	assert p.contents == [old]
	got := apply(p, ['000009'])
	assert got.contains('vtok recall 000009')
	assert got.contains('keep me')
}

fn test_anthropic_text_parts_inside_tool_result() {
	old := big('part')
	body := json2.encode(json2.Any(map[string]json2.Any{
		'messages': json2.Any([
			json2.Any(map[string]json2.Any{
				'role':    json2.Any('user')
				'content': json2.Any([
					json2.Any(map[string]json2.Any{
						'type':        json2.Any('tool_result')
						'tool_use_id': json2.Any('t1')
						'content':     json2.Any([
							json2.Any(map[string]json2.Any{
								'type': json2.Any('text')
								'text': json2.Any(old)
							}),
						])
					}),
				])
			}),
			json2.Any(map[string]json2.Any{
				'role':    json2.Any('assistant')
				'content': json2.Any('recent')
			}),
		])
	}))
	p := plan(body, .anthropic, 1) or { panic('plan') }
	assert p.contents == [old]
	assert apply(p, ['000010']).contains('vtok recall 000010')
}
