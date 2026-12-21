module stats

import json2
import os
import time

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

// max_stats_bytes caps stats.jsonl before it rotates to a timestamped
// archive, so the file cannot grow without bound.
pub const max_stats_bytes = i64(10 * 1024 * 1024)

// max_stats_archives is how many rotated files are kept; older ones go.
pub const max_stats_archives = 3

// rotate_if_large moves path aside once it passes limit. The archive name is
// unique, so a rotation can never replace another archive, and a writer that
// still holds the old file keeps appending to an archive that load reads.
// A failure here never fails the command that was being recorded.
fn rotate_if_large(path string, limit i64) {
	info := os.stat(path) or { return }
	if info.size < limit {
		return
	}
	os.mv(path, '${path}.${time.now().unix()}') or {}
	prune_archives(path, max_stats_archives)
}

// stats_archives returns the rotated files of path, oldest first.
fn stats_archives(path string) []string {
	base := os.base(path)
	mut archives := []string{}
	for entry in os.ls(os.dir(path)) or { []string{} } {
		if entry.starts_with(base + '.') {
			archives << entry
		}
	}
	archives.sort()
	return archives
}

// prune_archives keeps only the newest `keep` rotated files of path.
fn prune_archives(path string, keep int) {
	archives := stats_archives(path)
	if archives.len <= keep {
		return
	}
	for i in 0 .. archives.len - keep {
		os.rm(os.join_path(os.dir(path), archives[i])) or {}
	}
}

// stats_files returns every record file, archives first and the live file
// last, so records read back in the order they were written.
pub fn stats_files() []string {
	mut files := []string{}
	dir := data_dir()
	for archive in stats_archives(stats_path()) {
		files << os.join_path(dir, archive)
	}
	files << stats_path()
	return files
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

// load reads every stored record from the archives and the live file,
// skipping unreadable lines.
pub fn load() []Record {
	mut records := []Record{}
	for path in stats_files() {
		content := os.read_file(path) or { continue }
		for line in content.split_into_lines() {
			if line.trim_space() == '' {
				continue
			}
			r := json2.decode[Record](line) or { continue }
			records << r
		}
	}
	return records
}
