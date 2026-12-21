module cache

import json2
import os
import stats
import time

// cache_prune_grace is how many seconds a fresh entry is immune from
// pruning, so another process cannot delete an entry while it is written.
const cache_prune_grace = i64(60)

// claim_attempts bounds how many id suffixes one store tries before giving up.
const claim_attempts = 1000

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

// Claim is one exclusively created id and its open metadata file.
struct Claim {
	id   string
	file os.File
}

// claim_id reserves an id by atomically creating its metadata file with
// O_CREAT|O_EXCL and returns the open handle. Because the create is atomic in
// the OS, no other thread or process can claim the same id, whatever its pid.
// A suffix is tried when the millisecond is already taken.
fn claim_id() ?Claim {
	base := '${time.now().unix_milli()}-${os.getpid()}'
	for n in 0 .. claim_attempts {
		id := if n == 0 { base } else { '${base}-${n}' }
		if f := os.open_file(meta_file(id), 'wx') {
			return Claim{
				id:   id
				file: f
			}
		}
	}
	return none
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
	claim := claim_id() or { return error('could not claim a cache id') }
	id := claim.id
	mut meta := claim.file
	meta_entry := Entry{
		id:   id
		cmd:  cmd
		ts:   time.now().unix()
		size: raw.len
	}
	// The metadata file is the claim, filled before the output is published:
	// a visible .txt always has metadata. The output goes through a temporary
	// name and a rename, so a concurrent reader sees either nothing or all of it.
	meta.writeln(json2.encode(meta_entry, escape_unicode: true)) or {
		meta.close()
		return error(err.msg())
	}
	meta.close()
	tmp := entry_file(id) + '.tmp'
	os.write_file(tmp, raw) or {
		os.rm(tmp) or {}
		return error(err.msg())
	}
	os.mv(tmp, entry_file(id))!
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
	return json2.decode[Entry](text.trim_space()) or { return none }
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

// prune removes the oldest entries until both limits hold, judged at the
// current time.
pub fn prune(max_entries int, max_bytes i64) {
	prune_entries(max_entries, max_bytes, time.now().unix())
}

// prune_entries removes the oldest entries until both limits hold. Entries
// modified within cache_prune_grace of now are never removed: another process
// may still be writing them. A failure to remove one entry stops the walk
// instead of looping forever.
fn prune_entries(max_entries int, max_bytes i64, now i64) {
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
		info := os.stat(entry_file(id)) or { continue }
		if now - info.mtime < cache_prune_grace {
			continue
		}
		os.rm(entry_file(id)) or { break }
		os.rm(meta_file(id)) or {}
		total -= sizes[id]
		remaining--
	}
	// Metadata left behind by an interrupted store is removed once it is old
	// enough that no writer can still be filling it.
	for name in os.ls(dir()) or { []string{} } {
		if !name.ends_with('.json') {
			continue
		}
		id := name[..name.len - 5]
		if os.exists(entry_file(id)) {
			continue
		}
		info := os.stat(os.join_path(dir(), name)) or { continue }
		if now - info.mtime < cache_prune_grace {
			continue
		}
		os.rm(os.join_path(dir(), name)) or {}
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
