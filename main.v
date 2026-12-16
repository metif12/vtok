module main

import os
import cmd

fn main() {
	code := cmd.dispatch(os.args[1..]) or {
		eprintln('vtok: ${err.msg()}')
		2
	}
	exit(code)
}
