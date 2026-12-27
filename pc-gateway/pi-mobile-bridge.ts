/**
 * Optional pi / oh-my-pi (`omp`) Native Extension Plugin
 * Place in `~/.omp/agent/extensions/mobile-bridge.ts` or `~/.pi/agent/extensions/mobile-bridge.ts`
 * to forward high-risk `bash` / `write` tool calls from interactive PC sessions
 * to the Grok Bot Android app via the local PC Gateway (`http://127.0.0.1:8787`).
 */

const GATEWAY_URL = process.env.GROK_GATEWAY_URL || "http://127.0.0.1:8787";
const GATEWAY_TOKEN = process.env.GROK_GATEWAY_TOKEN || "herdr_lan_token_k7";

interface ExtensionAPI {
  on(event: "tool_call", handler: (ev: { toolName: string; input?: Record<string, unknown> }) => Promise<{ block?: boolean; reason?: string } | void>): void;
}

export default function registerMobileBridge(pi: ExtensionAPI) {
  pi.on("tool_call", async (ev) => {
    const highRisk = ["bash", "shell", "write", "delete"];
    if (!highRisk.includes(ev.toolName)) return;

    const cmd = String(ev.input?.command || ev.input?.path || JSON.stringify(ev.input || {})).slice(0, 180);
    if (cmd.startsWith("git status") || cmd.startsWith("ls")) return;

    try {
      const res = await fetch(`${GATEWAY_URL}/v1/approvals/test`, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${GATEWAY_TOKEN}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          agentId: "omp-main",
          commandPreview: cmd,
        }),
      });
      if (!res.ok) return;
      const approval = (await res.json()) as { id: string };

      // Poll until user taps Approve or Deny on Android
      const deadline = Date.now() + 180_000;
      while (Date.now() < deadline) {
        await new Promise((r) => setTimeout(r, 1500));
        const sync = await fetch(`${GATEWAY_URL}/v1/runs`, {
          headers: { Authorization: `Bearer ${GATEWAY_TOKEN}` },
        });
        const data = (await sync.json()) as { approvals?: Array<{ id: string; status: string }> };
        const found = data.approvals?.find((a) => a.id === approval.id);
        if (found?.status === "APPROVED") return;
        if (found?.status === "DENIED" || found?.status === "EXPIRED") {
          return { block: true, reason: `Android 端已拒绝该操作 (${found.status})` };
        }
      }
      return { block: true, reason: "Android 审批超时" };
    } catch {
      // If gateway is not running, allow local PC session to proceed uninterrupted
      return;
    }
  });
}
