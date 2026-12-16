module stats

import json2
import os

// Record is one finished command, as stored in stats.jsonl.
pub struct Record {
pub:
	ts     i64
	cmd    string
	filter string
	raw    int
	out    int
	exit   int
}

// data_dir returns where vtok keeps its state. VTOK_DATA_DIR overrides it.
pub fn data_dir() string {
	override := os.getenv('VTOK_DATA_DIR')
	if override != '' {
		return override
	}
	$if windows {
		base := os.getenv('LOCALAPPDATA')
		if base != '' {
			return os.join_path(base, 'vtok')
		}
	}
	return os.join_path(os.home_dir(), '.vtok')
}

// stats_path returns the JSONL file holding every record.
pub fn stats_path() string {
	return os.join_path(data_dir(), 'stats.jsonl')
}

// record appends one record. A failure here never changes the command's result.
pub fn record(r Record) ! {
	os.mkdir_all(data_dir())!
	mut f := os.open_append(stats_path())!
	defer {
		f.close()
	}
	f.writeln(json2.encode(r, escape_unicode: true, time_as_unix: true))!
}

// load reads every stored record, skipping unreadable lines.
pub fn load() []Record {
	content := os.read_file(stats_path()) or { return []Record{} }
	mut records := []Record{}
	for line in content.split_into_lines() {
		if line.trim_space() == '' {
			continue
		}
		r := json2.decode[Record](line) or { continue }
		records << r
	}
	return records
}
