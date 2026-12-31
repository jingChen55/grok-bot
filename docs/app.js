const REPO = "jingChen55/grok-bot";
const ALTSTORE_URL = `https://raw.githubusercontent.com/${REPO}/main/altstore-source.json`;

const I18N = {
  zh: {
    navDownloads: "客户端下载",
    navArch: "工作原理",
    navStart: "快速上手",
    latestLabel: "最新版本",
    heroTitle: "在手机上直接操控本机编程智能体",
    heroLead:
      "Grok Bot 通过零依赖的本地 PC 网关，将 Mac / Linux 上的 omp、Claude Code、Codex 与 pi 直接桥接到你的 iPhone、Android 和 macOS 客户端。代码不出内网，高危命令一键审批。",
    ctaDownload: "下载客户端",
    ctaReleases: "查看所有发布版",
    copyBtn: "复制",
    copiedBtn: "已复制",
    tabChat: "流式对话",
    tabApproval: "高危审批",
    tabWorkspace: "工作区切换",
    simPrompt: "/codex 检查 pc-gateway 鉴权和 CORS 策略并补测试",
    simApprovalTitle: "待审批高危命令",
    simApproveBtn: "批准执行",
    simDenyBtn: "拒绝拦截",
    simNewWs: "+ 新建本地文件夹并 git init",
    dlHeading: "四端原生客户端与本地网关",
    dlDesc:
      "所有安装包均由 GitHub Actions 自动构建并附带 SHA256SUMS 校验清单，安装后支持应用内自动检查更新。",
    dlAndroidSub: "Jetpack Compose 原生客户端，使用固定发布证书签名，支持应用内直接覆盖更新。",
    dlIosSub: "SwiftUI 原生客户端，支持 SideStore 无线自动更新源或 Sideloadly 安装。",
    dlMacSub: "Apple Silicon 与 Intel 通用二进制，支持自动下载、备份旧版并平滑重启更新。",
    dlGwSub: "零依赖 Node.js 后台守护服务（launchd / systemd），自带本机 Web 配置与实时日志面板。",
    dlApk: "下载 Android APK",
    dlIpa: "下载 iOS IPA",
    copySideStore: "复制 SideStore 源",
    dlMac: "下载 macOS 应用",
    dlTar: "下载源码归档",
    copyOneLiner: "复制一键安装命令",
    archHeading: "本地优先的协议边界",
    archDesc:
      "不经过第三方中转服务器。手机只连接你自己电脑上的 8787 端口，所有审批状态、工作区目录和终端进程均由本机守护进程托管。",
    arch1Title: "移动端与桌面控制端",
    arch1Desc: "Android、iOS/iPadOS 与 macOS 共用同一套网关协议与会话交互模型。",
    arch1Li1: "实时 SSE 流式渲染思考过程、工具调用与代码画布",
    arch1Li2: "支持语音直控、工作区搜索与远程新建 Git 仓库",
    arch2Title: "本机 PC Agent Gateway",
    arch2Desc: "纯 Node.js ESM 模块化网关，无需 npm install，安装为系统常驻后台服务。",
    arch2Li1: "Bearer Token 鉴权、本机白名单 CORS 与审批防重放状态机",
    arch2Li2: "60 秒命令超时熔断与 256KB 输出上限保护",
    arch3Title: "本机编程智能体",
    arch3Desc: "自动探测本机 PATH 中已安装的 CLI 并统一流式事件格式。",
    arch3Li1: "支持 omp、Claude Code、Codex CLI、pi 与 herdr",
    arch3Li2: "直接读写本机代码目录，不上传私有源码",
    startHeading: "三步完成部署",
    startDesc: "在 Mac 或 Linux 上启动一次网关后，电脑开机即自动常驻运行。",
    step1Title: "在电脑上安装常驻网关",
    step1Desc: "安装脚本会自动生成随机访问令牌并注册 launchd / systemd 后台服务。",
    step2Title: "查看局域网地址与令牌",
    step2Desc: "随时在终端查看状态、实时日志或执行在线升级。",
    step3Title: "在手机端配对连接",
    step3Desc: "填入局域网地址或 Tailscale IP 与 Bearer Token，USB 连接 Android 时可执行端口转发。",
    protocolDoc: "网关协议文档",
  },
  en: {
    navDownloads: "Downloads",
    navArch: "Architecture",
    navStart: "Quick start",
    latestLabel: "Latest release",
    heroTitle: "Control your local PC coding agents from your phone",
    heroLead:
      "Grok Bot bridges omp, Claude Code, Codex, and pi on your Mac or Linux machine to native iPhone, Android, and macOS clients over LAN or Tailscale. Source stays local; risky shell commands pause for one-tap approval.",
    ctaDownload: "Download apps",
    ctaReleases: "All releases",
    copyBtn: "Copy",
    copiedBtn: "Copied",
    tabChat: "Live stream",
    tabApproval: "Approval",
    tabWorkspace: "Workspaces",
    simPrompt: "/codex Audit pc-gateway auth and CORS rules, then add contract tests",
    simApprovalTitle: "High-risk shell approval",
    simApproveBtn: "Approve",
    simDenyBtn: "Deny",
    simNewWs: "+ Create local folder with git init",
    dlHeading: "Native clients and local gateway",
    dlDesc:
      "Every release is built automatically by GitHub Actions with SHA256SUMS verification and in-app update checks.",
    dlAndroidSub: "Native Jetpack Compose app signed with a persistent release key for seamless in-place updates.",
    dlIosSub: "Native SwiftUI app for iPhone and iPad. Install via SideStore wireless source or Sideloadly.",
    dlMacSub: "Universal binary for Apple Silicon and Intel with automatic backup and relaunch updates.",
    dlGwSub: "Zero-dependency Node.js daemon (launchd / systemd) with a built-in local Web Console and log viewer.",
    dlApk: "Download Android APK",
    dlIpa: "Download iOS IPA",
    copySideStore: "Copy SideStore source",
    dlMac: "Download macOS app",
    dlTar: "Download tarball",
    copyOneLiner: "Copy install command",
    archHeading: "Local-first protocol boundary",
    archDesc:
      "No cloud relay. Your phone talks directly to port 8787 on your own computer, where approvals, workspaces, and agent processes live.",
    arch1Title: "Mobile and desktop clients",
    arch1Desc: "Android, iOS/iPadOS, and macOS share one gateway contract and session state model.",
    arch1Li1: "Live SSE streaming for reasoning steps, tool calls, and code artifacts",
    arch1Li2: "Voice input, workspace search, and remote Git repository creation",
    arch2Title: "Local PC Agent Gateway",
    arch2Desc: "Modular Node.js ESM service with zero npm dependencies, installed as a background daemon.",
    arch2Li1: "Bearer token auth, local-only CORS allowlist, and anti-replay approval state machine",
    arch2Li2: "60-second shell timeout and 256KB output cap",
    arch3Title: "Local coding agents",
    arch3Desc: "Detects installed CLIs from your PATH and normalizes their JSON event streams.",
    arch3Li1: "Works with omp, Claude Code, Codex CLI, pi, and herdr",
    arch3Li2: "Reads and edits local repos directly without uploading private code",
    startHeading: "Three steps to run",
    startDesc: "Install once on macOS or Linux and keep the gateway running in the background.",
    step1Title: "Install the background gateway",
    step1Desc: "Generates a random Bearer token and registers launchd or systemd automatically.",
    step2Title: "Check status or upgrade",
    step2Desc: "Inspect LAN address, live logs, or pull the latest gateway release from the CLI.",
    step3Title: "Pair your phone",
    step3Desc: "Enter your LAN or Tailscale address and token, or forward port 8787 over USB for Android.",
    protocolDoc: "Protocol spec",
  },
};

let currentLang = "zh";

function applyLanguage(lang) {
  currentLang = lang;
  const dict = I18N[lang] || I18N.zh;
  document.documentElement.lang = lang === "zh" ? "zh-CN" : "en";
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const key = el.getAttribute("data-i18n");
    if (dict[key]) el.textContent = dict[key];
  });
  const toggle = document.getElementById("langToggle");
  if (toggle) toggle.textContent = lang === "zh" ? "EN" : "中文";
}

async function copyText(text, button) {
  try {
    await navigator.clipboard.writeText(text);
    const prev = button.textContent;
    button.textContent = I18N[currentLang].copiedBtn;
    setTimeout(() => {
      button.textContent = prev;
    }, 1600);
  } catch {
    window.prompt("Copy:", text);
  }
}

function initTabs() {
  const tabs = document.querySelectorAll(".stage-tab");
  const panes = document.querySelectorAll(".sim-pane");
  tabs.forEach((tab) => {
    tab.addEventListener("click", () => {
      const target = tab.getAttribute("data-tab");
      tabs.forEach((t) => t.setAttribute("aria-selected", String(t === tab)));
      panes.forEach((p) => p.classList.toggle("active", p.getAttribute("data-pane") === target));
    });
  });

  const simTerminal = document.getElementById("simTerminal");
  const simApprove = document.getElementById("simApprove");
  const simDeny = document.getElementById("simDeny");
  if (simApprove && simTerminal) {
    simApprove.addEventListener("click", () => {
      simTerminal.textContent =
        currentLang === "zh"
          ? "[200 OK] 已批准执行 apr_6c3b0a10\n## main...origin/main\nTo github.com:jingChen55/grok-bot.git\n * [new tag] v1.1.3 -> v1.1.3"
          : "[200 OK] Approved apr_6c3b0a10\n## main...origin/main\nTo github.com:jingChen55/grok-bot.git\n * [new tag] v1.1.3 -> v1.1.3";
    });
  }
  if (simDeny && simTerminal) {
    simDeny.addEventListener("click", () => {
      simTerminal.textContent =
        currentLang === "zh"
          ? "[200 OK] 已拒绝拦截 apr_6c3b0a10，未执行任何终端命令。"
          : "[200 OK] Denied apr_6c3b0a10. Command blocked before execution.";
    });
  }

  const wsOutput = document.getElementById("wsOutput");
  const wsItems = document.querySelectorAll(".ws-item");
  wsItems.forEach((item) => {
    item.addEventListener("click", () => {
      wsItems.forEach((w) => w.classList.remove("selected"));
      item.classList.add("selected");
      const id = item.getAttribute("data-ws");
      if (!wsOutput) return;
      if (id === "new-workspace") {
        wsOutput.textContent =
          currentLang === "zh"
            ? "POST /v1/workspaces -> 已在 ~/code 下新建目录并初始化 Git 仓库"
            : "POST /v1/workspaces -> Created folder under ~/code and ran git init";
      } else {
        wsOutput.textContent =
          currentLang === "zh"
            ? `当前上下文已切换至 ~/code/${id}`
            : `Active workspace switched to ~/code/${id}`;
      }
    });
  });
}

function formatSize(bytes) {
  if (!bytes || bytes <= 0) return "";
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

async function hydrateLatestRelease() {
  try {
    const res = await fetch(`https://api.github.com/repos/${REPO}/releases/latest`, {
      headers: { Accept: "application/vnd.github+json" },
    });
    if (!res.ok) return;
    const rel = await res.json();
    const tag = rel.tag_name;
    if (!tag) return;

    const verEl = document.getElementById("latestVersion");
    const pill = document.getElementById("releasePill");
    if (verEl) verEl.textContent = tag;
    if (pill && rel.html_url) pill.href = rel.html_url;

    const assets = Array.isArray(rel.assets) ? rel.assets : [];
    const bindAsset = (matcher, linkId, metaId, suffix) => {
      const asset = assets.find((a) => matcher(a.name || ""));
      if (!asset) return;
      const link = document.getElementById(linkId);
      const meta = document.getElementById(metaId);
      if (link) link.href = asset.browser_download_url;
      if (meta && asset.size) meta.textContent = `${suffix} · ${formatSize(asset.size)}`;
    };

    bindAsset((n) => n.endsWith(".apk"), "androidDl", "androidMeta", "APK");
    bindAsset((n) => n.endsWith(".ipa"), "iosDl", "iosMeta", "IPA");
    bindAsset((n) => n.endsWith(".zip") && n.includes("macOS"), "macDl", "macMeta", "ZIP");
    bindAsset((n) => n.endsWith(".tar.gz"), "gwDl", "gwMeta", "TAR.GZ");
  } catch {
    // Keep static v1.1.3 fallback URLs when rate-limited or offline
  }
}

document.addEventListener("DOMContentLoaded", () => {
  initTabs();
  hydrateLatestRelease();

  const langToggle = document.getElementById("langToggle");
  if (langToggle) {
    langToggle.addEventListener("click", () => {
      applyLanguage(currentLang === "zh" ? "en" : "zh");
    });
  }

  document.querySelectorAll("[data-copy]").forEach((btn) => {
    btn.addEventListener("click", () => {
      const id = btn.getAttribute("data-copy");
      const target = document.getElementById(id);
      if (target) copyText(target.textContent.trim(), btn);
    });
  });

  const altBtn = document.getElementById("copyAltSource");
  if (altBtn) {
    altBtn.addEventListener("click", () => copyText(ALTSTORE_URL, altBtn));
  }
});
