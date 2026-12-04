/**
 * llm —— 所有"要模型写一段字"的地方的唯一出口。
 *
 * 分镜、对话脚本、爆款拆解、意图识别都走这里：只认「设置 → AI 服务」那套
 * OpenAI 兼容接口（DeepSeek / Kimi / 通义 / 智谱 / OpenAI / 本机 Magpie 网关）。
 * 没填 Key 就把 NO_ROUTE_MESSAGE 抛给界面，让用户知道去哪儿补。
 *
 * 传输细节、报错措辞、取消/超时都在这里收口，业务代码不用再关心。
 */
import { net } from "electron";
import { withNetworkRetry } from "./net-retry";
import * as settings from "./dialogue/settings";
import type { LlmRoute } from "../shared/llm-types";

export type { LlmRoute, LlmSource } from "../shared/llm-types";

const NO_ROUTE_MESSAGE =
  "还没有能写文案的模型：到「设置 → AI 服务」选一家填个 Key（本机的 Magpie 网关也可以）。";

/** 当前会走哪条路（同步读设置） */
export function llmRoute(): LlmRoute {
  const s = settings.getSettings();
  if (s.apiKey?.trim()) {
    return { source: "api", label: `AI 服务 · ${s.model || "默认模型"}` };
  }
  return { source: "none", label: "", message: NO_ROUTE_MESSAGE };
}

export interface LlmRequest {
  system: string;
  user: string;
  /** 要 JSON：CLI 那边没有 response_format，只能明确叮嘱一句 */
  json?: boolean;
  temperature?: number;
  maxTokens?: number;
  timeoutMs?: number;
  signal?: AbortSignal;
  /** 报错时用来说明是在干什么：「写分镜」 */
  label?: string;
}

/** 一轮消息（沟通回路要带上下文，所以除了 system/user 还得认 assistant） */
export interface LlmMessage {
  role: "system" | "user" | "assistant";
  content: string;
}

const DEFAULT_TIMEOUT_MS = 180_000;

/**
 * 跑一次生成，返回模型给的原文（没解析）。
 * 失败一定抛错——上层要么重试，要么把这句话原样显示给用户。
 */
export async function llmComplete(req: LlmRequest): Promise<string> {
  const route = llmRoute();
  if (route.source === "none") throw new Error(route.message ?? NO_ROUTE_MESSAGE);
  return apiChat(
    [
      { role: "system", content: req.system },
      { role: "user", content: req.user },
    ],
    req,
    req.timeoutMs ?? DEFAULT_TIMEOUT_MS
  );
}

/**
 * 多轮对话：宝螺助手的「沟通」模式走这条。
 *
 * 跟 llmComplete 的差别只有一个：它接受整段上下文。沟通要记事，
 * 每句都从零开始聊就会一直问"你刚才说的那个是什么"。
 */
export async function llmChat(
  messages: LlmMessage[],
  req: Omit<LlmRequest, "system" | "user"> = {}
): Promise<string> {
  const route = llmRoute();
  if (route.source === "none") throw new Error(route.message ?? NO_ROUTE_MESSAGE);
  return apiChat(messages, req, req.timeoutMs ?? DEFAULT_TIMEOUT_MS);
}

/* ------------------------------------------------------------------ *
 * OpenAI 兼容接口（DeepSeek / Kimi / 通义 / 智谱 / OpenAI / 本机网关）
 * ------------------------------------------------------------------ */

function trimBase(baseUrl: string): string {
  return (baseUrl || "https://api.deepseek.com/v1").replace(/\/+$/, "");
}

async function apiChat(messages: LlmMessage[], req: Omit<LlmRequest, "system" | "user">, timeoutMs: number): Promise<string> {
  const s = settings.getSettings();
  const base = trimBase(s.baseUrl);
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const onExternalAbort = () => controller.abort();
  req.signal?.addEventListener("abort", onExternalAbort, { once: true });
  try {
    const res = await withNetworkRetry(req.signal, () =>
      net.fetch(base + "/chat/completions", {
        method: "POST",
        signal: controller.signal,
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${s.apiKey.trim()}`,
        },
        body: JSON.stringify({
          model: s.model || "deepseek-chat",
          messages,
          temperature: req.temperature ?? 0.8,
          ...(req.json ? { response_format: { type: "json_object" } } : {}),
          max_tokens: req.maxTokens ?? 4096,
          stream: false,
        }),
      })
    );
    if (!res.ok) {
      let detail = "";
      try {
        const err = (await res.json()) as { error?: { message?: string } };
        detail = err?.error?.message ?? "";
      } catch {
        /* 拿不到细节就用状态码 */
      }
      if (res.status === 401) {
        throw new Error("AI 服务鉴权失败（Key 无效，或这个服务商不需要 Key），请到「设置 → AI 服务」检查。");
      }
      throw new Error(`${req.label ?? "AI 服务"}请求失败（HTTP ${res.status}）${detail ? `：${detail}` : ""}`);
    }
    const data = (await res.json()) as {
      choices?: Array<{ message?: { content?: string | null; reasoning_content?: string | null } }>;
    };
    const raw = data.choices?.[0]?.message ?? {};
    // content 优先（干净 JSON）；reasoning 只在 content 为空时兜底 —— 拼接会弄脏 JSON（实测踩过）
    const content = String(raw.content ?? "").trim() || String(raw.reasoning_content ?? "").trim();
    if (!content) throw new Error("AI 返回为空，请稍后重试。");
    return content;
  } catch (e: any) {
    // 先判"用户取消"再判超时：两边都抛 AbortError，顺序反了取消会被说成超时
    if (req.signal?.aborted) throw new Error("已取消");
    if (e?.name === "AbortError" || String(e?.message ?? "").includes("aborted")) {
      throw new Error(`${req.label ?? "AI 生成"}超时，请重试或检查网络。`);
    }
    throw e;
  } finally {
    clearTimeout(timer);
    req.signal?.removeEventListener("abort", onExternalAbort);
  }
}
