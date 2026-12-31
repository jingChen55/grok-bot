import test from "node:test";
import assert from "node:assert/strict";
import os from "node:os";
import path from "node:path";

import { stripHtmlTags, extractBracketTitle } from "../lib/pulse.mjs";
import {
  expandHomePath,
  normalizeCustomWorkspaces,
  customWorkspaceId,
} from "../lib/discovery.mjs";
import {
  extractPrimaryCodeBlock,
  detectApprovalCommand,
  buildEnhancedPrompt,
  resolveAgentCommand,
} from "../lib/agent-runner.mjs";

test("pulse text helpers strip HTML and extract bracket title", () => {
  assert.equal(stripHtmlTags("<b>Hello</b><br/>World &amp; &quot;AI&quot;"), 'Hello World & "AI"');
  const parsed = extractBracketTitle("【重磅快讯】美联储维持利率不变");
  assert.equal(parsed.title, "重磅快讯");
  assert.equal(parsed.body, "美联储维持利率不变");
});

test("discovery path helpers expand home and deduplicate custom workspaces", () => {
  assert.equal(expandHomePath("~/code/demo"), path.join(os.homedir(), "code/demo"));
  const normalized = normalizeCustomWorkspaces([
    { path: "/tmp/demo-a/", name: "A" },
    { path: "/tmp/demo-a", name: "Duplicate" },
    { path: "   " },
  ]);
  assert.equal(normalized.length, 1);
  assert.equal(normalized[0].name, "A");
  assert.match(customWorkspaceId("/tmp/demo-a"), /^ws-custom-[0-9a-f]{8}$/);
});

test("agent-runner pure helpers extract code blocks, detect approvals, and resolve CLIs", () => {
  const md = "```ts\nconst answer = 42;\nconsole.log(answer);\n```";
  const block = extractPrimaryCodeBlock(md);
  assert.equal(block.filename, "artifact.ts");
  assert.equal(block.language, "ts");

  const explicit = detectApprovalCommand("/run git status -sb", process.cwd());
  assert.equal(explicit.command, "git status -sb");
  assert.equal(detectApprovalCommand("普通聊天问题", process.cwd()), null);

  const enhanced = buildEnhancedPrompt("检查代码", ["a.ts"], { style: { directness: 0.9, depth: 0.8 } });
  assert.ok(enhanced.includes("检查代码"));
  assert.ok(enhanced.includes("1. a.ts"));

  const codexSpec = resolveAgentCommand(
    { kind: "CODEX" },
    { codexBin: "/usr/local/bin/codex" },
    "/tmp",
    "hi",
    {}
  );
  assert.equal(codexSpec.parserKind, "codex");
  assert.equal(codexSpec.bin, "/usr/local/bin/codex");
  assert.equal(resolveAgentCommand({ kind: "CODEX" }, {}, "/tmp", "hi", {}), null);
});
