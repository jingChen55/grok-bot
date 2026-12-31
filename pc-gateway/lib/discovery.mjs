import os from "node:os";
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { execFileSync } from "node:child_process";

export function expandHomePath(input) {
  const raw = String(input || "").trim();
  if (!raw) return "";
  if (raw === "~") return os.homedir();
  if (raw.startsWith("~/") || raw.startsWith("~\\")) {
    return path.join(os.homedir(), raw.slice(2));
  }
  return raw;
}

export function normalizePathKey(input) {
  const resolved = path.resolve(String(input || ""));
  const trimmed = resolved.length > 1 ? resolved.replace(/[\\/]+$/, "") : resolved;
  return process.platform === "darwin" || process.platform === "win32"
    ? trimmed.toLowerCase()
    : trimmed;
}

export function normalizeCustomWorkspaces(input) {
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

export function customWorkspaceId(fullPath) {
  return `ws-custom-${crypto.createHash("sha1").update(normalizePathKey(fullPath)).digest("hex").slice(0, 8)}`;
}

export function getMacOsSummary() {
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

export function getLanIp() {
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

export function createDiscoveryService({
  extraPath,
  childEnv,
  computerId,
  hostname,
  osSummary,
  getCodeRoot,
  getCustomWorkspaces,
}) {
  function whichBin(name) {
    for (const dir of extraPath.split(":")) {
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
        env: childEnv,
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
        computerId,
        name,
        path: fullPath,
        gitBranch: branch,
        paneRef: `herdr:p_${shortHash}`,
        isCustom: Boolean(isCustom),
        gitDirty,
      });
    };

    for (const custom of getCustomWorkspaces() || []) {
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

    const codeRoot = getCodeRoot();
    try {
      const entries = fs.readdirSync(codeRoot, { withFileTypes: true });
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
        const fullPath = path.join(codeRoot, name);
        appendWorkspace(`ws-${index + 1}`, name, fullPath, false);
      });
    } catch {
      // fallback
    }

    if (list.length === 0) {
      list.push({
        id: "ws-1",
        computerId,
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
            id: computerId,
            name: hostname,
            os: osSummary,
            online: true,
            latencyMs: 6,
          },
        ],
      };
      lastDiscoveryAt = now;
    }
    return cachedDiscovery;
  }

  return { whichBin, getDiscovery };
}
