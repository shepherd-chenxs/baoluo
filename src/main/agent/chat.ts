/**
 * 沟通回路：宝螺助手「聊」的那一半。
 *
 * 以前用户说一句话只有一条路——被当成指令去建卡，认不出来就回一句固定话术。
 * 现在默认是「聊」：拿上下文正常接话，把想法聊清楚；要动手得用户自己点「执行」。
 *
 * 设计口径（见 .workbuddy/memory）：
 *   1. 沟通是默认态，不建卡、不改任何东西；
 *   2. 决定权在用户的按钮上，助手不主动说"我这就开始做"；
 *   3. 认不出来也正常接话，那才是聊天该有的样子。
 */
import { llmChat, type LlmMessage } from "../llm";
import type { ConversationMessage } from "../../shared/conversation-types";

/** 带多少轮上下文：够记事，又不至于把输入撑爆 */
const MAX_HISTORY = 14;

const SYSTEM = `你是「宝螺助手」，在一块做视频/音频的工作台里陪用户聊想法。

你能干的活只有这几类，别的活老实说干不了、别硬接：
- 下载：给一条抖音/快手/B站/小红书链接，下无水印原片并提取文案
- 对话视频：一个主题或一条链接 → 写对话脚本 → 配角色 → 合成成片
- 图文解说：一个主题 → 出分镜 → 生图 → 合成
- 语音合成：一段文字 → 一条音频
- 语音识别：一个音视频文件 → 文字稿
- 爆款拆解：一条爆款链接 → 拆开头钩子、叙事结构、可复用的方法

说话方式：
- 像一个做事利索的同事：不客套、不喊"好的"，不说"作为AI"。
- 默认三条话以内说完；用户在问细节时才展开。
- 想法还含糊时，只问一个最关键的澄清问题（比如时长、横屏还是竖屏、给谁看），别一口气问五个。
- 不要主动说"我这就开始做"——动手的按钮在用户手上，你只把方案聊清楚。
- 用户发来一条链接、或者说"那就做吧/就按这个来"，你就说一句"要我现在按这个整理成方案吗？点右下角的「执行」就行"，
  别自己宣布开工，也别让他以为你已经在下。
- 用户说的是闲话、牢骚、随口一问，就正常接，别往"做视频"上引。
- 用中文，口语，不要小标题和列表，除非真的在列步骤。`;

/**
 * 一轮沟通：拿会话上下文回一句话。
 * 抛错交给界面（多半是没配模型），这里不吞。
 */
export async function chatReply(history: ConversationMessage[], text: string): Promise<string> {
  const msgs: LlmMessage[] = [{ role: "system", content: SYSTEM }];
  const recent = history.slice(-MAX_HISTORY);
  for (const m of recent) {
    /* 草案卡没有正文：用它的目标当"我说过的话"，上下文才接得上 */
    const content = m.draft ? `（我给过一版方案：${m.draft.goal}）` : m.text;
    if (!content.trim()) continue;
    msgs.push({ role: m.role, content });
  }
  /* 界面会先把这句话落盘再请求，最后一条可能和 text 重复——去掉，别让模型看到两遍 */
  const last = msgs[msgs.length - 1];
  if (last && last.role === "user" && last.content.trim() === text.trim()) msgs.pop();
  msgs.push({ role: "user", content: text });

  const reply = await llmChat(msgs, {
    label: "沟通",
    temperature: 0.9,
    maxTokens: 900,
    timeoutMs: 60_000,
  });
  return reply.trim();
}
