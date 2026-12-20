module cache

import json2
import os
import stats
import time

// Defaults for the bounded raw-output cache. Entries are pruned oldest first
// once either limit is exceeded.
pub const default_max_entries = 100
pub const default_max_bytes = i64(64 * 1024 * 1024)

// Entry is the metadata stored beside one cached output.
pub struct Entry {
pub:
	id   string
	cmd  string
	ts   i64
	size int
}

// dir returns the directory holding cached outputs.
pub fn dir() string {
	return os.join_path(stats.data_dir(), 'outputs')
}

// normalize maps a user supplied id to its canonical form. A plain number is
// a legacy id, zero padded to six digits; a time-pid id is kept as written.
// Anything else gives ''.
pub fn normalize(id string) string {
	text := id.trim_space()
	if text == '' {
		return ''
	}
	if text.bytes().all(it >= `0` && it <= `9`) {
		number := text.trim_left('0')
		digits := if number == '' { '0' } else { number }
		if digits.len >= 6 {
			return digits
		}
		return '0'.repeat(6 - digits.len) + digits
	}
	parts := text.split('-')
	if parts.len < 2 {
		return ''
	}
	for part in parts {
		if part == '' || !part.bytes().all(it >= `0` && it <= `9`) {
			return ''
		}
	}
	return text
}

// new_id returns an id no other running vtok can pick: millisecond time plus
// the process id, with a counter suffix when this process already used that
// pair. Two concurrent runs therefore cannot overwrite each other.
fn new_id() string {
	base := '${time.now().unix_milli()}-${os.getpid()}'
	mut id := base
	mut n := 1
	for os.exists(entry_file(id)) {
		id = '${base}-${n}'
		n++
	}
	return id
}

fn entry_file(id string) string {
	return os.join_path(dir(), '${id}.txt')
}

fn meta_file(id string) string {
	return os.join_path(dir(), '${id}.json')
}

// ids returns every cached id, oldest first: legacy numeric ids before the
// time-pid ones, each group in its natural order.
pub fn ids() []string {
	entries := os.ls(dir()) or { return []string{} }
	mut out := []string{}
	for entry in entries {
		if !entry.ends_with('.txt') {
			continue
		}
		id := entry[..entry.len - 4]
		if normalize(id) == id {
			out << id
		}
	}
	out.sort_with_compare(fn (a &string, b &string) int {
		a_new := a.contains('-')
		b_new := b.contains('-')
		if a_new != b_new {
			return if a_new { 1 } else { -1 }
		}
		return a.compare(b)
	})
	return out
}

// store caches one raw output and returns its id, or '' when there is nothing
// to store. It prunes with the default limits.
pub fn store(raw string, cmd string) !string {
	return store_with(raw, cmd, default_max_entries, default_max_bytes)
}

// store_with caches one raw output, pruning to the given limits.
pub fn store_with(raw string, cmd string, max_entries int, max_bytes i64) !string {
	if raw == '' {
		return ''
	}
	os.mkdir_all(dir())!
	id := new_id()
	os.write_file(entry_file(id), raw)!
	meta := Entry{
		id:   id
		cmd:  cmd
		ts:   time.now().unix()
		size: raw.len
	}
	os.write_file(meta_file(id), json2.encode(meta, escape_unicode: true))!
	prune(max_entries, max_bytes)
	return id
}

// read returns one cached output by id, accepting any id form normalize knows.
pub fn read(id string) ?string {
	key := normalize(id)
	if key == '' {
		return none
	}
	return os.read_file(entry_file(key)) or { return none }
}

// entry returns the metadata of one cached output.
pub fn entry(id string) ?Entry {
	key := normalize(id)
	if key == '' {
		return none
	}
	text := os.read_file(meta_file(key)) or { return none }
	return json2.decode[Entry](text) or { return none }
}

// list returns the metadata of every cached entry, oldest first.
pub fn list() []Entry {
	mut out := []Entry{}
	for id in ids() {
		if e := entry(id) {
			out << e
		}
	}
	return out
}

// latest returns the newest cached output.
pub fn latest() ?string {
	all := ids()
	if all.len == 0 {
		return none
	}
	return read(all[all.len - 1])
}

// latest_id returns the newest cached id.
pub fn latest_id() ?string {
	all := ids()
	if all.len == 0 {
		return none
	}
	return all[all.len - 1]
}

// file_size returns path's size, or 0 when it cannot be read.
fn file_size(path string) i64 {
	info := os.stat(path) or { return 0 }
	return info.size
}

// prune removes the oldest entries until both limits hold. A failure to
// remove one entry stops the walk instead of looping forever.
pub fn prune(max_entries int, max_bytes i64) {
	all := ids()
	mut sizes := map[string]i64{}
	mut total := i64(0)
	for id in all {
		size := file_size(entry_file(id))
		sizes[id] = size
		total += size
	}
	mut remaining := all.len
	for id in all {
		// The newest entry always survives, so `vtok recall` keeps working
		// even when one output alone exceeds the byte budget.
		if remaining <= 1 || (remaining <= max_entries && total <= max_bytes) {
			break
		}
		os.rm(entry_file(id)) or { break }
		os.rm(meta_file(id)) or {}
		total -= sizes[id]
		remaining--
	}
}

// slice_lines returns the 1-based inclusive line range from text. An empty
// bound means "from the start" or "to the end"; out-of-range bounds clamp.
pub fn slice_lines(text string, from int, to int) string {
	lines := text.split_into_lines()
	if lines.len == 0 {
		return ''
	}
	lo := if from < 1 { 1 } else { from }
	hi := if to < 1 || to > lines.len { lines.len } else { to }
	if lo > lines.len || hi < lo {
		return ''
	}
	mut out := lines[lo - 1..hi].join('\n')
	if text.ends_with('\n') && hi == lines.len {
		out += '\n'
	}
	return out
}
