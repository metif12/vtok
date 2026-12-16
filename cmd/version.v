module cmd

// embedded_vmod carries v.mod into the binary, so the reported version has a
// single source of truth.
const embedded_vmod = $embed_file('../v.mod')

// version prints the vtok version read from the embedded v.mod.
pub fn version(_ []string) !int {
	println('vtok ${version_number()}')
	return 0
}

// version_number extracts the version field from the embedded v.mod.
pub fn version_number() string {
	for line in embedded_vmod.to_string().split_into_lines() {
		trimmed := line.trim_space()
		if trimmed.starts_with('version:') {
			return trimmed.all_after(':').trim_space().trim("'")
		}
	}
	return 'unknown'
}
