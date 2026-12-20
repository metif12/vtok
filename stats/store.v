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
	cwd    string
}

// max_stats_bytes caps stats.jsonl before it rotates to stats.jsonl.1, so the
// file cannot grow without bound.
pub const max_stats_bytes = i64(10 * 1024 * 1024)

// rotate_if_large moves path aside once it passes limit, keeping one previous
// file. A failure here never fails the command that was being recorded.
fn rotate_if_large(path string, limit i64) {
	info := os.stat(path) or { return }
	if info.size < limit {
		return
	}
	os.mv(path, path + '.1') or {}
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
	rotate_if_large(stats_path(), max_stats_bytes)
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
