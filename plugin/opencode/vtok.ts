import { execFile } from "node:child_process"

// vtok OpenCode plugin - rewrites shell commands to go through vtok.
//
// Thin transport shim: every rewrite decision lives in `vtok hook opencode
// <command>`, which answers {"command":"vtok ..."} or {}. A missing binary,
// a timeout or malformed output all mean "run the command as typed", so a
// broken vtok can never block a tool call.
//
// Supports OpenCode 2.x (`setup` + ctx.tool.hook("execute.before")) and
// OpenCode 1.x >= 1.18.29 (`server()` + "tool.execute.before").

type Answer = {
  command?: string
}

function vtokBin(): string {
  return process.env.VTOK_BIN || "vtok"
}

function runHook(command: string, timeoutMs = 3000): Promise<string | null> {
  return new Promise((resolve) => {
    execFile(
      vtokBin(),
      ["hook", "opencode", command],
      { encoding: "utf8", timeout: timeoutMs, windowsHide: true },
      (error, stdout) => {
        if (error) return resolve(null)
        try {
          const answer: Answer = JSON.parse(String(stdout ?? "").trim() || "{}")
          const rewritten = typeof answer.command === "string" ? answer.command.trim() : ""
          resolve(rewritten && rewritten !== command ? rewritten : null)
        } catch {
          resolve(null)
        }
      },
    )
  })
}

async function handleToolHook(tool: unknown, container: any): Promise<void> {
  if (!container || typeof container !== "object") return
  const name = String(tool ?? "").toLowerCase()
  if ((name !== "bash" && name !== "shell") || typeof container.command !== "string") return
  if (process.env.VTOK_DISABLED === "1") return
  const rewritten = await runHook(container.command)
  if (rewritten) container.command = rewritten
}

// A plain object: OpenCode 2.x validates `default` against typeof === "object",
// so a callable with id/setup bolted on would never activate.
const VtokOpenCodePlugin = {
  id: "vtok",

  // OpenCode 2.x entrypoint.
  async setup(ctx: any) {
    await ctx?.tool?.hook?.("execute.before", (e: any) => handleToolHook(e?.tool, e?.input))
  },

  // OpenCode 1.x entrypoint.
  async server() {
    return {
      "tool.execute.before": (input: any, output: any) => handleToolHook(input?.tool, output?.args),
    }
  },
}

export default VtokOpenCodePlugin
export { VtokOpenCodePlugin }
