module cmd

import json2

// HookAnswer is what `vtok hook opencode` prints: the rewritten command, or
// nothing at all.
struct HookAnswer {
	command string
}

// hook_answer returns the JSON answer for one command: the rewritten command,
// or an empty object when vtok would leave it alone.
fn hook_answer(command string) string {
	rewritten := rewrite_command(command) or { return '{}' }
	return json2.encode(HookAnswer{
		command: rewritten
	}, escape_unicode: true)
}

// hook implements the agent hook subcommands. `vtok hook opencode <command>`
// and the agent-agnostic `vtok hook generic <command>` answer with JSON on
// stdout and always exit 0, so a broken vtok can never block a tool call.
pub fn hook(args []string) !int {
	if args.len > 0 && args[0] == 'claude' {
		return hook_claude()!
	}
	if args.len < 2 || (args[0] != 'opencode' && args[0] != 'generic') {
		eprintln('usage: vtok hook claude | vtok hook opencode|generic <command>')
		return 2
	}
	print(hook_answer(args[args.len - 1]))
	return 0
}
