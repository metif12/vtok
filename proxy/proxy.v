module proxy

import json2

// ApiShape selects how conversation messages are nested in a request body.
pub enum ApiShape {
	openai
	anthropic
}

// min_tool_bytes is the size below which a tool result is left alone: small
// results are cheap and often still needed.
pub const min_tool_bytes = 400

// placeholder_prefix marks one replaced value inside the re-encoded body. It
// carries no NUL or quote, so JSON encoding leaves it readable.
const placeholder_prefix = 'VTOK-REPLACED-'

// Plan is one prepared rewrite: the body with placeholders, and the original
// contents the caller must cache first.
pub struct Plan {
pub:
	body     string
	contents []string
}

// shape_for_path maps an API path to its request shape.
pub fn shape_for_path(path string) ?ApiShape {
	if path.contains('/chat/completions') {
		return .openai
	}
	if path.ends_with('/messages') {
		return .anthropic
	}
	return none
}

fn placeholder(i int) string {
	return '${placeholder_prefix}${i}'
}

// plan decodes body, replaces tool results older than the last keep_recent
// messages with placeholders and re-encodes it. It returns none when nothing
// is worth replacing or the result would not be smaller.
//
// The re-encoding changes JSON whitespace and key order, which can cost the
// upstream prompt cache for this request; that is why the proxy is opt-in.
pub fn plan(body string, shape ApiShape, keep_recent int) ?Plan {
	root := json2.decode[json2.Any](body) or { return none }
	mut doc := root.as_map().clone()
	messages := (doc['messages'] or { return none }).as_array()
	if messages.len <= keep_recent {
		return none
	}
	mut contents := []string{}
	oldest := messages.len - keep_recent
	for i in 0 .. oldest {
		mut msg := messages[i].as_map()
		if shape == .openai {
			role := (msg['role'] or { json2.Any('') }).str()
			if role == 'tool' {
				replace_field(mut msg, 'content', mut contents)
			}
		} else {
			blocks := (msg['content'] or { json2.Any([]json2.Any{}) }).as_array()
			for j in 0 .. blocks.len {
				mut block := blocks[j].as_map()
				if (block['type'] or { json2.Any('') }).str() == 'tool_result' {
					replace_field(mut block, 'content', mut contents)
				}
			}
		}
	}
	if contents.len == 0 {
		return none
	}
	doc['messages'] = json2.Any(messages)
	encoded := json2.encode(json2.Any(doc))
	if encoded.len >= body.len {
		return none
	}
	return Plan{
		body:     encoded
		contents: contents
	}
}

// replace_field swaps a large string, or each large text part of an array,
// for a placeholder and records the original.
fn replace_field(mut m map[string]json2.Any, key string, mut contents []string) {
	value := m[key] or { return }
	if value is string {
		if value.len > min_tool_bytes {
			contents << value
			m[key] = json2.Any(placeholder(contents.len - 1))
		}
		return
	}
	parts := value.as_array()
	for j in 0 .. parts.len {
		mut part := parts[j].as_map()
		text := (part['text'] or { json2.Any('') }).str()
		if text.len > min_tool_bytes {
			contents << text
			part['text'] = json2.Any(placeholder(contents.len - 1))
		}
	}
}

// apply fills the placeholders with recall pointers for the cached ids.
pub fn apply(plan Plan, ids []string) string {
	mut text := plan.body
	for i, id in ids {
		text = text.replace(placeholder(i), '[vtok] earlier tool output cached: vtok recall ${id}')
	}
	return text
}
