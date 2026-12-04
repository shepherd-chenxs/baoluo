/**
 * 执行草案：把「聊了半天」压成一张能确认的方案。
 *
 * 两道材料：
 *   - 规则层（router.ts）抽**确定的事实**：链接、本地文件、时长、画面比例。免费且不会瞎编。
 *   - 模型只负责组织语言：这一轮要做出什么、产物长什么样、不做什么、走哪条链路。
 *
 * 模型挂了也能出草案——退回规则结果，宁可朴素也别把人卡在这儿。
 * 但链路判不出来（unknown）时**不硬造一张卡**：诚实说"这还落不成一件活"。
 */
import { llmChat } from "../llm";
import {
  extractDuration,
  extractFilePath,
  extractResolution,
  intentLabel,
  parseByRules,
} from "./router";
import type { AgentIntent } from "../../shared/agent-types";
import type { ConversationDraft, ConversationMessage } from "../../shared/conversation-types";

/** 判不出链路、只能接着聊 */
export interface DraftMiss {
  draft: null;
  /** 一句人话：为什么没出方案 */
  note: string;
}

export type DraftOutcome = { draft: ConversationDraft; } | DraftMiss;

const VALID_INTENTS: AgentIntent[] = [
  "download",
  "dialogue-video",
  "narration-video",
  "tts",
  "asr",
  "sniff",
];

/** 材料最多取多少条：整段对话都要看，但别把输入撑爆 */
const MAX_MATERIAL = 16;

const SYSTEM = `你把一段对话压成一张「执行方案」。只输出一个 JSON 对象，不要解释、不要代码围栏。

字段：
{
  "intent": "download | dialogue-video | narration-video | tts | asr | sniff",
  "subject": "这件事的主题，不超过 20 字，去掉'帮我做个'这类壳子",
  "goal": "这一轮要做出什么，一句话，不超过 40 字",
  "deliverable": "产物形态 + 关键规格，一句人话，如'竖屏对话视频，约 30 秒'",
  "params": [{"label": "时长", "value": "30 秒"}],
  "notDo": "用户明确说过不要的东西；没说过就给空字符串"
}

链路对照：
- download：只要下载无水印原片/文案
- dialogue-video：双人对话、一问一答的成片
- narration-video：单人口播、图文解说、热点成片
- tts：一段文字念成音频
- asr：音视频转文字
- sniff：拆解一条爆款的方法

规矩：
- params 只摆对话里**明确说过或能确定**的（时长、画面比例、角色、音色、素材来源），没有就给空数组，不许编。
- 不知道走哪条链路时 intent 给 "download" 之外的最近的那个；实在不像任何一条，intent 给 ""。
- notDo 只记用户明说过的（"不要字幕""别配乐""别加特效"）。`;

/** 从一段材料里找链接：取**最后一条**——用户改主意时，后面那条才是要做的 */
function lastLink(text: string): string | null {
  const all = text.match(/https?:\/\/[^\s"'<>]+/g);
  if (!all || !all.length) return null;
  return all[all.length - 1];
}

/** 材料 = 这段对话里用户说过的所有话（含刚发的那句） */
function materialOf(history: ConversationMessage[], text: string): string {
  const said = history
    .filter((m) => m.role === "user" && m.text.trim())
    .slice(-MAX_MATERIAL)
    .map((m) => m.text.trim());
  if (!said.length || said[said.length - 1] !== text.trim()) said.push(text.trim());
  return said.join("\n");
}

/** 把模型那段话抠成 JSON（它有时会裹 ```json，或者前后带两句人话） */
function looseJson(raw: string): Record<string, unknown> | null {
  const body = raw.replace(/```json|```/g, "").trim();
  const start = body.indexOf("{");
  const end = body.lastIndexOf("}");
  if (start < 0 || end <= start) return null;
  try {
    return JSON.parse(body.slice(start, end + 1)) as Record<string, unknown>;
  } catch {
    return null;
  }
}

function cleanParams(v: unknown): Array<{ label: string; value: string }> {
  if (!Array.isArray(v)) return [];
  const out: Array<{ label: string; value: string }> = [];
  for (const it of v) {
    if (!it || typeof it !== "object") continue;
    const label = String((it as Record<string, unknown>).label ?? "").trim();
    const value = String((it as Record<string, unknown>).value ?? "").trim();
    if (!label || !value) continue;
    // 同一个 label 只留一条：模型偶尔会重复输出
    if (out.some((x) => x.label === label)) continue;
    out.push({ label: label.slice(0, 12), value: value.slice(0, 40) });
  }
  return out.slice(0, 6);
}

/** 规则层把握得住的事实：抖在卡上，比让模型复述准 */
function factParams(material: string): Array<{ label: string; value: string }> {
  const out: Array<{ label: string; value: string }> = [];
  const sec = extractDuration(material);
  if (sec) out.push({ label: "时长", value: sec >= 60 ? `${Math.round(sec / 60)} 分钟` : `${sec} 秒` });
  const res = extractResolution(material);
  if (res) out.push({ label: "画面", value: res === "portrait" ? "竖屏 9:16" : "横屏 16:9" });
  const link = lastLink(material);
  if (link) out.push({ label: "素材", value: "已给链接，先下载再处理" });
  else if (extractFilePath(material)) out.push({ label: "素材", value: "用你给的本地文件" });
  return out;
}

/**
 * 出一版草案。
 * @param history 会话里的消息（含刚落的这句），用来拼材料
 * @param text    这一轮的落点：输入框里的话；空着就纯按上文总结
 */
export async function buildDraft(
  history: ConversationMessage[],
  text: string
): Promise<DraftOutcome> {
  const material = materialOf(history, text);
  const now = Date.now();
  const id = `d-${now.toString(36)}-${Math.random().toString(36).slice(2, 5)}`;

  /* 规则层先判一次：模型挂了、或者判出 unknown 时都用得上 */
  const rule = parseByRules(material).result;
  const link = lastLink(material);
  const filePath = extractFilePath(material);

  let goal = "";
  let deliverable = "";
  let notDo = "";
  let subject = rule.params.topic ?? "";
  let intent = rule.intent;
  let params: Array<{ label: string; value: string }> = [];

  try {
    const raw = await llmChat(
      [
        { role: "system", content: SYSTEM },
        {
          role: "user",
          content: `对话记录：\n${material}\n\n已知事实：${link ? "有链接" : "无链接"}，${
            filePath ? "有本地文件" : "无本地文件"
          }${extractDuration(material) ? `，时长约 ${extractDuration(material)} 秒` : ""}${
            extractResolution(material)
              ? `，画面${extractResolution(material) === "portrait" ? "竖屏" : "横屏"}`
              : ""
          }`,
        },
      ],
      { label: "整理方案", temperature: 0.3, maxTokens: 700, timeoutMs: 60_000 }
    );
    const json = looseJson(raw);
    if (json) {
      const said = String(json.intent ?? "").trim() as AgentIntent;
      if (VALID_INTENTS.includes(said)) intent = said;
      goal = String(json.goal ?? "").trim().slice(0, 60);
      deliverable = String(json.deliverable ?? "").trim().slice(0, 48);
      notDo = String(json.notDo ?? "").trim().slice(0, 48);
      const s = String(json.subject ?? "").trim().slice(0, 20);
      if (s) subject = s;
      params = cleanParams(json.params);
    }
  } catch {
    /* 模型不可用：下面按规则结果兜底，方案朴素但能确认 */
  }

  /* 兜底：模型没给、或者整段挂了 */
  if (!goal) goal = subject || text.trim().slice(0, 40);
  if (!deliverable) deliverable = intentLabel(intent);
  /* 规则抽到的事实优先（模型有时把"两分钟"写成"2 min"，抖成中文更一致） */
  const facts = factParams(material);
  for (const f of facts) {
    if (!params.some((p) => p.label === f.label)) params.push(f);
  }

  const missing = rule.missing ?? [];

  /* 判不出链路、也没有主题可抓：诚实说一句，别硬造卡 */
  if (!VALID_INTENTS.includes(intent) || (!goal && !subject)) {
    return {
      draft: null,
      note:
        "这段还落不成一件我能干的活。我现在能：下视频、做对话视频、做图文解说、念一段文字、把音视频转文字、拆爆款。" +
        "想往哪儿走，跟我说一句就行。",
    };
  }

  return {
    draft: {
      id,
      status: "pending",
      goal: goal || intentLabel(intent),
      deliverable,
      params,
      ...(notDo ? { notDo } : {}),
      ...(missing.length ? { missing } : {}),
      intent,
      parsed: {
        ...(subject ? { topic: subject } : {}),
        ...(link ? { link } : {}),
        ...(filePath ? { inputPath: filePath } : {}),
        ...(extractDuration(material) ? { duration: String(extractDuration(material)) } : {}),
        ...(extractResolution(material) ? { resolution: extractResolution(material)! } : {}),
      },
      createdAt: now,
    },
  };
}
