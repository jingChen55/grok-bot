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
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { createPulseService } from "./lib/pulse.mjs";
import {
  expandHomePath,
  normalizePathKey,
  normalizeCustomWorkspaces,
  customWorkspaceId,
  getMacOsSummary,
  getLanIp,
  createDiscoveryService,
} from "./lib/discovery.mjs";
import {
  extractPrimaryCodeBlock,
  detectApprovalCommand,
  createAgentRunner,
} from "./lib/agent-runner.mjs";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const CONFIG_DIR = process.env.GROK_GATEWAY_HOME || path.join(os.homedir(), ".grok-bot-gateway");
const CONFIG_FILE = path.join(CONFIG_DIR, "config.json");
const WEB_INDEX_FILE = path.join(__dirname, "public", "index.html");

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

const HOSTNAME = os.hostname();
const OS_SUMMARY = getMacOsSummary();
const COMPUTER_ID = "mac-local";

const { whichBin, getDiscovery } = createDiscoveryService({
  extraPath: EXTRA_PATH,
  childEnv: CHILD_ENV,
  computerId: COMPUTER_ID,
  hostname: HOSTNAME,
  osSummary: OS_SUMMARY,
  getCodeRoot: () => CODE_ROOT,
  getCustomWorkspaces: () => runtimeConfig.customWorkspaces,
});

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

const { executeShellCommand, spawnAgentStream } = createAgentRunner({
  childEnv: CHILD_ENV,
  activeProcesses,
  writeSse,
});

const { fetchLivePulseStories } = createPulseService({
  onSync: () => {
    persistedState.stats.totalPulseSyncs += 1;
    saveState();
  },
  logWarn,
});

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
