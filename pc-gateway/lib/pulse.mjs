import crypto from "node:crypto";

export function stripHtmlTags(str) {
  return String(str || "")
    .replace(/<br\s*\/?>/gi, " ")
    .replace(/<[^>]+>/g, "")
    .replace(/&nbsp;/g, " ")
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, "\"")
    .replace(/\s+/g, " ")
    .trim();
}

export function formatAgeLabel(epochSec) {
  if (!epochSec) return "刚刚";
  const diffMin = Math.max(1, Math.round((Date.now() / 1000 - epochSec) / 60));
  if (diffMin < 60) return `${diffMin}m 前`;
  const hrs = Math.round(diffMin / 60);
  return hrs < 48 ? `${hrs}h 前` : `${Math.round(hrs / 24)}d 前`;
}

export function extractBracketTitle(content) {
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
      id: "bn_crypto_live",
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

export function createPulseService({ onSync, logWarn }) {
  let pulseCache = { fetchedAt: 0, stories: null };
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

        const merged = [];
        const maxLen = Math.max(aiStories.length, finStories.length, debateStories.length);
        for (let i = 0; i < maxLen; i++) {
          if (aiStories[i]) merged.push(aiStories[i]);
          if (finStories[i]) merged.push(finStories[i]);
          if (debateStories[i]) merged.push(debateStories[i]);
        }

        if (merged.length > 0) {
          pulseCache = { fetchedAt: Date.now(), stories: merged };
          onSync?.();
          return merged;
        }
        return pulseCache.stories || [];
      } catch (err) {
        logWarn?.(`live pulse fetch fallback: ${err.message}`);
        return pulseCache.stories || [];
      } finally {
        pulseInflight = null;
      }
    })();
    return pulseInflight;
  }

  return { fetchLivePulseStories };
}
