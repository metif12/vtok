module cmd

import vtools

// tools_cmd lists the commands vtok can run even when the real executable is
// not installed.
pub fn tools_cmd(args []string) !int {
	for arg in args {
		if arg == '-h' || arg == '--help' {
			println('usage: vtok tools')
			println('')
			println('Lists the commands that work without the real executable.')
			return 0
		}
		eprintln("vtok tools: unknown option '${arg}'")
		return 2
	}
	println(vtools.tool_names().join(' '))
	return 0
}
