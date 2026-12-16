module cmd

import json2

// HookAnswer is what `vtok hook opencode` prints: the rewritten command, or
// nothing at all.
struct HookAnswer {
	command string
}

// hook implements the agent hook subcommands. `vtok hook opencode <command>`
// answers with JSON on stdout and always exits 0, so a broken vtok can never
// block the agent's tool call.
pub fn hook(args []string) !int {
	if args.len < 2 || args[0] != 'opencode' {
		eprintln('usage: vtok hook opencode <command>')
		return 2
	}
	command := args[args.len - 1]
	rewritten := rewrite_command(command) or {
		print('{}')
		return 0
	}
	print(json2.encode(HookAnswer{
		command: rewritten
	}, escape_unicode: true))
	return 0
}
