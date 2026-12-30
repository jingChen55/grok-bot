#!/usr/bin/env node
/**
 * Grok Bot PC Agent Gateway (v2.1)
 *
 * Zero-dependency Node.js (>=20) local bridge that exposes Mac/PC coding agents
 * (`omp`, `claude`, `codex`, `pi`) over LAN / Tailscale / USB (`adb reverse`)
 * using the Grok Bot PC Gateway Protocol (REST + SSE).
 *
 * Endpoints:
 *   GET  /v1/health
 *   GET  /v1/runs
 *   POST /v1/runs/:runId/cancel
 *   POST /v1/sessions/:sessionId/messages:stream   (SSE)
 *   POST /v1/approvals/:approvalId/decision
 *   POST /v1/approvals/test
 *   GET  /v1/pulse
 *   POST /v1/aurora/enhance
 *   POST /v1/aurora/generate
 *   GET  /v1/workspaces
 *   POST /v1/workspaces
 *   DELETE /v1/workspaces/:id
 */

import http from "node:http";
import os from "node:os";
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { spawn, execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const CONFIG_DIR = process.env.GROK_GATEWAY_HOME || path.join(os.homedir(), ".grok-bot-gateway");
const CONFIG_FILE = path.join(CONFIG_DIR, "config.json");
const WEB_INDEX_FILE = path.join(__dirname, "public", "index.html");

function expandHomePath(input) {
  const raw = String(input || "").trim();
  if (!raw) return "";
  if (raw === "~") return os.homedir();
  if (raw.startsWith("~/") || raw.startsWith("~\\")) {
    return path.join(os.homedir(), raw.slice(2));
  }
  return raw;
}

function normalizePathKey(input) {
  const resolved = path.resolve(String(input || ""));
  const trimmed = resolved.length > 1 ? resolved.replace(/[\\/]+$/, "") : resolved;
  return process.platform === "darwin" || process.platform === "win32"
    ? trimmed.toLowerCase()
    : trimmed;
}

function normalizeCustomWorkspaces(input) {
  if (!Array.isArray(input)) return [];
  const seen = new Set();
  const out = [];
  for (const item of input) {
    if (!item || typeof item !== "object") continue;
    const rawPath = typeof item.path === "string" ? item.path.trim() : "";
    if (!rawPath) continue;
    const resolved = path.resolve(expandHomePath(rawPath));
    const key = normalizePathKey(resolved);
    if (seen.has(key)) continue;
    seen.add(key);
    const rawName = typeof item.name === "string" ? item.name.trim() : "";
    out.push({
      path: resolved,
      name: rawName || path.basename(resolved) || resolved,
    });
  }
  return out;
}

function customWorkspaceId(fullPath) {
  return `ws-custom-${crypto.createHash("sha1").update(normalizePathKey(fullPath)).digest("hex").slice(0, 8)}`;
}

function loadRuntimeConfig() {
  let fileCfg = {};
  try {
    if (fs.existsSync(CONFIG_FILE)) {
      fileCfg = JSON.parse(fs.readFileSync(CONFIG_FILE, "utf8"));
    }
  } catch {
    // ignore malformed file
  }
  return {
    ...fileCfg,
    port: Number(process.env.GROK_GATEWAY_PORT || fileCfg.port || 8787),
    host: process.env.GROK_GATEWAY_HOST || fileCfg.host || "0.0.0.0",
    token: process.env.GROK_GATEWAY_TOKEN || fileCfg.token || "herdr_lan_token_k7",
    codeRoot: process.env.GROK_CODE_ROOT || fileCfg.codeRoot || path.join(os.homedir(), "code"),
    customWorkspaces: normalizeCustomWorkspaces(fileCfg.customWorkspaces),
  };
}

let runtimeConfig = loadRuntimeConfig();
const PORT = runtimeConfig.port;
const HOST = runtimeConfig.host;
let TOKEN = runtimeConfig.token;
let CODE_ROOT = runtimeConfig.codeRoot;

function saveRuntimeConfig(next) {
  fs.mkdirSync(CONFIG_DIR, { recursive: true });
  runtimeConfig = { ...runtimeConfig, ...next };
  runtimeConfig.customWorkspaces = normalizeCustomWorkspaces(runtimeConfig.customWorkspaces);
  TOKEN = runtimeConfig.token;
  CODE_ROOT = runtimeConfig.codeRoot;
  const tmpFile = `${CONFIG_FILE}.tmp`;
  fs.writeFileSync(tmpFile, JSON.stringify(runtimeConfig, null, 2), { encoding: "utf8", mode: 0o600 });
  fs.renameSync(tmpFile, CONFIG_FILE);
}

const STATE_FILE = fs.existsSync(CONFIG_DIR)
  ? path.join(CONFIG_DIR, "gateway-state.json")
  : path.join(__dirname, "gateway-state.json");

const LOG_BUFFER = [];
function logInfo(msg) {
  const line = `[${new Date().toISOString().slice(11, 19)}] ${msg}`;
  LOG_BUFFER.push(line);
  if (LOG_BUFFER.length > 200) LOG_BUFFER.shift();
  console.log(line);
}

function logWarn(msg) {
  const line = `[${new Date().toISOString().slice(11, 19)}] [WARN] ${msg}`;
  LOG_BUFFER.push(line);
  if (LOG_BUFFER.length > 200) LOG_BUFFER.shift();
  console.warn(line);
}

const EXTRA_PATH = [
  path.join(os.homedir(), ".local", "bin"),
  path.join(os.homedir(), ".npm-global", "bin"),
  path.join(os.homedir(), ".bun", "bin"),
  "/opt/homebrew/bin",
  "/usr/local/bin",
  process.env.PATH || "",
]
  .filter(Boolean)
  .join(":");

const CHILD_ENV = {
  ...process.env,
  PATH: EXTRA_PATH,
  FORCE_COLOR: "0",
  NO_COLOR: "1",
};

// ---------------------------------------------------------------------------
// Discovery: host info, binaries, workspaces
// ---------------------------------------------------------------------------

function whichBin(name) {
  for (const dir of EXTRA_PATH.split(":")) {
    if (!dir) continue;
    const candidate = path.join(dir, name);
    try {
      fs.accessSync(candidate, fs.constants.X_OK);
      return candidate;
    } catch {
      // continue
    }
  }
  return null;
}

function getCliVersion(binPath, args = ["--version"]) {
  if (!binPath) return null;
  try {
    const out = execFileSync(binPath, args, {
      env: CHILD_ENV,
      timeout: 3000,
      encoding: "utf8",
      stdio: ["ignore", "pipe", "pipe"],
    });
    const first = out.trim().split("\n")[0] || "";
    return first.replace(/^[^\d]*([\d.]+).*$/, "$1") || first.slice(0, 24);
  } catch {
    return "installed";
  }
}

function getMacOsSummary() {
  const cpu = os.cpus()?.[0]?.model || os.arch();
  if (os.platform() === "darwin") {
    try {
      const ver = execFileSync("sw_vers", ["-productVersion"], { encoding: "utf8", timeout: 1500 }).trim();
      return `macOS ${ver} · ${cpu}`;
    } catch {
      return `macOS · ${cpu}`;
    }
  }
  return `${os.platform()} ${os.release()} · ${cpu}`;
}

function getLanIp() {
  const nets = os.networkInterfaces();
  for (const name of ["en0", "en1", "eth0", "wlan0"]) {
    const entries = nets[name];
    if (!entries) continue;
    for (const info of entries) {
      if (info.family === "IPv4" && !info.internal) return info.address;
    }
  }
  for (const entries of Object.values(nets)) {
    for (const info of entries || []) {
      if (info.family === "IPv4" && !info.internal) return info.address;
    }
  }
  return "127.0.0.1";
}

const HOSTNAME = os.hostname();
const OS_SUMMARY = getMacOsSummary();
const COMPUTER_ID = "mac-local";

function discoverAgents() {
  const ompBin = whichBin("omp");
  const piBin = whichBin("pi");
  const claudeBin = whichBin("claude");
  const codexBin = whichBin("codex");
  const herdrBin = whichBin("herdr");

  const ompVer = getCliVersion(ompBin) || "not-installed";
  const piVer = getCliVersion(piBin) || (ompBin ? `via omp ${ompVer}` : "not-installed");
  const claudeVer = getCliVersion(claudeBin) || "not-installed";
  const codexVer = getCliVersion(codexBin) || "not-installed";

  const runtimeLabel = herdrBin ? "herdr-pane" : "local-pty";

  return {
    bins: { ompBin, piBin, claudeBin, codexBin, herdrBin },
    descriptors: [
      {
        id: "omp-main",
        kind: "OMP",
        displayName: "oh-my-pi (omp)",
        model: "auto / smart-code-routing",
        cliVersion: ompVer,
        runtime: runtimeLabel,
        online: Boolean(ompBin),
        capabilities: ["JSON-Stream", "Bash", "Skills", "Multi-Model"],
      },
      {
        id: "claude-code",
        kind: "CLAUDE",
        displayName: "Claude Code",
        model: "claude-sonnet-4",
        cliVersion: claudeVer,
        runtime: runtimeLabel,
        online: Boolean(claudeBin),
        capabilities: ["Stream-JSON", "Edit", "MCP", "Git"],
      },
      {
        id: "codex-cli",
        kind: "CODEX",
        displayName: "Codex CLI",
        model: "gpt-5-codex",
        cliVersion: codexVer,
        runtime: runtimeLabel,
        online: Boolean(codexBin),
        capabilities: ["Exec-JSON", "Sandbox", "Patch", "Git"],
      },
      {
        id: "pi-core",
        kind: "PI",
        displayName: "pi Coding Agent",
        model: ompBin && !piBin ? "omp-compat" : "claude-sonnet-4",
        cliVersion: piVer,
        runtime: piBin ? "pi-plugin" : "omp-bridge",
        online: Boolean(piBin || ompBin),
        capabilities: ["Extension", "Bash", "Read/Write"],
      },
    ],
  };
}

function getGitWorkspaceMetadata(fullPath) {
  try {
    const out = execFileSync(
      "git",
      ["-C", fullPath, "status", "--porcelain=v1", "-b", "--untracked-files=no"],
      {
        encoding: "utf8",
        timeout: 900,
        stdio: ["ignore", "pipe", "ignore"],
      }
    );
    const lines = out.split("\n").filter((line) => line.length > 0);
    let branch = "";
    let gitDirty = false;
    if (lines.length > 0 && lines[0].startsWith("## ")) {
      const header = lines[0].slice(3).trim();
      if (header.startsWith("No commits yet on ")) {
        branch = header.slice("No commits yet on ".length).trim();
      } else if (header.startsWith("Initial commit on ")) {
        branch = header.slice("Initial commit on ".length).trim();
      } else if (header.startsWith("HEAD (no branch)")) {
        branch = "HEAD";
      } else {
        branch = header.split("...")[0].split(" [")[0].trim();
      }
      gitDirty = lines.slice(1).some((line) => line.slice(0, 2).trim().length > 0);
    } else {
      branch = execFileSync("git", ["-C", fullPath, "rev-parse", "--abbrev-ref", "HEAD"], {
        encoding: "utf8",
        timeout: 900,
        stdio: ["ignore", "pipe", "ignore"],
      }).trim();
      gitDirty = lines.length > 0;
    }
    return { branch: branch || "HEAD", gitDirty };
  } catch {
    return { branch: "local", gitDirty: false };
  }
}

function discoverWorkspaces() {
  const list = [];
  const seenPaths = new Set();

  const appendWorkspace = (id, name, fullPath, isCustom) => {
    const key = normalizePathKey(fullPath);
    if (!key || seenPaths.has(key)) return;
    seenPaths.add(key);
    const { branch, gitDirty } = getGitWorkspaceMetadata(fullPath);
    const shortHash = crypto.createHash("sha1").update(fullPath).digest("hex").slice(0, 4);
    list.push({
      id,
      computerId: COMPUTER_ID,
      name,
      path: fullPath,
      gitBranch: branch,
      paneRef: `herdr:p_${shortHash}`,
      isCustom: Boolean(isCustom),
      gitDirty,
    });
  };

  for (const custom of runtimeConfig.customWorkspaces || []) {
    const rawPath = expandHomePath(custom && custom.path);
    if (!rawPath) continue;
    const fullPath = path.resolve(rawPath);
    try {
      if (!fs.existsSync(fullPath) || !fs.statSync(fullPath).isDirectory()) continue;
    } catch {
      continue;
    }
    const name = (custom && typeof custom.name === "string" && custom.name.trim())
      ? custom.name.trim()
      : (path.basename(fullPath) || fullPath);
    appendWorkspace(customWorkspaceId(fullPath), name, fullPath, true);
  }

  try {
    const entries = fs.readdirSync(CODE_ROOT, { withFileTypes: true });
    const priority = ["chrome-extension", "codex", "group-intelligence-site", "userscript"];
    const dirs = entries
      .filter((e) => e.isDirectory() && !e.name.startsWith("."))
      .map((e) => e.name)
      .sort((a, b) => {
        const ia = priority.indexOf(a);
        const ib = priority.indexOf(b);
        if (ia !== -1 && ib !== -1) return ia - ib;
        if (ia !== -1) return -1;
        if (ib !== -1) return 1;
        return a.localeCompare(b);
      })
      .slice(0, 24);

    dirs.forEach((name, index) => {
      const fullPath = path.join(CODE_ROOT, name);
      appendWorkspace(`ws-${index + 1}`, name, fullPath, false);
    });
  } catch {
    // fallback
  }

  if (list.length === 0) {
    list.push({
      id: "ws-1",
      computerId: COMPUTER_ID,
      name: path.basename(process.cwd()),
      path: process.cwd(),
      gitBranch: "main",
      paneRef: "herdr:p_84a1",
      isCustom: false,
      gitDirty: false,
    });
  }
  return list;
}

let cachedDiscovery = null;
let lastDiscoveryAt = 0;

function getDiscovery(force = false) {
  const now = Date.now();
  if (!cachedDiscovery || force || now - lastDiscoveryAt > 30_000) {
    const agents = discoverAgents();
    const workspaces = discoverWorkspaces();
    cachedDiscovery = {
      agents: agents.descriptors,
      bins: agents.bins,
      workspaces,
      computers: [
        {
          id: COMPUTER_ID,
          name: HOSTNAME,
          os: OS_SUMMARY,
          online: true,
          latencyMs: 6,
        },
      ],
    };
    lastDiscoveryAt = now;
  }
  return cachedDiscovery;
}

// ---------------------------------------------------------------------------
// Persistent Runs, Approvals & Quota Metrics
// ---------------------------------------------------------------------------

const activeProcesses = new Map(); // runId -> ChildProcess
const pendingApprovalWaiters = new Map(); // approvalId -> { resolve, timer }

let persistedState = {
  runs: [],
  approvals: [],
  stats: {
    totalRuns: 0,
    totalShellApprovals: 0,
    totalAuroraRenders: 0,
    totalPulseSyncs: 0,
  },
};

function loadState() {
  try {
    if (fs.existsSync(STATE_FILE)) {
      const raw = JSON.parse(fs.readFileSync(STATE_FILE, "utf8"));
      persistedState = {
        runs: Array.isArray(raw.runs) ? raw.runs.slice(0, 40) : [],
        approvals: Array.isArray(raw.approvals) ? raw.approvals.slice(0, 40) : [],
        stats: { ...persistedState.stats, ...(raw.stats || {}) },
      };
      // Any run left in "running" or "waiting_approval" from a previous process died on restart
      for (const r of persistedState.runs) {
        if (r.status === "running" || r.status === "waiting_approval") {
          r.status = "blocked";
          r.logTail = "网关重启，原后台进程已结束";
        }
      }
      for (const a of persistedState.approvals) {
        if (a.status === "PENDING") {
          a.status = "EXPIRED";
        }
      }
    }
  } catch (err) {
    console.warn("[gateway] failed to load state:", err.message);
  }
}

function saveState() {
  try {
    persistedState.runs = persistedState.runs.slice(0, 40);
    persistedState.approvals = persistedState.approvals.slice(0, 40);
    const tmpFile = `${STATE_FILE}.tmp`;
    fs.writeFileSync(tmpFile, JSON.stringify(persistedState, null, 2), "utf8");
    fs.renameSync(tmpFile, STATE_FILE);
  } catch (err) {
    logWarn(`failed to persist state: ${err.message}`);
  }
}

loadState();

function formatElapsed(startedAt) {
  const sec = Math.max(0, Math.floor((Date.now() - startedAt) / 1000));
  const mm = String(Math.floor(sec / 60)).padStart(2, "0");
  const ss = String(sec % 60).padStart(2, "0");
  return `${mm}:${ss}`;
}

function upsertRun(run) {
  const idx = persistedState.runs.findIndex((r) => r.id === run.id);
  if (idx >= 0) {
    persistedState.runs[idx] = { ...persistedState.runs[idx], ...run };
  } else {
    persistedState.runs.unshift(run);
  }
  saveState();
}

function getRunSnapshot() {
  return persistedState.runs.map((r) => ({
    id: r.id,
    title: r.title,
    agentName: r.agentName,
    agentKind: r.agentKind,
    computerName: r.computerName,
    workspaceName: r.workspaceName,
    paneRef: r.paneRef,
    command: r.command,
    status: r.status,
    progress: r.progress,
    elapsedLabel: r.status === "running" || r.status === "waiting_approval"
      ? formatElapsed(r.startedAt || Date.now())
      : r.elapsedLabel || "00:01",
    logTail: r.logTail,
  }));
}

function computeQuotas() {
  const s = persistedState.stats;
  const runPct = Math.min(99, Math.max(4, Math.round((s.totalRuns / 120) * 100)));
  const shellPct = Math.min(99, Math.max(5, Math.round((s.totalShellApprovals / 60) * 100)));
  const auroraPct = Math.min(99, Math.max(6, Math.round((s.totalAuroraRenders / 100) * 100)));
  const pulsePct = Math.min(99, Math.max(8, Math.round((s.totalPulseSyncs / 80) * 100)));
  return [
    { label: "PC Agent 调用", usedLabel: `${s.totalRuns}`, totalLabel: "120/天", percent: runPct, accentKey: "cyan" },
    { label: "DeepSearch 热脉", usedLabel: `${s.totalPulseSyncs}`, totalLabel: "80/天", percent: pulsePct, accentKey: "violet" },
    { label: "Aurora 生图", usedLabel: `${s.totalAuroraRenders}`, totalLabel: "100/天", percent: auroraPct, accentKey: "emerald" },
    { label: "Shell 审批放行", usedLabel: `${s.totalShellApprovals}`, totalLabel: "60/天", percent: shellPct, accentKey: "ember" },
  ];
}

// ---------------------------------------------------------------------------
// HTTP Helpers & SSE Writer
// ---------------------------------------------------------------------------

function allowedCorsOrigin(req) {
  const origin = req?.headers?.origin;
  if (!origin) return null;
  if (process.env.GROK_ALLOWED_ORIGINS) {
    const list = process.env.GROK_ALLOWED_ORIGINS.split(",").map((s) => s.trim()).filter(Boolean);
    if (list.includes(origin)) return origin;
  }
  const host = req?.headers?.host;
  if (host && (origin === `http://${host}` || origin === `https://${host}`)) return origin;
  try {
    const u = new URL(origin);
    if (u.protocol === "http:" && (u.hostname === "127.0.0.1" || u.hostname === "localhost" || u.hostname === "[::1]")) {
      return origin;
    }
  } catch {}
  return null;
}

function corsHeaders(req) {
  const origin = allowedCorsOrigin(req);
  if (!origin) return {};
  return {
    "Access-Control-Allow-Origin": origin,
    "Vary": "Origin",
    "Access-Control-Allow-Headers": "Authorization, Content-Type, X-Transport-Mode",
    "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
  };
}

function sendJson(res, status, data, req = null) {
  const body = JSON.stringify(data);
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": Buffer.byteLength(body),
    ...(req ? corsHeaders(req) : {}),
  });
  res.end(body);
}

function readRawBody(req, maxBytes = 12 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on("data", (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(new Error("Audio payload too large"));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on("end", () => resolve(Buffer.concat(chunks)));
    req.on("error", reject);
  });
}

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    let raw = "";
    req.on("data", (chunk) => {
      raw += chunk;
      if (raw.length > 5 * 1024 * 1024) {
        reject(new Error("Payload too large"));
        req.destroy();
      }
    });
    req.on("end", () => {
      if (!raw.trim()) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch (err) {
        reject(new Error("Invalid JSON body"));
      }
    });
    req.on("error", reject);
  });
}

function checkAuth(req) {
  const header = req.headers.authorization || "";
  const token = header.startsWith("Bearer ") ? header.slice(7).trim() : "";
  return token === TOKEN;
}

function writeSse(res, frame) {
  if (res.writableEnded || res.destroyed) return;
  res.write(`data: ${JSON.stringify(frame)}\n\n`);
}

// ---------------------------------------------------------------------------
// Code block extraction for Android Code Canvas
// ---------------------------------------------------------------------------

function extractPrimaryCodeBlock(markdown) {
  const regex = /```([a-zA-Z0-9_+-]*)\n([\s\S]*?)```/g;
  let match;
  let best = null;
  while ((match = regex.exec(markdown)) !== null) {
    const lang = (match[1] || "text").trim() || "text";
    const code = match[2].trim();
    if (code.length >= 24 && (!best || code.length > best.code.length)) {
      const extMap = {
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
      const ext = extMap[lang.toLowerCase()] || "txt";
      best = {
        filename: `artifact.${ext}`,
        language: lang,
        code,
      };
    }
  }
  return best;
}

// ---------------------------------------------------------------------------
// Approval Interception & Real Command Execution
// ---------------------------------------------------------------------------

function detectApprovalCommand(prompt, workspacePath) {
  const trimmed = prompt.trim();
  // Explicit command execution: `/run <cmd>` or `/exec <cmd>`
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

  // Triggered approval flow from /approve-test or explicit build/push/approval intent
  const lower = trimmed.toLowerCase();
  if (
    lower.includes("审批") ||
    lower.includes("git push") ||
    lower.includes("approve-test") ||
    (lower.includes("构建") && (lower.includes("推送") || lower.includes("锁屏")))
  ) {
    // Run a safe, real, informative inspection command on the actual workspace when approved!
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

function waitForApprovalDecision(approval, timeoutSec = 180) {
  return new Promise((resolve) => {
    const timer = setTimeout(() => {
      pendingApprovalWaiters.delete(approval.id);
      approval.status = "EXPIRED";
      saveState();
      resolve({ decision: "expired", scope: "once" });
    }, timeoutSec * 1000);

    pendingApprovalWaiters.set(approval.id, {
      resolve: (payload) => {
        clearTimeout(timer);
        pendingApprovalWaiters.delete(approval.id);
        resolve(payload);
      },
      timer,
    });
  });
}

function executeShellCommand(runId, command, cwd, onChunk, timeoutMs = 60_000) {
  return new Promise((resolve) => {
    const child = spawn("/bin/zsh", ["-lc", command], {
      cwd,
      env: CHILD_ENV,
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

// ---------------------------------------------------------------------------
// Real PC Agent Runners (omp / claude / codex / pi)
// ---------------------------------------------------------------------------

function buildEnhancedPrompt(prompt, attachments, options) {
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

function spawnAgentStream({ agent, bins, workspace, prompt, options, runId, res, onUpdateRun }) {
  return new Promise((resolve) => {
    const cwd = fs.existsSync(workspace.path) ? workspace.path : process.cwd();
    const fullPrompt = buildEnhancedPrompt(prompt, options?.attachments, options);

    let bin = null;
    let args = [];
    let parserKind = "omp";

    if (agent.kind === "CLAUDE" && bins.claudeBin) {
      bin = bins.claudeBin;
      args = ["-p", "--verbose", "--output-format", "stream-json", fullPrompt];
      parserKind = "claude";
    } else if (agent.kind === "CODEX" && bins.codexBin) {
      bin = bins.codexBin;
      args = ["exec", "--json", "-C", cwd, fullPrompt];
      parserKind = "codex";
    } else if (agent.kind === "PI" && bins.piBin) {
      bin = bins.piBin;
      args = ["-p", "--no-session", "--mode=json", "--cwd", cwd, fullPrompt];
      parserKind = "omp";
    } else if (bins.ompBin) {
      bin = bins.ompBin;
      const thinkingFlag = options?.thinkingEnabled ? "--thinking=medium" : "--thinking=off";
      args = ["-p", "--no-session", "--mode=json", thinkingFlag, "--cwd", cwd, fullPrompt];
      parserKind = "omp";
    } else {
      resolve({
        ok: false,
        fullText: "",
        error: `未在本机找到可执行 Agent CLI (${agent.displayName})，请检查 PATH。`,
      });
      return;
    }

    const child = spawn(bin, args, {
      cwd,
      env: CHILD_ENV,
      stdio: ["ignore", "pipe", "pipe"],
    });
    activeProcesses.set(runId, child);

    let lineBuf = "";
    let stderrBuf = "";
    let fullText = "";
    let thinkingBuf = "";
    let emittedThinkingCount = 0;
    const toolStartTimes = new Map();

    const summarizeToolArgs = (args) => {
      if (!args) return "";
      if (typeof args === "string") return args.slice(0, 80);
      if (typeof args === "object") {
        if (typeof args.command === "string") return `$ ${args.command}`.slice(0, 80);
        if (typeof args.path === "string") return args.path.slice(0, 80);
        if (typeof args.pattern === "string") return `/${args.pattern}/`.slice(0, 80);
        return JSON.stringify(args).slice(0, 80);
      }
      return String(args).slice(0, 80);
    };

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

    const handleJsonLine = (rawLine) => {
      const line = rawLine.trim();
      if (!line) return;
      let evt;
      try {
        evt = JSON.parse(line);
      } catch {
        // Non-JSON line (ignore verbose banner lines unless no JSON ever came)
        return;
      }

      if (parserKind === "omp") {
        if (evt.type === "message_update" && evt.assistantMessageEvent) {
          const ae = evt.assistantMessageEvent;
          if (ae.type === "thinking_delta" && ae.delta) {
            thinkingBuf += ae.delta;
            flushThinking(false);
          } else if (ae.type === "thinking_end") {
            flushThinking(true);
          } else if (ae.type === "text_delta" && ae.delta) {
            fullText += ae.delta;
            writeSse(res, { type: "content_delta", delta: ae.delta });
            onUpdateRun(0.72, fullText.slice(-110).replace(/\s+/g, " "));
          }
        } else if (evt.type === "tool_execution_start") {
          const toolName = evt.toolName || evt.name || "omp:tool";
          const tcId = evt.toolCallId || `tc_${toolName}_${Date.now()}`;
          toolStartTimes.set(tcId, Date.now());
          const argSummary = summarizeToolArgs(evt.args);
          writeSse(res, {
            type: "tool_call",
            toolCall: {
              id: tcId,
              toolName: `omp:${toolName}`,
              summary: argSummary || `调用 ${toolName}`,
              status: "running",
              durationMs: 0,
            },
          });
          onUpdateRun(0.55, `tool_call: ${toolName} ${argSummary}`);
        } else if (evt.type === "tool_execution_end") {
          const toolName = evt.toolName || evt.name || "omp:tool";
          const tcId = evt.toolCallId || `tc_${toolName}`;
          const startedMs = toolStartTimes.get(tcId);
          toolStartTimes.delete(tcId);
          const measuredMs = typeof evt.durationMs === "number" && evt.durationMs > 0
            ? Math.round(evt.durationMs)
            : (startedMs ? Math.max(1, Date.now() - startedMs) : 12);
          writeSse(res, {
            type: "tool_call",
            toolCall: {
              id: tcId,
              toolName: `omp:${toolName}`,
              summary: evt.isError ? `执行出错` : `执行完成`,
              status: evt.isError ? "blocked" : "success",
              durationMs: measuredMs,
            },
          });
        } else if (evt.type === "message_end" && evt.message?.role === "assistant" && !fullText) {
          const textParts = (evt.message.content || [])
            .filter((c) => c.type === "text" && c.text)
            .map((c) => c.text)
            .join("");
          if (textParts) {
            fullText = textParts;
            writeSse(res, { type: "content_delta", delta: textParts });
          }
        }
      } else if (parserKind === "claude") {
        if (evt.type === "assistant" && Array.isArray(evt.message?.content)) {
          for (const block of evt.message.content) {
            if (block.type === "thinking" && block.thinking) {
              writeSse(res, { type: "thinking_delta", step: block.thinking.slice(0, 180) });
            } else if (block.type === "tool_use") {
              writeSse(res, {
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
              const delta = block.text.startsWith(fullText) ? block.text.slice(fullText.length) : block.text;
              if (delta) {
                fullText += delta;
                writeSse(res, { type: "content_delta", delta });
                onUpdateRun(0.75, fullText.slice(-110).replace(/\s+/g, " "));
              }
            }
          }
        } else if (evt.type === "result" && typeof evt.result === "string" && !fullText) {
          fullText = evt.result;
          writeSse(res, { type: "content_delta", delta: evt.result });
        }
      } else if (parserKind === "codex") {
        if (evt.type === "item.completed" && evt.item) {
          const item = evt.item;
          if (item.type === "reasoning" && item.text) {
            writeSse(res, { type: "thinking_delta", step: item.text.slice(0, 180) });
          } else if (item.type === "command_execution") {
            writeSse(res, {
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
            fullText += item.text;
            writeSse(res, { type: "content_delta", delta: item.text });
            onUpdateRun(0.8, fullText.slice(-110).replace(/\s+/g, " "));
          }
        } else if (evt.type === "message" && evt.text) {
          fullText += evt.text;
          writeSse(res, { type: "content_delta", delta: evt.text });
        }
      }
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

// ---------------------------------------------------------------------------
// Live Multi-Source Pulse Feed (AI & 科技 / 金融市场 / 热议争议, 3-min cache)
// Sources:
//   - AI & 科技 : Hugging Face Daily Papers + GitHub AI Trending + Hacker News Top
//   - 金融市场  : 金十数据 7x24 + 东方财富 7x24 + Binance 实时加密行情
//   - 热议争议  : V2EX 实时热议 (去推广) + Hacker News Ask HN
// ---------------------------------------------------------------------------

let pulseCache = { fetchedAt: 0, stories: null };

function stripHtmlTags(str) {
  return String(str || "")
    .replace(/<br\s*\/?>/gi, " ")
    .replace(/<[^>]+>/g, "")
    .replace(/&nbsp;/g, " ")
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, "\"")
    .replace(/\s+/g, " ")
    .trim();
}

function formatAgeLabel(epochSec) {
  if (!epochSec) return "刚刚";
  const diffMin = Math.max(1, Math.round((Date.now() / 1000 - epochSec) / 60));
  if (diffMin < 60) return `${diffMin}m 前`;
  const hrs = Math.round(diffMin / 60);
  return hrs < 48 ? `${hrs}h 前` : `${Math.round(hrs / 24)}d 前`;
}

function extractBracketTitle(content) {
  const clean = stripHtmlTags(content);
  const m = clean.match(/^【([^】]+)】(.*)$/);
  if (m) return { title: m[1].trim(), body: m[2].trim() };
  return { title: clean.slice(0, 44), body: clean };
}

async function fetchJsonSafe(url, headers = {}, timeoutMs = 4500) {
  const res = await fetch(url, {
    signal: AbortSignal.timeout(timeoutMs),
    headers: {
      "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/537.36",
      ...headers,
    },
  });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return res.json();
}

async function fetchAiTechStories() {
  const out = [];
  const [hfRes, ghRes, hnRes] = await Promise.allSettled([
    fetchJsonSafe("https://huggingface.co/api/daily_papers?limit=2"),
    fetchJsonSafe("https://api.github.com/search/repositories?q=ai+agent+stars:>500&sort=updated&order=desc&per_page=2"),
    fetchJsonSafe("https://hacker-news.firebaseio.com/v0/topstories.json"),
  ]);

  if (hfRes.status === "fulfilled" && Array.isArray(hfRes.value)) {
    for (const item of hfRes.value.slice(0, 2)) {
      const p = item.paper || {};
      const title = item.title || p.title;
      if (!title) continue;
      const summary = stripHtmlTags(p.summary || "").slice(0, 140);
      const upvotes = Number(p.upvotes || item.numComments || 12);
      const arxivUrl = p.id ? `https://huggingface.co/papers/${p.id}` : "https://huggingface.co/papers";
      out.push({
        id: `hf_${p.id || crypto.randomBytes(3).toString("hex")}`,
        category: "AI & 科技",
        heat: `HF Paper · ${upvotes} 赞`,
        delta: "论文前沿",
        credibility: "实源 · HuggingFace",
        title,
        bullets: [
          summary ? `${summary}...` : "Hugging Face Daily Papers 今日精选前沿 AI 论文。",
          `arXiv ID: ${p.id || "latest"} · 原文：${arxivUrl}`,
        ],
        timeline: [
          ["今日", `入选 Hugging Face Daily Papers（arXiv:${p.id || "new"}）`],
          ["实时", "可点击下方一键交给本机 Agent 用简体中文精读方法与实验结论"],
        ],
        posPct: 68,
        neuPct: 24,
        negPct: 8,
        sparkPoints: [0.84, 0.72, 0.61, 0.48, 0.36, 0.25, 0.16],
        prompt: `请用简体中文精读并拆解这篇 Hugging Face 前沿论文的核心创新、方法架构与工程价值：${title} (${arxivUrl})`,
      });
    }
  }

  if (ghRes.status === "fulfilled" && Array.isArray(ghRes.value?.items)) {
    for (const repo of ghRes.value.items.slice(0, 1)) {
      const stars = Number(repo.stargazers_count || 0);
      const starLabel = stars >= 1000 ? `${(stars / 1000).toFixed(1)}K ★` : `${stars} ★`;
      out.push({
        id: `gh_${repo.id}`,
        category: "AI & 科技",
        heat: `GitHub · ${starLabel}`,
        delta: repo.language || "OpenSource",
        credibility: "实源 · GitHub",
        title: `${repo.full_name}：${(repo.description || "AI Agent 热门开源仓库").slice(0, 68)}`,
        bullets: [
          repo.description || "近期活跃更新的开源 AI Agent 项目。",
          `语言：${repo.language || "Multi"} · Stars ${stars.toLocaleString()} · Forks ${(repo.forks_count || 0).toLocaleString()}`,
          `仓库：${repo.html_url}`,
        ],
        timeline: [
          ["近期", `持续活跃迭代，累计获得 ${starLabel}`],
          ["实时", `主语言 ${repo.language || "混合"}，开源社区关注度居前`],
        ],
        posPct: 72,
        neuPct: 20,
        negPct: 8,
        sparkPoints: [0.80, 0.70, 0.58, 0.46, 0.34, 0.24, 0.14],
        prompt: `帮我分析 GitHub 热门项目 ${repo.full_name} (${repo.html_url}) 的核心架构、适用场景以及是否值得集成到我们的工作流中`,
      });
    }
  }

  if (hnRes.status === "fulfilled" && Array.isArray(hnRes.value)) {
    const topIds = hnRes.value.slice(0, 3);
    const items = await Promise.allSettled(
      topIds.map((id) => fetchJsonSafe(`https://hacker-news.firebaseio.com/v0/item/${id}.json`))
    );
    for (const r of items) {
      if (r.status !== "fulfilled" || !r.value?.title) continue;
      const it = r.value;
      const score = Number(it.score || 50);
      const comments = Number(it.descendants || 10);
      const domain = it.url ? (() => { try { return new URL(it.url).hostname.replace(/^www\./, ""); } catch { return "news.ycombinator.com"; } })() : "news.ycombinator.com";
      const age = formatAgeLabel(it.time);
      out.push({
        id: `hn_${it.id}`,
        category: "AI & 科技",
        heat: `HN · ${score} pts`,
        delta: `${comments} 评`,
        credibility: `实源 · ${domain}`,
        title: it.title,
        bullets: [
          `来源 ${domain} · 当前 ${score} 分 / ${comments} 条开发者评论（${age}）。`,
          it.url ? `原文链接：${it.url}` : `讨论帖：https://news.ycombinator.com/item?id=${it.id}`,
        ],
        timeline: [
          [age, `由 ${it.by || "开发者"} 提交并登上 Hacker News 首页`],
          ["实时", `社区已产生 ${comments} 条一手工程评论`],
        ],
        posPct: 58,
        neuPct: 27,
        negPct: 15,
        sparkPoints: [0.86, 0.74, 0.62, 0.52, 0.40, 0.28, 0.18],
        prompt: `请用简体中文深度解读这篇 Hacker News 热门技术文章的核心内容与工程启发：${it.title}${it.url ? ` (${it.url})` : ""}`,
      });
      if (out.length >= 4) break;
    }
  }
  return out;
}

async function fetchFinanceStories() {
  const out = [];
  const [j10Res, emRes, bnRes] = await Promise.allSettled([
    fetchJsonSafe("https://flash-api.jin10.com/get_flash_list?channel=-8200&vip=1", {
      "x-app-id": "bVBF4FyRTn5NJF5n",
      "x-version": "1.0.0",
    }),
    fetchJsonSafe(
      `https://np-listapi.eastmoney.com/comm/web/getFastNewsList?client=web&biz=web_724&fastColumn=102&sortEnd=&pageSize=4&req_trace=gb${Date.now()}`
    ),
    fetchJsonSafe(
      "https://api.binance.com/api/v3/ticker/24hr?symbols=%5B%22BTCUSDT%22,%22ETHUSDT%22,%22SOLUSDT%22%5D"
    ),
  ]);

  if (j10Res.status === "fulfilled" && Array.isArray(j10Res.value?.data)) {
    const flashes = j10Res.value.data.filter(
      (x) => !x.extras?.ad && x.data?.content && stripHtmlTags(x.data.content).length > 18
    );
    for (const fl of flashes.slice(0, 2)) {
      const { title, body } = extractBracketTitle(fl.data.content);
      const tStr = String(fl.time || "").slice(11, 16) || "实时";
      const isImp = Number(fl.important || 0) > 0;
      out.push({
        id: `j10_${fl.id}`,
        category: "金融市场",
        heat: isImp ? "金十重磅" : "金十 7×24",
        delta: tStr,
        credibility: "实源 · 金十数据",
        title,
        bullets: [
          body.slice(0, 130) + (body.length > 130 ? "..." : ""),
          `推送时间：${fl.time || "实时"} · 来源：金十全球宏观/市场快讯`,
        ],
        timeline: [
          [tStr, "金十数据 7×24 全球市场快讯实时推送"],
          ["影响", "点击下方可由 PC 智能体拆解产业链影响与资产估值分歧"],
        ],
        posPct: 52,
        neuPct: 30,
        negPct: 18,
        sparkPoints: [0.76, 0.68, 0.56, 0.48, 0.36, 0.28, 0.18],
        prompt: `请分析这条金十财经快讯对相关板块、美债/汇率或股市节奏的实质影响与潜在风险：${title}。详情：${body.slice(0, 400)}`,
      });
    }
  }

  if (emRes.status === "fulfilled" && Array.isArray(emRes.value?.data?.fastNewsList)) {
    for (const item of emRes.value.data.fastNewsList.slice(0, 2)) {
      const title = stripHtmlTags(item.title || "");
      const summary = stripHtmlTags(item.summary || "").replace(/^【[^】]+】/, "").trim();
      if (!title) continue;
      const tStr = String(item.showTime || "").slice(11, 16) || "实时";
      out.push({
        id: `em_${item.code || crypto.randomBytes(3).toString("hex")}`,
        category: "金融市场",
        heat: `东财 · ${item.pinglun_Num || 0} 评`,
        delta: tStr,
        credibility: "实源 · 东方财富",
        title,
        bullets: [
          summary.slice(0, 130) + (summary.length > 130 ? "..." : ""),
          `发布时间：${item.showTime || "实时"} · 分享 ${item.share || 0} 次`,
        ],
        timeline: [
          [tStr, "东方财富 7×24 股市/公告快讯实时入库"],
          ["追踪", `当前关联标的 ${(item.stockList || []).slice(0, 3).join(" / ") || "大盘与行业板块"}`],
        ],
        posPct: 55,
        neuPct: 28,
        negPct: 17,
        sparkPoints: [0.80, 0.72, 0.60, 0.50, 0.40, 0.32, 0.22],
        prompt: `请帮我深度解读这条东方财富快讯的财务与市场含义：${title}。摘要：${summary.slice(0, 350)}`,
      });
    }
  }

  if (bnRes.status === "fulfilled" && Array.isArray(bnRes.value) && bnRes.value.length > 0) {
    const lines = bnRes.value.map((tk) => {
      const sym = String(tk.symbol || "").replace("USDT", "");
      const price = Number(tk.lastPrice || 0);
      const pct = Number(tk.priceChangePercent || 0);
      const sign = pct >= 0 ? "+" : "";
      return `${sym} $${price.toLocaleString("en-US", { maximumFractionDigits: 2 })} (${sign}${pct.toFixed(2)}%)`;
    });
    const btc = bnRes.value.find((x) => x.symbol === "BTCUSDT") || bnRes.value[0];
    const btcPct = Number(btc.priceChangePercent || 0);
    const sign = btcPct >= 0 ? "+" : "";
    out.push({
      id: `bn_crypto_live`,
      category: "金融市场",
      heat: `BTC ${sign}${btcPct.toFixed(2)}%`,
      delta: "24h 实时",
      credibility: "实源 · Binance",
      title: `全球加密市场实时行情：${lines.join(" · ")}`,
      bullets: bnRes.value.map((tk) => {
        const sym = String(tk.symbol || "").replace("USDT", "");
        const last = Number(tk.lastPrice || 0).toLocaleString("en-US", { maximumFractionDigits: 2 });
        const high = Number(tk.highPrice || 0).toLocaleString("en-US", { maximumFractionDigits: 2 });
        const low = Number(tk.lowPrice || 0).toLocaleString("en-US", { maximumFractionDigits: 2 });
        const pct = Number(tk.priceChangePercent || 0);
        return `${sym}/USDT 现价 $${last}（24h ${pct >= 0 ? "+" : ""}${pct.toFixed(2)}%，区间 $${low} - $${high}）`;
      }),
      timeline: [
        ["24h", "Binance 现货主力交易对实时成交聚合"],
        ["实时", `BTC 当前 24h 涨跌幅 ${sign}${btcPct.toFixed(2)}%`],
      ],
      posPct: btcPct >= 0 ? 64 : 34,
      neuPct: 22,
      negPct: btcPct >= 0 ? 14 : 44,
      sparkPoints: btcPct >= 0 ? [0.80, 0.72, 0.64, 0.50, 0.42, 0.28, 0.16] : [0.22, 0.30, 0.42, 0.52, 0.64, 0.72, 0.80],
      prompt: `结合当前加密市场实时行情（${lines.join("，")}），分析短期关键支撑阻力位、宏观流动性驱动因素及风险控制建议`,
    });
  }

  return out;
}

async function fetchDebateStories() {
  const out = [];
  const [v2Res, askRes] = await Promise.allSettled([
    fetchJsonSafe("https://www.v2ex.com/api/topics/hot.json"),
    fetchJsonSafe("https://hacker-news.firebaseio.com/v0/askstories.json"),
  ]);

  if (v2Res.status === "fulfilled" && Array.isArray(v2Res.value)) {
    const blockedNodes = new Set(["promotions", "deals", "all4all", "free", "jobs"]);
    const topics = v2Res.value
      .filter((t) => t && t.title && !blockedNodes.has(t.node?.name))
      .slice(0, 3);
    for (const t of topics) {
      const replies = Number(t.replies || 0);
      const age = formatAgeLabel(t.created);
      const excerpt = stripHtmlTags(t.content || "").slice(0, 120);
      out.push({
        id: `v2_${t.id}`,
        category: "热议争议",
        heat: `V2EX · ${replies} 回复`,
        delta: t.node?.title || "热议",
        credibility: "实源 · V2EX",
        title: t.title,
        bullets: [
          excerpt ? `${excerpt}${excerpt.length >= 120 ? "..." : ""}` : `节点：${t.node?.title || "技术社区"} · 已有 ${replies} 条实时回复讨论。`,
          `发帖于 ${age} · 原帖：${t.url}`,
        ],
        timeline: [
          [age, `在 V2EX「${t.node?.title || "热议"}」节点发起讨论`],
          ["实时", `已登上全站今日热议榜，累计 ${replies} 条观点碰撞`],
        ],
        posPct: 44,
        neuPct: 26,
        negPct: 30,
        sparkPoints: [0.85, 0.76, 0.62, 0.48, 0.36, 0.24, 0.16],
        prompt: `帮我正反两面拆解 V2EX 今日热议话题的核心争议点与务实建议：「${t.title}」。原帖摘要：${excerpt}`,
      });
    }
  }

  if (askRes.status === "fulfilled" && Array.isArray(askRes.value)) {
    const ids = askRes.value.slice(0, 2);
    const items = await Promise.allSettled(
      ids.map((id) => fetchJsonSafe(`https://hacker-news.firebaseio.com/v0/item/${id}.json`))
    );
    for (const r of items) {
      if (r.status !== "fulfilled" || !r.value?.title) continue;
      const it = r.value;
      const age = formatAgeLabel(it.time);
      const comments = Number(it.descendants || 0);
      const score = Number(it.score || 0);
      const excerpt = stripHtmlTags(it.text || "").slice(0, 120);
      out.push({
        id: `hn_ask_${it.id}`,
        category: "热议争议",
        heat: `Ask HN · ${comments} 评`,
        delta: `${score} pts`,
        credibility: "实源 · Ask HN",
        title: it.title,
        bullets: [
          excerpt ? `${excerpt}...` : `Hacker News 社区热议问答，${score} 赞 / ${comments} 条回复。`,
          `发布于 ${age} · 链接：https://news.ycombinator.com/item?id=${it.id}`,
        ],
        timeline: [
          [age, `由 ${it.by || "开发者"} 发起 Ask HN 讨论`],
          ["实时", `已引发 ${comments} 条全球开发者观点交锋`],
        ],
        posPct: 42,
        neuPct: 28,
        negPct: 30,
        sparkPoints: [0.82, 0.70, 0.58, 0.46, 0.38, 0.28, 0.20],
        prompt: `请用简体中文总结这个 Ask HN 争议话题的核心分歧，并给出你的技术判断：${it.title} (${excerpt})`,
      });
    }
  }

  return out;
}

let pulseInflight = null;

async function fetchLivePulseStories(force = false) {
  const now = Date.now();
  if (!force && pulseCache.stories && now - pulseCache.fetchedAt < 3 * 60 * 1000) {
    return pulseCache.stories;
  }
  if (pulseInflight) return pulseInflight;

  pulseInflight = (async () => {
    try {
      const [aiStories, finStories, debateStories] = await Promise.all([
        fetchAiTechStories(),
        fetchFinanceStories(),
        fetchDebateStories(),
      ]);

      // Interleave across the 3 categories so "全部" view shows diverse live feeds right at the top!
      const merged = [];
      const maxLen = Math.max(aiStories.length, finStories.length, debateStories.length);
      for (let i = 0; i < maxLen; i++) {
        if (aiStories[i]) merged.push(aiStories[i]);
        if (finStories[i]) merged.push(finStories[i]);
        if (debateStories[i]) merged.push(debateStories[i]);
      }

      if (merged.length > 0) {
        pulseCache = { fetchedAt: Date.now(), stories: merged };
        persistedState.stats.totalPulseSyncs += 1;
        saveState();
        return merged;
      }
      return pulseCache.stories || [];
    } catch (err) {
      logWarn(`live pulse fetch fallback: ${err.message}`);
      return pulseCache.stories || [];
    } finally {
      pulseInflight = null;
    }
  })();
  return pulseInflight;
}

// ---------------------------------------------------------------------------
// Aurora Prompt Enhance & Artwork Metadata
// ---------------------------------------------------------------------------

function enhanceAuroraPromptLocally(prompt, style) {
  const base = (prompt || "").trim();
  const suffixMap = {
    电影摄影: "，anamorphic 85mm f/1.4 浅景深，冷青体积光与细腻胶片颗粒，IMAX 级动态范围",
    胶片暗调: "，Kodak Portra 800 暗调高反差，霓虹湿润反光，柔和光晕与电影级暗部层次",
    瑞士海报: "，国际瑞士网格排版美学，高对比留白，精确几何构成与印刷级锐利质感",
    "UI 概念": "，黑曜石微距磨砂玻璃界面，细腻 1px 高光边框，Apple 级工业设计光影",
    建筑极简: "，安藤忠雄式清水混凝土几何光束，自然天光切割阴影，极简构图",
  };
  const suffix = suffixMap[style] || suffixMap["电影摄影"];
  return base.includes("85mm") || base.includes("体积光") ? base : `${base}${suffix}`;
}

// ---------------------------------------------------------------------------
// HTTP Request Router
// ---------------------------------------------------------------------------

const server = http.createServer(async (req, res) => {
  const cors = corsHeaders(req);
  for (const [k, v] of Object.entries(cors)) {
    res.setHeader(k, v);
  }

  if (req.method === "OPTIONS") {
    res.writeHead(204);
    res.end();
    return;
  }

  let url;
  try {
    const rawHost = typeof req.headers.host === "string" && /^[a-zA-Z0-9.\-:\[\]]+$/.test(req.headers.host)
      ? req.headers.host
      : "localhost";
    url = new URL(req.url || "/", `http://${rawHost}`);
  } catch {
    return sendJson(res, 400, { error: "Invalid request URL or Host header" });
  }
  const pathname = url.pathname;

  // Serve Interactive Web Console HTML on root without requiring Bearer header (API calls still require Bearer token)
  if ((req.method === "GET" || req.method === "HEAD") && (pathname === "/" || pathname === "/index.html" || pathname === "/console")) {
    try {
      const html = fs.readFileSync(WEB_INDEX_FILE, "utf8");
      res.writeHead(200, {
        "Content-Type": "text/html; charset=utf-8",
        "Cache-Control": "no-cache",
      });
      res.end(req.method === "HEAD" ? undefined : html);
    } catch (err) {
      sendJson(res, 500, { error: "Web console asset missing: " + err.message });
    }
    return;
  }

  // Health endpoint (also verifies Bearer token)
  if (!checkAuth(req)) {
    return sendJson(res, 401, { error: "Unauthorized: invalid Pairing Bearer Token" });
  }

  try {
    // 1. GET /v1/health
    if (req.method === "GET" && pathname === "/v1/health") {
      const discovery = getDiscovery(url.searchParams.get("refresh") === "1");
      const modeHeader = req.headers["x-transport-mode"];
      const transportMode = modeHeader === "PLUGIN_WS" ? "PLUGIN_WS" : "HERDR";
      const hasMeso = fs.existsSync("/Applications/Meso.app/Contents/Helpers/meso") || Boolean(whichBin("meso"));
      return sendJson(res, 200, {
        status: "ok",
        transportMode,
        hostname: HOSTNAME,
        os: OS_SUMMARY,
        gatewayVersion: "2.2.0-web",
        lanIp: getLanIp(),
        port: PORT,
        codeRoot: CODE_ROOT,
        sttEngine: hasMeso ? "Apple Speech (Meso)" : "unavailable",
        computers: discovery.computers,
        agents: discovery.agents,
        workspaces: discovery.workspaces,
      });
    }

    // 1b. GET / POST /v1/config (Web Console live config management)
    if (req.method === "GET" && pathname === "/v1/config") {
      return sendJson(res, 200, {
        port: runtimeConfig.port,
        host: runtimeConfig.host,
        token: TOKEN,
        codeRoot: CODE_ROOT,
        configPath: CONFIG_FILE,
      });
    }
    if (req.method === "POST" && pathname === "/v1/config") {
      const body = await readJsonBody(req);
      const next = {};
      if (typeof body.token === "string" && body.token.trim().length >= 6) {
        next.token = body.token.trim();
      }
      if (typeof body.codeRoot === "string" && body.codeRoot.trim()) {
        next.codeRoot = body.codeRoot.trim();
      }
      if (body.port && Number(body.port) >= 1024 && Number(body.port) <= 65535) {
        next.port = Number(body.port);
      }
      saveRuntimeConfig(next);
      getDiscovery(true);
      logInfo(`配置已更新 (codeRoot=${CODE_ROOT}, port=${runtimeConfig.port})`);
      return sendJson(res, 200, {
        ok: true,
        message: next.port && next.port !== PORT
          ? "配置已保存，端口变更将在重启后台服务后生效"
          : "配置已保存并立即生效",
      });
    }

    // 1c. GET /v1/logs (Web Console live log viewer)
    if (req.method === "GET" && pathname === "/v1/logs") {
      return sendJson(res, 200, { lines: LOG_BUFFER.slice(-120) });
    }

    // 1d. Workspaces: list, add custom directory, remove custom directory
    if (req.method === "GET" && pathname === "/v1/workspaces") {
      const discovery = getDiscovery(url.searchParams.get("refresh") === "1");
      return sendJson(res, 200, {
        codeRoot: CODE_ROOT,
        workspaces: discovery.workspaces,
      });
    }

    if (req.method === "POST" && pathname === "/v1/workspaces") {
      const body = await readJsonBody(req);
      const rawPath = typeof body.path === "string" ? body.path.trim() : "";
      const createIfMissing = Boolean(body.createIfMissing);
      const initGit = Boolean(body.initGit);
      if (!rawPath) {
        return sendJson(res, 400, { error: "请输入文件夹名称或完整路径" });
      }

      // Allow short folder names like "my-app" to resolve directly under CODE_ROOT when creating
      let resolved;
      if (rawPath.startsWith("~") || path.isAbsolute(rawPath)) {
        resolved = path.resolve(expandHomePath(rawPath));
      } else {
        const safeRel = rawPath.replace(/^\/+/, "");
        const candidate = path.resolve(CODE_ROOT, safeRel);
        if (!candidate.startsWith(path.resolve(CODE_ROOT) + path.sep) && candidate !== path.resolve(CODE_ROOT)) {
          return sendJson(res, 400, { error: "非法目录路径，请使用合法文件夹名或绝对路径" });
        }
        resolved = candidate;
      }

      const blockedRoots = ["/", "/System", "/Library", "/usr", "/bin", "/sbin", "/etc", "/private", "/Applications", "/var"];
      const isBlockedPath = blockedRoots.some((root) =>
        root === "/" ? resolved === "/" : (resolved === root || resolved.startsWith(root + path.sep))
      );
      if (isBlockedPath && createIfMissing) {
        return sendJson(res, 400, { error: `出于安全限制，不能在该系统目录下新建文件夹：${resolved}` });
      }

      let exists = false;
      try {
        exists = fs.existsSync(resolved);
      } catch {
        exists = false;
      }

      let createdNewDir = false;
      if (!exists) {
        if (!createIfMissing) {
          return sendJson(res, 400, { error: `文件夹不存在：${resolved}` });
        }
        try {
          fs.mkdirSync(resolved, { recursive: true });
          createdNewDir = true;
        } catch (err) {
          return sendJson(res, 500, { error: `创建文件夹失败：${err.message}` });
        }
      }

      let isDirectory = false;
      try {
        isDirectory = fs.statSync(resolved).isDirectory();
      } catch {
        isDirectory = false;
      }
      if (!isDirectory) {
        return sendJson(res, 400, { error: `该路径不是文件夹：${resolved}` });
      }

      if (initGit && !fs.existsSync(path.join(resolved, ".git"))) {
        try {
          execFileSync("git", ["-C", resolved, "init", "-q"], {
            encoding: "utf8",
            timeout: 4000,
            env: CHILD_ENV,
            stdio: ["ignore", "pipe", "pipe"],
          });
        } catch (err) {
          logWarn(`git init 跳过 (${resolved}): ${err.message}`);
        }
      }

      const key = normalizePathKey(resolved);
      const customList = normalizeCustomWorkspaces(runtimeConfig.customWorkspaces || []);
      const providedName = typeof body.name === "string" ? body.name.trim() : "";
      const existing = customList.find((item) => normalizePathKey(item.path) === key);
      const finalName = providedName || (existing && existing.name) || path.basename(resolved) || resolved;
      const nextCustom = existing
        ? customList.map((item) =>
            normalizePathKey(item.path) === key ? { path: resolved, name: finalName } : item
          )
        : [...customList, { path: resolved, name: finalName }];

      saveRuntimeConfig({ customWorkspaces: nextCustom });
      const discovery = getDiscovery(true);
      const workspace =
        discovery.workspaces.find((w) => w.isCustom && normalizePathKey(w.path) === key) ||
        discovery.workspaces.find((w) => normalizePathKey(w.path) === key);
      logInfo(`${createdNewDir ? "已新建并添加" : "已添加"}工作区: ${finalName} (${resolved})`);
      return sendJson(res, 200, {
        ok: true,
        created: createdNewDir,
        workspace,
        workspaces: discovery.workspaces,
      });
    }

    const workspaceDeleteMatch = pathname.match(/^\/v1\/workspaces\/([^/]+)$/);
    if (req.method === "DELETE" && workspaceDeleteMatch) {
      const workspaceId = decodeURIComponent(workspaceDeleteMatch[1]);
      const customList = normalizeCustomWorkspaces(runtimeConfig.customWorkspaces || []);
      const nextCustom = customList.filter((item) => customWorkspaceId(item.path) !== workspaceId);
      if (nextCustom.length === customList.length) {
        return sendJson(res, 404, { error: "未找到该自定义工作区" });
      }
      saveRuntimeConfig({ customWorkspaces: nextCustom });
      const discovery = getDiscovery(true);
      logInfo(`已移除自定义工作区: ${workspaceId}`);
      return sendJson(res, 200, { ok: true, workspaces: discovery.workspaces });
    }

    // 1e. POST /v1/system/adb-reverse (Map USB Android device port 8787 -> Mac)
    if (req.method === "POST" && pathname === "/v1/system/adb-reverse") {
      const adbBin = whichBin("adb");
      if (!adbBin) {
        return sendJson(res, 404, { error: "本机未找到 adb 命令" });
      }
      try {
        const devOut = execFileSync(adbBin, ["devices"], { encoding: "utf8", timeout: 4000, env: CHILD_ENV });
        const serials = devOut
          .split("\n")
          .slice(1)
          .map((l) => l.trim().split(/\s+/))
          .filter((parts) => parts.length >= 2 && parts[1] === "device")
          .map((parts) => parts[0]);
        if (serials.length === 0) {
          return sendJson(res, 200, { ok: false, devices: [], message: "未检测到通过 USB 连接的 Android 设备" });
        }
        for (const s of serials) {
          execFileSync(adbBin, ["-s", s, "reverse", `tcp:${PORT}`, `tcp:${PORT}`], {
            encoding: "utf8",
            timeout: 4000,
            env: CHILD_ENV,
          });
        }
        logInfo(`adb reverse tcp:${PORT} 已绑定设备: ${serials.join(", ")}`);
        return sendJson(res, 200, {
          ok: true,
          devices: serials,
          message: `已为 ${serials.join(", ")} 绑定 USB 隧道 (127.0.0.1:${PORT})`,
        });
      } catch (err) {
        return sendJson(res, 500, { error: `adb reverse 失败: ${err.message}` });
      }
    }

    // 2. GET /v1/runs
    if (req.method === "GET" && pathname === "/v1/runs") {
      return sendJson(res, 200, {
        runs: getRunSnapshot(),
        approvals: persistedState.approvals,
        quotas: computeQuotas(),
      });
    }

    // 3. POST /v1/runs/:runId/cancel
    const cancelMatch = pathname.match(/^\/v1\/runs\/([^/]+)\/cancel$/);
    if (req.method === "POST" && cancelMatch) {
      const runId = decodeURIComponent(cancelMatch[1]);
      const child = activeProcesses.get(runId);
      if (child) {
        child.kill("SIGINT");
        setTimeout(() => {
          if (activeProcesses.has(runId)) {
            try { child.kill("SIGTERM"); } catch {}
          }
        }, 1200);
      }
      // Also expire/cancel any pending approval waiting on this run
      for (const apr of persistedState.approvals) {
        if (apr.runId === runId && apr.status === "PENDING") {
          apr.status = "EXPIRED";
          const waiter = pendingApprovalWaiters.get(apr.id);
          if (waiter) waiter.resolve({ decision: "deny", scope: "once" });
        }
      }
      saveState();
      upsertRun({
        id: runId,
        status: "blocked",
        logTail: "✕ 已由手机端发送 SIGINT 终止该 PC 后台任务",
      });
      return sendJson(res, 200, { ok: true, runId });
    }

    // 4. POST /v1/approvals/:approvalId/decision
    const decisionMatch = pathname.match(/^\/v1\/approvals\/([^/]+)\/decision$/);
    if (req.method === "POST" && decisionMatch) {
      const approvalId = decodeURIComponent(decisionMatch[1]);
      const body = await readJsonBody(req);
      const approve = body.decision === "approve";
      const scope = body.scope || "once";

      const approval = persistedState.approvals.find((a) => a.id === approvalId);
      if (!approval) {
        return sendJson(res, 404, { error: "审批记录不存在" });
      }
      if (approval.status !== "PENDING") {
        return sendJson(res, 409, { error: `审批已处理 (${approval.status})，无法重复执行`, status: approval.status });
      }

      // Atomically flip status BEFORE resolving waiter / spawning so concurrent approvals cannot double-execute
      approval.status = approve ? "APPROVED" : "DENIED";
      if (approve) persistedState.stats.totalShellApprovals += 1;
      saveState();
      logInfo(`审批决策 ${approvalId}: ${approve ? "APPROVED" : "DENIED"} (by ${body.deviceId || "unknown"})`);

      const waiter = pendingApprovalWaiters.get(approvalId);
      if (waiter) {
        waiter.resolve({ decision: approve ? "approve" : "deny", scope });
      } else if (approval.runId) {
        // Standalone test approval (created via /v1/approvals/test)
        if (approve) {
          const startedAt = Date.now();
          upsertRun({
            id: approval.runId,
            status: "running",
            progress: 0.55,
            logTail: `▶ 手机端已放行，正在执行: ${approval.commandPreview}`,
          });
          executeShellCommand(approval.runId, approval.commandPreview, approval.workspacePath).then((r) => {
            upsertRun({
              id: approval.runId,
              status: r.code === 0 ? "completed" : "blocked",
              progress: 1.0,
              elapsedLabel: formatElapsed(startedAt),
              logTail: (r.output.trim().split("\n").slice(-2).join(" | ") || `exit ${r.code}`).slice(0, 180),
            });
          });
        } else {
          upsertRun({
            id: approval.runId,
            status: "blocked",
            logTail: "✕ 已由手机端拒绝拦截，PC 现场已安全保留",
          });
        }
      }

      return sendJson(res, 200, { ok: true, approvalId, status: approve ? "APPROVED" : "DENIED" });
    }

    // 5. POST /v1/approvals/test (creates a real PC-side pending approval for lock-screen testing)
    if (req.method === "POST" && pathname === "/v1/approvals/test") {
      const body = await readJsonBody(req);
      const discovery = getDiscovery();
      const agent = discovery.agents.find((a) => a.id === body.agentId) || discovery.agents[0];
      const ws = discovery.workspaces.find((w) => w.id === body.workspaceId) || discovery.workspaces[0];
      const runId = `run_${crypto.randomBytes(4).toString("hex")}`;
      const approvalId = `apr_${crypto.randomBytes(4).toString("hex")}`;
      const isGit = fs.existsSync(path.join(ws.path, ".git"));
      const cmd = (typeof body.commandPreview === "string" && body.commandPreview.trim())
        ? body.commandPreview.trim()
        : (isGit ? "git status -sb && git log -n 2 --oneline" : "pwd && ls -la | head -n 12");

      const approval = {
        id: approvalId,
        runId,
        agentId: agent.id,
        agentName: agent.displayName,
        paneRef: ws.paneRef,
        workspacePath: ws.path,
        toolName: `${agent.kind.toLowerCase()}:bash`,
        title: `${agent.displayName} 请求在 ${ws.name} 执行终端检查`,
        commandPreview: cmd,
        riskLevel: "HIGH",
        scopes: ["shell:exec", ws.paneRef],
        expiresInSec: 180,
        requireBiometric: false,
        status: "PENDING",
      };
      persistedState.approvals.unshift(approval);
      upsertRun({
        id: runId,
        title: approval.title,
        agentName: agent.displayName,
        agentKind: agent.kind,
        computerName: HOSTNAME,
        workspaceName: ws.name,
        paneRef: ws.paneRef,
        command: cmd,
        status: "waiting_approval",
        progress: 0.35,
        startedAt: Date.now(),
        elapsedLabel: "00:00",
        logTail: "⏸ 等待 Android 端或锁屏通知一键批准...",
      });
      return sendJson(res, 200, approval);
    }

    // 6. GET /v1/pulse
    if (req.method === "GET" && pathname === "/v1/pulse") {
      const force = url.searchParams.get("refresh") === "1";
      const stories = await fetchLivePulseStories(force);
      return sendJson(res, 200, { stories, syncedAt: new Date().toISOString() });
    }

    // 7. POST /v1/aurora/enhance
    if (req.method === "POST" && pathname === "/v1/aurora/enhance") {
      const body = await readJsonBody(req);
      const enhanced = enhanceAuroraPromptLocally(body.prompt || "", body.style || "电影摄影");
      return sendJson(res, 200, { prompt: enhanced });
    }

    // 8. POST /v1/aurora/generate
    if (req.method === "POST" && pathname === "/v1/aurora/generate") {
      const body = await readJsonBody(req);
      persistedState.stats.totalAuroraRenders += 1;
      saveState();
      const kinds = ["obsidian", "rain", "monolith", "glass"];
      const seed = Math.floor(1000000 + Math.random() * 8999999);
      const artwork = {
        id: `art_${crypto.randomBytes(3).toString("hex")}`,
        title: `Aurora 渲染 #${persistedState.stats.totalAuroraRenders}`,
        style: body.style || "电影摄影",
        ratio: body.ratio || "1:1",
        seed,
        cfg: 6.5,
        steps: body.quality === "2K" ? 32 : 24,
        prompt: body.prompt || "",
        kind: kinds[persistedState.stats.totalAuroraRenders % kinds.length],
      };
      return sendJson(res, 200, artwork);
    }

    // 8b. POST /v1/voice/transcribe (Real on-device Apple Speech via Meso CLI + ffmpeg)
    if (req.method === "POST" && pathname === "/v1/voice/transcribe") {
      const rawBuf = await readRawBody(req);
      if (!rawBuf || rawBuf.length < 256) {
        return sendJson(res, 400, { error: "录音内容过短，请重试" });
      }
      const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "grok_voice_"));
      try { fs.chmodSync(tmpDir, 0o700); } catch {}
      const tmpId = `grok_voice_${Date.now()}_${crypto.randomBytes(3).toString("hex")}`;
      const ext = (url.searchParams.get("ext") || "m4a").replace(/[^a-z0-9]/gi, "").toLowerCase() || "m4a";
      const inFile = path.join(tmpDir, `${tmpId}.${ext}`);
      const wavFile = path.join(tmpDir, `${tmpId}.wav`);
      try {
        fs.writeFileSync(inFile, rawBuf, { mode: 0o600 });
        const ffmpegBin = whichBin("ffmpeg") || "/opt/homebrew/bin/ffmpeg";
        const mesoBin = fs.existsSync("/Applications/Meso.app/Contents/Helpers/meso")
          ? "/Applications/Meso.app/Contents/Helpers/meso"
          : whichBin("meso");

        if (!mesoBin) {
          return sendJson(res, 503, { error: "PC 端未找到语音转写引擎 (meso)" });
        }

        let targetAudio = inFile;
        if (ext.toLowerCase() !== "wav" && ffmpegBin) {
          execFileSync(ffmpegBin, ["-y", "-i", inFile, "-ar", "16000", "-ac", "1", wavFile], {
            env: CHILD_ENV,
            timeout: 10000,
            stdio: ["ignore", "pipe", "pipe"],
          });
          targetAudio = wavFile;
        }

        const sttRaw = execFileSync(mesoBin, ["transcribe", targetAudio, "--language", "zh", "--json"], {
          env: CHILD_ENV,
          timeout: 20000,
          encoding: "utf8",
          stdio: ["ignore", "pipe", "pipe"],
        });
        const parsed = JSON.parse(sttRaw.trim());
        const text = String(parsed.text || "").trim();
        logInfo(`语音转写完成 (${parsed.provider || "apple.speech"}): "${text.slice(0, 40)}"`);
        return sendJson(res, 200, {
          text,
          language: parsed.language || "zh-CN",
          provider: parsed.provider || "apple.speech",
        });
      } catch (err) {
        console.error("[gateway] transcribe failed:", err.message);
        return sendJson(res, 500, { error: `语音识别失败: ${err.message}` });
      } finally {
        try { fs.rmSync(tmpDir, { recursive: true, force: true }); } catch {}
      }
    }

    // 9. POST /v1/sessions/:sessionId/messages:stream (Real SSE streaming!)
    const streamMatch = pathname.match(/^\/v1\/sessions\/([^/]+)\/messages:stream$/);
    if (req.method === "POST" && streamMatch) {
      const body = await readJsonBody(req);
      const discovery = getDiscovery();
      const agent = discovery.agents.find((a) => a.id === body.agentId) || discovery.agents[0];
      const workspace = discovery.workspaces.find((w) => w.id === body.workspaceId) || discovery.workspaces[0];
      const runId = `run_${crypto.randomBytes(4).toString("hex")}`;
      const startedAt = Date.now();

      persistedState.stats.totalRuns += 1;

      res.writeHead(200, {
        "Content-Type": "text/event-stream; charset=utf-8",
        "Cache-Control": "no-cache, no-transform",
        Connection: "keep-alive",
      });

      let clientDisconnected = false;
      req.on("close", () => {
        clientDisconnected = true;
        const child = activeProcesses.get(runId);
        if (child && !res.writableEnded) {
          child.kill("SIGINT");
        }
      });

      const prompt = String(body.prompt || "").trim();
      const options = { ...(body.options || {}), attachments: body.attachments || [] };
      logInfo(`收到流式请求 [${agent.id}] @ ${workspace.name}: "${prompt.slice(0, 48)}"`);

      upsertRun({
        id: runId,
        title: prompt.slice(0, 32) || `${agent.displayName} 任务`,
        agentName: agent.displayName,
        agentKind: agent.kind,
        computerName: HOSTNAME,
        workspaceName: workspace.name,
        paneRef: workspace.paneRef,
        command: `${agent.kind.toLowerCase()} -p "${prompt.slice(0, 48)}"`,
        status: "running",
        progress: 0.15,
        startedAt,
        elapsedLabel: "00:00",
        logTail: `▶ 正在路由至本机 ${agent.displayName} (${workspace.name})...`,
      });

      writeSse(res, { type: "run_started", runId, agentId: agent.id });
      if (options.thinkingEnabled) {
        writeSse(res, {
          type: "thinking_delta",
          step: `已连接本机 ${HOSTNAME} · ${agent.displayName} (${agent.cliVersion})，工作区：${workspace.path}`,
        });
      }

      // Check if high-risk shell approval gate applies
      const approvalSpec =
        options.approvalPolicy !== "auto" ? detectApprovalCommand(prompt, workspace.path) : null;

      if (approvalSpec) {
        const approvalId = `apr_${crypto.randomBytes(4).toString("hex")}`;
        const approval = {
          id: approvalId,
          runId,
          agentId: agent.id,
          agentName: agent.displayName,
          paneRef: workspace.paneRef,
          workspacePath: workspace.path,
          toolName: `${agent.kind.toLowerCase()}:bash`,
          title: approvalSpec.title,
          commandPreview: approvalSpec.command,
          riskLevel: approvalSpec.riskLevel,
          scopes: [...approvalSpec.scopes, workspace.paneRef],
          expiresInSec: 180,
          requireBiometric: false,
          status: "PENDING",
        };
        persistedState.approvals.unshift(approval);
        upsertRun({
          id: runId,
          status: "waiting_approval",
          progress: 0.4,
          logTail: `⏸ 拦截高风险命令，等待手机一键放行: ${approvalSpec.command}`,
        });

        writeSse(res, { type: "approval_required", approval });

        const decision = await waitForApprovalDecision(approval, 180);
        if (clientDisconnected) {
          if (!res.writableEnded) res.end();
          return;
        }

        if (decision.decision !== "approve") {
          const reason = decision.decision === "expired" ? "审批已超时，已自动取消执行。" : "已按你的指令拒绝拦截该 PC 终端命令，本机文件未做任何修改。";
          upsertRun({
            id: runId,
            status: "blocked",
            progress: 1.0,
            elapsedLabel: formatElapsed(startedAt),
            logTail: `✕ ${reason}`,
          });
          writeSse(res, {
            type: "tool_call",
            toolCall: {
              id: `tc_${crypto.randomBytes(3).toString("hex")}`,
              toolName: approval.toolName,
              summary: `已拒绝执行：${approvalSpec.command}`,
              status: "denied",
              durationMs: 0,
            },
          });
          writeSse(res, { type: "content_delta", delta: reason });
          writeSse(res, { type: "run_completed", elapsedSec: Number(((Date.now() - startedAt) / 1000).toFixed(1)) });
          res.end();
          return;
        }

        // Approved! Execute the real shell command in workspacePath!
        upsertRun({
          id: runId,
          status: "running",
          progress: 0.7,
          logTail: `▶ 手机端已放行，正在执行: ${approvalSpec.command}`,
        });
        const cmdStart = Date.now();
        const cmdRes = await executeShellCommand(runId, approvalSpec.command, workspace.path);
        const cmdMs = Date.now() - cmdStart;

        writeSse(res, {
          type: "tool_call",
          toolCall: {
            id: `tc_${crypto.randomBytes(3).toString("hex")}`,
            toolName: approval.toolName,
            summary: `${approvalSpec.command} (exit ${cmdRes.code})`,
            status: cmdRes.code === 0 ? "success" : "blocked",
            durationMs: cmdMs,
          },
        });

        const trimmedOut = cmdRes.output.trim() || "(无标准输出)";
        const previewLine = trimmedOut.split("\n").slice(0, 2).join(" · ").slice(0, 140);
        const summaryMd =
          `已获手机端授权并在 **${workspace.name}** (\`${workspace.path}\`) 执行完成（退出码 \`${cmdRes.code}\`，耗时 ${cmdMs}ms）。\n\n` +
          `输出摘要：\`${previewLine}\`（完整终端回显已附在下方代码工件中，可点右上角展开全屏 Canvas 审阅）。`;

        writeSse(res, { type: "content_delta", delta: summaryMd });
        writeSse(res, {
          type: "code_artifact",
          artifact: {
            filename: "terminal-output.log",
            language: "bash",
            code: `$ ${approvalSpec.command}\n\n${trimmedOut.slice(0, 6000)}`,
          },
        });

        upsertRun({
          id: runId,
          status: cmdRes.code === 0 ? "completed" : "blocked",
          progress: 1.0,
          elapsedLabel: formatElapsed(startedAt),
          logTail: `✓ 已执行完成 (exit ${cmdRes.code}): ${trimmedOut.split("\n")[0]?.slice(0, 100) || "ok"}`,
        });

        writeSse(res, { type: "run_completed", elapsedSec: Number(((Date.now() - startedAt) / 1000).toFixed(1)) });
        res.end();
        return;
      }

      // Standard real PC Agent invocation (omp / claude / codex / pi)
      const result = await spawnAgentStream({
        agent,
        bins: discovery.bins,
        workspace,
        prompt,
        options,
        runId,
        res,
        onUpdateRun: (progress, tail) => {
          upsertRun({
            id: runId,
            status: "running",
            progress,
            logTail: tail || "正在流式输出...",
          });
        },
      });

      const elapsedSec = Number(((Date.now() - startedAt) / 1000).toFixed(1));
      if (result.ok) {
        const artifact = extractPrimaryCodeBlock(result.fullText);
        if (artifact) {
          writeSse(res, { type: "code_artifact", artifact });
        }
        upsertRun({
          id: runId,
          status: "completed",
          progress: 1.0,
          elapsedLabel: formatElapsed(startedAt),
          logTail: `✓ ${agent.displayName} 完成 (${elapsedSec}s)`,
        });
        writeSse(res, { type: "run_completed", elapsedSec });
      } else {
        upsertRun({
          id: runId,
          status: "blocked",
          progress: 1.0,
          elapsedLabel: formatElapsed(startedAt),
          logTail: `✕ ${result.error}`,
        });
        writeSse(res, { type: "error", message: result.error || "Agent 执行异常" });
      }
      if (!res.writableEnded) res.end();
      return;
    }

    sendJson(res, 404, { error: `Not Found: ${req.method} ${pathname}` });
  } catch (err) {
    console.error("[gateway] request error:", err);
    if (!res.headersSent) {
      sendJson(res, 500, { error: err.message || "Internal Gateway Error" });
    } else if (!res.writableEnded) {
      writeSse(res, { type: "error", message: err.message || "Stream error" });
      res.end();
    }
  }
});

server.listen(PORT, HOST, () => {
  const lanIp = getLanIp();
  const discovery = getDiscovery(true);
  const onlineAgents = discovery.agents.filter((a) => a.online).map((a) => `${a.id}(${a.cliVersion})`).join(", ");
  logInfo(`Grok Bot PC Agent Gateway v2.2 启动成功`);
  logInfo(`Web Console : http://127.0.0.1:${PORT}  |  http://${lanIp}:${PORT}`);
  logInfo(`Host        : ${HOSTNAME} (${OS_SUMMARY})`);
  logInfo(`Agents      : ${onlineAgents || "none"}`);
  logInfo(`Workspaces  : ${discovery.workspaces.length} found under ${CODE_ROOT}`);
});
