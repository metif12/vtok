module cmd

import filter
import vtools

// tool_cmd runs a builtin tool directly, even when a real executable with the
// same name exists, and applies the same output filter the wrapper would.
pub fn tool_cmd(args []string) !int {
	if args.len == 0 {
		eprintln('usage: vtok --builtin <tool> [args...]')
		eprintln('builtins: ' + vtools.tool_names().join(' '))
		return 2
	}
	name := args[0]
	tool := vtools.find_tool(name) or {
		eprintln('vtok: no builtin named ${name}')
		eprintln('builtins: ' + vtools.tool_names().join(' '))
		return 2
	}
	r := tool(args[1..])
	mut argv := [name]
	argv << args[1..]
	c := filter.compress(argv, r.output)
	print(c.text)
	return r.exit_code
}
