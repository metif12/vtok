module cmd

// dispatch routes the command line and returns the process exit code.
pub fn dispatch(args []string) !int {
	if args.len == 0 {
		help()
		return 0
	}
	match args[0] {
		'gain' { return gain(args[1..])! }
		'init' { return init_hook(args[1..])! }
		'rewrite' { return rewrite(args[1..])! }
		'hook' { return hook(args[1..])! }
		'version', '--version' { return version(args[1..])! }
		'tools' { return tools_cmd(args[1..])! }
		'--builtin' { return tool_cmd(args[1..])! }
		'bypass' { return run_command(args[1..], true)! }
		'help', '--help', '-h' {
			help()
			return 0
		}
		else { return run_command(args, false)! }
	}
}
