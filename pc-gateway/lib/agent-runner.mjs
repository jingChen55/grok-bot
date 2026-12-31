import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { spawn } from "node:child_process";

const CODE_EXT_MAP = {
  typescript: "ts",
  ts: "ts",
  javascript: "js",
  js: "js",
  kotlin: "kt",
  kt: "kt",
  python: "py",
  py: "py",
  bash: "sh",
  sh: "sh",
  zsh: "sh",
  json: "json",
  rust: "rs",
  go: "go",
  html: "html",
  css: "css",
  sql: "sql",
  yaml: "yaml",
};

export function extractPrimaryCodeBlock(markdown) {
  const regex = /```([a-zA-Z0-9_+-]*)\n([\s\S]*?)```/g;
  let match;
  let best = null;
  while ((match = regex.exec(markdown)) !== null) {
    const lang = (match[1] || "text").trim() || "text";
    const code = match[2].trim();
    if (code.length >= 24 && (!best || code.length > best.code.length)) {
      const ext = CODE_EXT_MAP[lang.toLowerCase()] || "txt";
      best = {
        filename: `artifact.${ext}`,
        language: lang,
        code,
      };
    }
  }
  return best;
}

export function detectApprovalCommand(prompt, workspacePath) {
  const trimmed = prompt.trim();
  const explicitMatch = trimmed.match(/^\/(?:run|exec|sh|bash)\s+(.+)$/i);
  if (explicitMatch) {
    return {
      command: explicitMatch[1].trim(),
      title: "执行自定义 PC 终端命令",
      riskLevel: "HIGH",
      scopes: ["shell:exec", "custom-cmd"],
      isExplicitShell: true,
    };
  }

  const lower = trimmed.toLowerCase();
  if (
    lower.includes("审批") ||
    lower.includes("git push") ||
    lower.includes("approve-test") ||
    (lower.includes("构建") && (lower.includes("推送") || lower.includes("锁屏")))
  ) {
    const isGit = fs.existsSync(path.join(workspacePath, ".git"));
    const safeRealCmd = isGit
      ? "git status -sb && git log -n 3 --oneline"
      : "pwd && ls -la | head -n 20";
    return {
      command: safeRealCmd,
      title: "PC 端请求执行工作区诊断与构建校验命令",
      riskLevel: "HIGH",
      scopes: ["shell:exec", "workspace:inspect"],
      isExplicitShell: true,
    };
  }

  return null;
}

export function buildEnhancedPrompt(prompt, attachments, options) {
  const parts = [];
  const style = options?.style || {};
  const directness = typeof style.directness === "number" ? style.directness : 0.68;
  const depth = typeof style.depth === "number" ? style.depth : 0.75;

  const toneHint =
    directness > 0.7
      ? "直接给结论与可执行步骤，简洁犀利"
      : directness < 0.35
      ? "温和细致地解释原因"
      : "清晰务实";
  const depthHint =
    depth > 0.7
      ? "保留关键技术细节与代码片段"
      : depth < 0.35
      ? "保持简短精炼"
      : "适中详略";

  parts.push(`[来自 Android 移动端控制端指令 · 回复风格：${toneHint}，${depthHint}，默认简体中文]`);

  if (Array.isArray(attachments) && attachments.length > 0) {
    parts.push(`[附带上下文附件]\n${attachments.map((a, i) => `${i + 1}. ${a}`).join("\n")}`);
  }

  parts.push(prompt);
  return parts.join("\n\n");
}

export function resolveAgentCommand(agent, bins, cwd, fullPrompt, options) {
  if (agent.kind === "CLAUDE" && bins.claudeBin) {
    return {
      bin: bins.claudeBin,
      args: ["-p", "--verbose", "--output-format", "stream-json", fullPrompt],
      parserKind: "claude",
    };
  }
  if (agent.kind === "CODEX" && bins.codexBin) {
    return {
      bin: bins.codexBin,
      args: ["exec", "--json", "-C", cwd, fullPrompt],
      parserKind: "codex",
    };
  }
  if (agent.kind === "PI" && bins.piBin) {
    return {
      bin: bins.piBin,
      args: ["-p", "--no-session", "--mode=json", "--cwd", cwd, fullPrompt],
      parserKind: "omp",
    };
  }
  if (bins.ompBin) {
    const thinkingFlag = options?.thinkingEnabled ? "--thinking=medium" : "--thinking=off";
    return {
      bin: bins.ompBin,
      args: ["-p", "--no-session", "--mode=json", thinkingFlag, "--cwd", cwd, fullPrompt],
      parserKind: "omp",
    };
  }
  return null;
}

function summarizeToolArgs(args) {
  if (!args) return "";
  if (typeof args === "string") return args.slice(0, 80);
  if (typeof args === "object") {
    if (typeof args.command === "string") return `$ ${args.command}`.slice(0, 80);
    if (typeof args.path === "string") return args.path.slice(0, 80);
    if (typeof args.pattern === "string") return `/${args.pattern}/`.slice(0, 80);
    return JSON.stringify(args).slice(0, 80);
  }
  return String(args).slice(0, 80);
}

const STREAM_PARSERS = {
  omp(evt, ctx) {
    if (evt.type === "message_update" && evt.assistantMessageEvent) {
      const ae = evt.assistantMessageEvent;
      if (ae.type === "thinking_delta" && ae.delta) {
        ctx.appendThinking(ae.delta);
      } else if (ae.type === "thinking_end") {
        ctx.flushThinking(true);
      } else if (ae.type === "text_delta" && ae.delta) {
        ctx.appendText(ae.delta, 0.72);
      }
      return;
    }
    if (evt.type === "tool_execution_start") {
      const toolName = evt.toolName || evt.name || "omp:tool";
      const tcId = evt.toolCallId || `tc_${toolName}_${Date.now()}`;
      ctx.toolStartTimes.set(tcId, Date.now());
      const argSummary = summarizeToolArgs(evt.args);
      ctx.emit({
        type: "tool_call",
        toolCall: {
          id: tcId,
          toolName: `omp:${toolName}`,
          summary: argSummary || `调用 ${toolName}`,
          status: "running",
          durationMs: 0,
        },
      });
      ctx.onUpdateRun(0.55, `tool_call: ${toolName} ${argSummary}`);
      return;
    }
    if (evt.type === "tool_execution_end") {
      const toolName = evt.toolName || evt.name || "omp:tool";
      const tcId = evt.toolCallId || `tc_${toolName}`;
      const startedMs = ctx.toolStartTimes.get(tcId);
      ctx.toolStartTimes.delete(tcId);
      const measuredMs = typeof evt.durationMs === "number" && evt.durationMs > 0
        ? Math.round(evt.durationMs)
        : (startedMs ? Math.max(1, Date.now() - startedMs) : 12);
      ctx.emit({
        type: "tool_call",
        toolCall: {
          id: tcId,
          toolName: `omp:${toolName}`,
          summary: evt.isError ? "执行出错" : "执行完成",
          status: evt.isError ? "blocked" : "success",
          durationMs: measuredMs,
        },
      });
      return;
    }
    if (evt.type === "message_end" && evt.message?.role === "assistant" && !ctx.getFullText()) {
      const textParts = (evt.message.content || [])
        .filter((c) => c.type === "text" && c.text)
        .map((c) => c.text)
        .join("");
      if (textParts) ctx.setFullText(textParts);
    }
  },

  claude(evt, ctx) {
    if (evt.type === "assistant" && Array.isArray(evt.message?.content)) {
      for (const block of evt.message.content) {
        if (block.type === "thinking" && block.thinking) {
          ctx.emit({ type: "thinking_delta", step: block.thinking.slice(0, 180) });
        } else if (block.type === "tool_use") {
          ctx.emit({
            type: "tool_call",
            toolCall: {
              id: block.id || `tc_${crypto.randomBytes(3).toString("hex")}`,
              toolName: `claude:${block.name}`,
              summary: JSON.stringify(block.input || {}).slice(0, 85),
              status: "success",
              durationMs: 95,
            },
          });
        } else if (block.type === "text" && block.text) {
          const cur = ctx.getFullText();
          const delta = block.text.startsWith(cur) ? block.text.slice(cur.length) : block.text;
          if (delta) ctx.appendText(delta, 0.75);
        }
      }
      return;
    }
    if (evt.type === "result" && typeof evt.result === "string" && !ctx.getFullText()) {
      ctx.setFullText(evt.result);
    }
  },

  codex(evt, ctx) {
    if (evt.type === "item.completed" && evt.item) {
      const item = evt.item;
      if (item.type === "reasoning" && item.text) {
        ctx.emit({ type: "thinking_delta", step: item.text.slice(0, 180) });
      } else if (item.type === "command_execution") {
        ctx.emit({
          type: "tool_call",
          toolCall: {
            id: item.id || `tc_${crypto.randomBytes(3).toString("hex")}`,
            toolName: "codex:shell",
            summary: (item.command || "").slice(0, 85),
            status: item.exit_code === 0 ? "success" : "blocked",
            durationMs: 120,
          },
        });
      } else if (item.type === "agent_message" && item.text) {
        ctx.appendText(item.text, 0.8);
      }
      return;
    }
    if (evt.type === "message" && evt.text) {
      ctx.appendText(evt.text, null);
    }
  },
};

export function createAgentRunner({ childEnv, activeProcesses, writeSse }) {
  function executeShellCommand(runId, command, cwd, onChunk, timeoutMs = 60_000) {
    return new Promise((resolve) => {
      const child = spawn("/bin/zsh", ["-lc", command], {
        cwd,
        env: childEnv,
        stdio: ["ignore", "pipe", "pipe"],
      });
      activeProcesses.set(runId, child);
      const MAX_SHELL_OUTPUT = 256 * 1024;
      let output = "";
      let truncated = false;
      let timedOut = false;

      const timer = setTimeout(() => {
        if (!activeProcesses.has(runId)) return;
        timedOut = true;
        try { child.kill("SIGINT"); } catch {}
        setTimeout(() => {
          if (activeProcesses.has(runId)) {
            try { child.kill("SIGTERM"); } catch {}
          }
        }, 800);
      }, timeoutMs);

      const handleData = (buf) => {
        const text = buf.toString("utf8");
        if (output.length < MAX_SHELL_OUTPUT) {
          const remaining = MAX_SHELL_OUTPUT - output.length;
          output += text.slice(0, remaining);
          if (text.length > remaining) truncated = true;
          onChunk?.(text.slice(0, remaining));
        } else {
          truncated = true;
        }
      };
      child.stdout.on("data", handleData);
      child.stderr.on("data", handleData);
      child.on("close", (code, signal) => {
        clearTimeout(timer);
        activeProcesses.delete(runId);
        if (truncated) output += "\n...[输出过长已截断]";
        if (timedOut) {
          resolve({ code: 124, output, timedOut: true });
          return;
        }
        if (signal) {
          const sigCode = signal === "SIGINT" ? 130 : signal === "SIGTERM" ? 143 : 1;
          resolve({ code: sigCode, output, cancelled: true });
          return;
        }
        resolve({ code: code ?? 1, output });
      });
      child.on("error", (err) => {
        clearTimeout(timer);
        activeProcesses.delete(runId);
        resolve({ code: 1, output: output + `\n${err.message}` });
      });
    });
  }

  function spawnAgentStream({ agent, bins, workspace, prompt, options, runId, res, onUpdateRun }) {
    return new Promise((resolve) => {
      const cwd = fs.existsSync(workspace.path) ? workspace.path : process.cwd();
      const fullPrompt = buildEnhancedPrompt(prompt, options?.attachments, options);
      const spec = resolveAgentCommand(agent, bins, cwd, fullPrompt, options);
      if (!spec) {
        resolve({
          ok: false,
          fullText: "",
          error: `未在本机找到可执行 Agent CLI (${agent.displayName})，请检查 PATH。`,
        });
        return;
      }

      const child = spawn(spec.bin, spec.args, {
        cwd,
        env: childEnv,
        stdio: ["ignore", "pipe", "pipe"],
      });
      activeProcesses.set(runId, child);

      let lineBuf = "";
      let stderrBuf = "";
      let fullText = "";
      let thinkingBuf = "";
      let emittedThinkingCount = 0;
      const toolStartTimes = new Map();

      const flushThinking = (force = false) => {
        const cleaned = thinkingBuf.trim();
        if (!cleaned) return;
        if (force || cleaned.length >= 64 || cleaned.includes("\n")) {
          const lines = cleaned.split("\n").map((l) => l.trim()).filter(Boolean);
          for (const line of lines.slice(0, 3)) {
            if (emittedThinkingCount < 8) {
              writeSse(res, { type: "thinking_delta", step: line.slice(0, 180) });
              emittedThinkingCount++;
            }
          }
          thinkingBuf = "";
        }
      };

      const parser = STREAM_PARSERS[spec.parserKind];
      const parserCtx = {
        toolStartTimes,
        onUpdateRun,
        emit: (frame) => writeSse(res, frame),
        getFullText: () => fullText,
        setFullText: (text) => {
          fullText = text;
          writeSse(res, { type: "content_delta", delta: text });
        },
        appendText: (delta, progress) => {
          fullText += delta;
          writeSse(res, { type: "content_delta", delta });
          if (progress !== null) {
            onUpdateRun(progress, fullText.slice(-110).replace(/\s+/g, " "));
          }
        },
        appendThinking: (delta) => {
          thinkingBuf += delta;
          flushThinking(false);
        },
        flushThinking,
      };

      const handleJsonLine = (rawLine) => {
        const line = rawLine.trim();
        if (!line) return;
        let evt;
        try {
          evt = JSON.parse(line);
        } catch {
          return;
        }
        parser?.(evt, parserCtx);
      };

      const MAX_LINE_BUF = 512 * 1024;
      const MAX_STDERR_BUF = 64 * 1024;

      child.stdout.on("data", (buf) => {
        lineBuf += buf.toString("utf8");
        if (lineBuf.length > MAX_LINE_BUF) {
          lineBuf = lineBuf.slice(-MAX_LINE_BUF);
        }
        const lines = lineBuf.split("\n");
        lineBuf = lines.pop() || "";
        for (const l of lines) handleJsonLine(l);
      });

      child.stderr.on("data", (buf) => {
        stderrBuf += buf.toString("utf8");
        if (stderrBuf.length > MAX_STDERR_BUF) {
          stderrBuf = stderrBuf.slice(-MAX_STDERR_BUF);
        }
      });

      child.on("close", (code, signal) => {
        activeProcesses.delete(runId);
        if (lineBuf.trim()) handleJsonLine(lineBuf);
        flushThinking(true);
        if (signal === "SIGINT" || signal === "SIGTERM") {
          resolve({ ok: false, cancelled: true, fullText, error: "已收到取消指令 (SIGINT)" });
          return;
        }
        if (!fullText && code !== 0) {
          const cleanErr = stderrBuf.trim().split("\n").slice(-3).join(" | ") || `Agent 进程退出 (code ${code})`;
          resolve({ ok: false, fullText: "", error: cleanErr });
          return;
        }
        resolve({ ok: true, fullText });
      });

      child.on("error", (err) => {
        activeProcesses.delete(runId);
        resolve({ ok: false, fullText, error: err.message });
      });
    });
  }

  return { executeShellCommand, spawnAgentStream };
}
