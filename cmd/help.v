module cmd

// help prints the command overview.
pub fn help() {
	println('vtok - V Token Killer: command output compressed for AI agents')
	println('')
	println('Usage:')
	println('  vtok <command> [args...]   run a command and compress its output')
	println('  vtok bypass <command>     run without filtering, still counted')
	println('  vtok recall [ID]          print a cached raw output (--list, --lines FROM:TO)')
	println('  vtok read <file>          print a file compactly (--full for every byte)')
	println('  vtok mcp                  serve MCP tools over stdin/stdout')
	println('  vtok session [--json]     show how often each filter applied')
	println('  vtok discover [--file P]  find compressible commands in shell history')
	println('  vtok config [--json]      show settings (--init writes the defaults)')
	println('  vtok completion <shell>   print bash, zsh, fish or PowerShell completion')
	println('  vtok benchmark [--json]   compression ratios of the golden corpus')
	println('  vtok --json <command>     run and print a JSON envelope')
	println('  vtok gain [options]       show what vtok saved')
	println('  vtok init [options]       install an agent hook')
	println('  vtok version              print the version')
	println('  vtok tools                list commands that work without the real tool')
	println('  vtok --builtin <tool>     force a builtin instead of the real executable')
	println('')
	println('Examples:')
	println('  vtok v test ./...')
	println('  vtok git status')
}
