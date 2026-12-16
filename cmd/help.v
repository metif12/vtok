module cmd

// help prints the command overview.
pub fn help() {
	println('vtok - V Token Killer: command output compressed for AI agents')
	println('')
	println('Usage:')
	println('  vtok <command> [args...]   run a command and compress its output')
	println('  vtok bypass <command>     run without filtering, still counted')
	println('  vtok gain [options]       show what vtok saved')
	println('  vtok init [options]       install an agent hook')
	println('  vtok version              print the version')
	println('')
	println('Examples:')
	println('  vtok v test ./...')
	println('  vtok git status')
}
