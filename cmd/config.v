module cmd

import config
import json2
import os

// config_cmd shows the effective config, or writes the defaults with --init.
pub fn config_cmd(args []string) !int {
	mut init := false
	mut as_json := false
	for arg in args {
		match arg {
			'--init' {
				init = true
			}
			'--json' {
				as_json = true
			}
			'-h', '--help' {
				config_help()
				return 0
			}
			else {
				eprintln("vtok config: unknown option '${arg}'")
				return 2
			}
		}
	}
	cfg := config.load().normalized()
	if init {
		if os.exists(config.path()) {
			println('vtok: config already exists at ${config.path()}')
		} else {
			config.save(cfg)!
			println('vtok: wrote ${config.path()}')
		}
		return 0
	}
	if as_json {
		println(json2.encode(cfg))
		return 0
	}
	println('config: ${config.path()}')
	println(json2.encode(cfg))
	return 0
}

fn config_help() {
	println('usage: vtok config [--json|--init]')
	println('')
	println('Shows the effective settings. --init writes the defaults to')
	println('config.json in the vtok data directory.')
}
