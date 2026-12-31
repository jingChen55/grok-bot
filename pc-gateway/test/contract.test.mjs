import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import net from "node:net";
import http from "node:http";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const SERVER_PATH = path.resolve(__dirname, "..", "server.mjs");

function getFreePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.unref();
    srv.on("error", reject);
    srv.listen(0, "127.0.0.1", () => {
      const { port } = srv.address();
      srv.close(() => resolve(port));
    });
  });
}

async function waitForServer(port, token, timeoutMs = 10_000) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    try {
      const res = await fetch(`http://127.0.0.1:${port}/v1/health`, {
        headers: { Authorization: `Bearer ${token}` },
      });
      if (res.ok) return;
    } catch {
      // retry
    }
    await new Promise((r) => setTimeout(r, 120));
  }
  throw new Error(`Gateway failed to start on port ${port} within ${timeoutMs}ms`);
}

function rawRequest({ port, method = "GET", reqPath = "/v1/health", headers = {} }) {
  return new Promise((resolve, reject) => {
    const req = http.request({ host: "127.0.0.1", port, method, path: reqPath, headers }, (res) => {
      let body = "";
      res.on("data", (c) => { body += c; });
      res.on("end", () => resolve({ status: res.statusCode, headers: res.headers, body }));
    });
    req.on("error", reject);
    req.end();
  });
}

test("pc-gateway HTTP contract", async (t) => {
  const tmpRoot = fs.mkdtempSync(path.join(__dirname, ".tmp-contract-"));
  const gatewayHome = path.join(tmpRoot, "home");
  const codeRoot = path.join(tmpRoot, "code");
  fs.mkdirSync(gatewayHome, { recursive: true });
  fs.mkdirSync(codeRoot, { recursive: true });

  const port = await getFreePort();
  const token = "contract_test_token_123456";
  const baseUrl = `http://127.0.0.1:${port}`;
  const authHeaders = {
    Authorization: `Bearer ${token}`,
    "Content-Type": "application/json",
  };

  let stderrBuf = "";
  const child = spawn(process.execPath, [SERVER_PATH], {
    env: {
      ...process.env,
      GROK_GATEWAY_HOME: gatewayHome,
      GROK_GATEWAY_HOST: "127.0.0.1",
      GROK_GATEWAY_PORT: String(port),
      GROK_GATEWAY_TOKEN: token,
      GROK_CODE_ROOT: codeRoot,
    },
    stdio: ["ignore", "pipe", "pipe"],
  });
  child.stderr.on("data", (c) => { stderrBuf += c.toString("utf8"); });

  t.after(() => {
    child.kill("SIGTERM");
    fs.rmSync(tmpRoot, { recursive: true, force: true });
  });

  await waitForServer(port, token);

  await t.test("serves web console HTML on / without auth", async () => {
    const res = await fetch(`${baseUrl}/`);
    assert.equal(res.status, 200);
    assert.match(res.headers.get("content-type") || "", /text\/html/);
    const html = await res.text();
    assert.ok(html.includes("<html") || html.includes("<!DOCTYPE html"));
  });

  await t.test("enforces Bearer auth and returns health discovery payload", async () => {
    const unauth = await fetch(`${baseUrl}/v1/health`);
    assert.equal(unauth.status, 401);

    const wrong = await fetch(`${baseUrl}/v1/health`, {
      headers: { Authorization: "Bearer wrong_token" },
    });
    assert.equal(wrong.status, 401);

    const ok = await fetch(`${baseUrl}/v1/health`, { headers: authHeaders });
    assert.equal(ok.status, 200);
    const data = await ok.json();
    assert.equal(data.status, "ok");
    assert.equal(data.port, port);
    assert.equal(data.codeRoot, codeRoot);
    assert.ok(Array.isArray(data.computers));
    assert.ok(Array.isArray(data.agents));
    assert.ok(Array.isArray(data.workspaces));
  });

  await t.test("applies local-only CORS and survives malformed Host/URL", async () => {
    const localOrigin = "http://127.0.0.1:5173";
    const localRes = await fetch(`${baseUrl}/v1/health`, {
      headers: { ...authHeaders, Origin: localOrigin },
    });
    assert.equal(localRes.headers.get("access-control-allow-origin"), localOrigin);

    const evilRes = await fetch(`${baseUrl}/v1/health`, {
      headers: { ...authHeaders, Origin: "https://evil.example" },
    });
    assert.equal(evilRes.headers.get("access-control-allow-origin"), null);

    const badUrl = await rawRequest({
      port,
      reqPath: "http://[::1",
      headers: { Host: "evil host / bad", Authorization: `Bearer ${token}` },
    });
    assert.equal(badUrl.status, 400);

    const stillAlive = await fetch(`${baseUrl}/v1/health`, { headers: authHeaders });
    assert.equal(stillAlive.status, 200);
  });

  await t.test("reads and updates runtime config", async () => {
    const getRes = await fetch(`${baseUrl}/v1/config`, { headers: authHeaders });
    assert.equal(getRes.status, 200);
    const cfg = await getRes.json();
    assert.equal(cfg.port, port);
    assert.equal(cfg.codeRoot, codeRoot);

    const postRes = await fetch(`${baseUrl}/v1/config`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({ codeRoot }),
    });
    assert.equal(postRes.status, 200);
    const saved = await postRes.json();
    assert.equal(saved.ok, true);
    assert.ok(fs.existsSync(path.join(gatewayHome, "config.json")));
  });

  await t.test("creates, lists, guards, and deletes workspaces", async () => {
    const blocked = await fetch(`${baseUrl}/v1/workspaces`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({ path: "/System/forbidden-test", createIfMissing: true }),
    });
    assert.equal(blocked.status, 400);

    const newRepo = path.join(codeRoot, "demo-project");
    const created = await fetch(`${baseUrl}/v1/workspaces`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({
        path: newRepo,
        name: "demo-project",
        createIfMissing: true,
        initGit: true,
      }),
    });
    assert.equal(created.status, 200);
    const createdBody = await created.json();
    assert.equal(createdBody.ok, true);
    assert.equal(createdBody.created, true);
    assert.ok(fs.existsSync(path.join(newRepo, ".git")));
    const wsId = createdBody.workspace.id;

    const listRes = await fetch(`${baseUrl}/v1/workspaces`, { headers: authHeaders });
    assert.equal(listRes.status, 200);
    const listBody = await listRes.json();
    assert.ok(listBody.workspaces.some((w) => w.id === wsId));

    const delRes = await fetch(`${baseUrl}/v1/workspaces/${encodeURIComponent(wsId)}`, {
      method: "DELETE",
      headers: authHeaders,
    });
    assert.equal(delRes.status, 200);
  });

  await t.test("enforces approval state machine (200 -> 409 replay -> 404 unknown)", async () => {
    const unknown = await fetch(`${baseUrl}/v1/approvals/appr_nonexistent/decision`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({ decision: "APPROVE" }),
    });
    assert.equal(unknown.status, 404);

    const created = await fetch(`${baseUrl}/v1/approvals/test`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({ commandPreview: "echo contract-test" }),
    });
    assert.equal(created.status, 200);
    const createdBody = await created.json();
    const approvalId = createdBody.id;
    assert.equal(createdBody.status, "PENDING");

    const first = await fetch(`${baseUrl}/v1/approvals/${approvalId}/decision`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({ decision: "APPROVE" }),
    });
    assert.equal(first.status, 200);

    const replay = await fetch(`${baseUrl}/v1/approvals/${approvalId}/decision`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({ decision: "APPROVE" }),
    });
    assert.equal(replay.status, 409);
  });

  await t.test("returns runs, logs, aurora prompt enhancement, and 404 on unknown route", async () => {
    const runsRes = await fetch(`${baseUrl}/v1/runs`, { headers: authHeaders });
    assert.equal(runsRes.status, 200);
    const runsData = await runsRes.json();
    assert.ok(Array.isArray(runsData.runs));
    assert.ok(Array.isArray(runsData.approvals));
    assert.ok(Array.isArray(runsData.quotas));

    const logsRes = await fetch(`${baseUrl}/v1/logs`, { headers: authHeaders });
    assert.equal(logsRes.status, 200);
    const logsData = await logsRes.json();
    assert.ok(Array.isArray(logsData.lines));

    const enhanceRes = await fetch(`${baseUrl}/v1/aurora/enhance`, {
      method: "POST",
      headers: authHeaders,
      body: JSON.stringify({ prompt: "赛博朋克雨夜", style: "电影摄影" }),
    });
    assert.equal(enhanceRes.status, 200);
    const enhanceData = await enhanceRes.json();
    assert.ok(enhanceData.prompt.includes("赛博朋克雨夜"));

    const notFound = await fetch(`${baseUrl}/v1/does-not-exist`, { headers: authHeaders });
    assert.equal(notFound.status, 404);
  });

  assert.equal(stderrBuf, "", `Unexpected server stderr: ${stderrBuf}`);
});
