module cmd

import json2
import os

// ClaudeHookSpecificOutput is the PreToolUse payload Claude Code reads.
struct ClaudeHookSpecificOutput {
	hook_event_name string               @[json: 'hookEventName']
	updated_input   map[string]json2.Any @[json: 'updatedInput']
}

// ClaudeHookOutput is the whole hook answer.
struct ClaudeHookOutput {
	hook_specific_output ClaudeHookSpecificOutput @[json: 'hookSpecificOutput']
}

// claude_settings_path returns the user-scope Claude Code settings file.
fn claude_settings_path() string {
	return os.join_path(os.home_dir(), '.claude', 'settings.json')
}

// claude_hook_answer turns one PreToolUse event into an updatedInput answer
// that rewrites the shell command. It returns '' when there is nothing to
// rewrite or the input is not a shape it understands, so the hook can never
// block a tool call.
fn claude_hook_answer(input string) string {
	root := json2.decode[json2.Any](input) or { return '' }
	req := root.as_map()
	event := (req['hook_event_name'] or { json2.Any('') }).str()
	if event != 'PreToolUse' {
		return ''
	}
	tool := (req['tool_name'] or { json2.Any('') }).str()
	if tool != 'Bash' && tool != 'PowerShell' {
		return ''
	}
	tool_input := (req['tool_input'] or { json2.Any(map[string]json2.Any{}) }).as_map()
	command := (tool_input['command'] or { json2.Any('') }).str()
	rewritten := rewrite_command(command) or { return '' }
	mut updated := map[string]json2.Any{}
	for key, value in tool_input {
		updated[key] = value
	}
	updated['command'] = json2.Any(rewritten)
	return json2.encode(ClaudeHookOutput{
		hook_specific_output: ClaudeHookSpecificOutput{
			hook_event_name: 'PreToolUse'
			updated_input:   updated
		}
	}, escape_unicode: true)
}

// hook_claude serves `vtok hook claude`: read one event from stdin and print
// the answer, or nothing.
pub fn hook_claude() !int {
	if os.is_atty(0) != 0 {
		eprintln('vtok hook claude: expects the hook event JSON on stdin')
		return 2
	}
	input := os.get_raw_stdin().bytestr()
	print(claude_hook_answer(input))
	return 0
}

// claude_hook_installed reports whether any PreToolUse handler already runs
// `vtok hook claude`, in shell form or exec form.
fn claude_hook_installed(groups []json2.Any) bool {
	for group in groups {
		handlers := (group.as_map()['hooks'] or { json2.Any([]json2.Any{}) }).as_array()
		for handler in handlers {
			h := handler.as_map()
			command := (h['command'] or { json2.Any('') }).str()
			if command.contains('vtok hook claude') {
				return true
			}
			if command == 'vtok' {
				args := (h['args'] or { json2.Any([]json2.Any{}) }).as_array()
				mut words := []string{}
				for arg in args {
					words << arg.str()
				}
				if 'hook' in words && 'claude' in words {
					return true
				}
			}
		}
	}
	return false
}

// claude_settings_merge adds the vtok PreToolUse hook to a settings document,
// preserving everything else and never adding it twice. It returns none when
// the document is not valid JSON or hooks has an unexpected shape.
pub fn claude_settings_merge(existing string) ?string {
	mut root := map[string]json2.Any{}
	if existing.trim_space() != '' {
		decoded := json2.decode[json2.Any](existing) or { return none }
		if decoded is map[string]json2.Any {
			root = decoded.as_map()
		} else {
			return none
		}
	}
	mut hooks := map[string]json2.Any{}
	if value := root['hooks'] {
		if value is map[string]json2.Any {
			hooks = value.clone()
		} else {
			return none
		}
	}
	mut pre := []json2.Any{}
	if value := hooks['PreToolUse'] {
		if value is []json2.Any {
			pre = value.clone()
		} else {
			return none
		}
	}
	if !claude_hook_installed(pre) {
		pre << json2.Any(map[string]json2.Any{
			'matcher': json2.Any('Bash|PowerShell')
			'hooks':   json2.Any([json2.Any(map[string]json2.Any{
				'type':    json2.Any('command')
				'command': json2.Any('vtok')
				'args':    json2.Any([json2.Any('hook'), json2.Any('claude')])
			})])
		})
	}
	hooks['PreToolUse'] = json2.Any(pre)
	root['hooks'] = json2.Any(hooks)
	return json2.encode(json2.Any(root), prettify: true)
}

// install_claude_hook writes the merged settings, or shows them with dry_run.
fn install_claude_hook(dry_run bool) !int {
	path := claude_settings_path()
	existing := os.read_file(path) or { '' }
	merged := claude_settings_merge(existing) or {
		eprintln('vtok init: ${path} is not valid JSON with the expected hooks shape; fix it first')
		return 1
	}
	if dry_run {
		println('would write ${path}:')
		println(merged)
		return 0
	}
	os.mkdir_all(os.dir(path))!
	os.write_file(path, merged)!
	println('vtok: wrote the Claude Code hook to ${path}')
	return 0
}
