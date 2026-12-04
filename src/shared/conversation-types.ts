/**
 * 工作台会话（conversation）类型。
 *
 * 为什么要会话这一层：以前"一句话 = 一张任务卡"，左边那列其实是任务堆栈——
 * 同一个主题重发一次就会多出一条一模一样的记录，中间聊想法也会各占一行。
 * 现在一条会话装下这整件事：你说的每句话、我的回复、每轮产出的卡都在同一个流里，
 * 左栏只列"这件事"，不再列"每一步"。
 */
import type { AgentIntent } from "./agent-types";

/**
 * 执行草案：把聊出来的想法压成一张「准备这样做」的卡。
 *
 * 它长在对话流里，不进右栏——用户确认的是"这一轮要做什么"，
 * 这件事跟对话是同一件事，摆到别的角落就成了两个地方各说一半。
 */
export interface ConversationDraft {
  id: string;
  /**
   * pending = 等确认；confirmed = 已建卡开跑；
   * dismissed = 用户选了继续聊；superseded = 后面又聊了别的话，这版自动作废。
   *
   * 为什么要有 superseded：待确认的卡是**闸门**，同一时刻只能有一版。
   * 不然一屏上躺着两三张都能点的「确认执行」，用户点哪张都像自己按错了。
   */
  status: "pending" | "confirmed" | "dismissed" | "superseded";
  /** 目标：一句话说清这一轮要做出什么 */
  goal: string;
  /** 产物形态（对话视频 / 图文解说 / 一条音频…），人话 */
  deliverable: string;
  /** 关键参数：时长、画面比例、音色…只摆认得出来的，没说的不硬编 */
  params: Array<{ label: string; value: string }>;
  /** 明确不做什么：用户说过"不要字幕""别配乐"这类就记在这儿 */
  notDo?: string;
  /** 还缺的输入（没链接 / 没文件…）：缺着的时候确认键置灰，别让人点了个寂寞 */
  missing?: string[];
  /** 走哪条链路：确认时按它建卡，**不再重判意图**（否则草案和成品会打架） */
  intent: AgentIntent;
  /** 建卡参数（link / topic / inputPath…） */
  parsed: Record<string, string>;
  /** 确认后建出的任务卡 */
  taskId?: string;
  createdAt: number;
}

export interface ConversationMessage {
  id: string;
  role: "user" | "assistant";
  text: string;
  /** 随消息附的图片路径（用户发图时） */
  images?: string[];
  at: number;
  /** 这条回复产出的任务卡：界面把它渲染成消息流里的「结果卡」入口 */
  taskId?: string;
  /** 这一条是「执行草案卡」而不是普通文本（有它时界面渲染卡片） */
  draft?: ConversationDraft;
}

export interface Conversation {
  id: string;
  /** 左栏那一行的标题：取会话里第一条用户消息 */
  title: string;
  createdAt: number;
  updatedAt: number;
  messages: ConversationMessage[];
  /** 这条会话产出的任务卡，按时间顺序；最后一张 = 当前这一轮 */
  taskIds: string[];
}

/** 左栏列表用：不带 messages，省得一次拉全部历史 */
export interface ConversationSummary {
  id: string;
  title: string;
  createdAt: number;
  updatedAt: number;
  messageCount: number;
  taskCount: number;
  /** 当前这一轮（最后一张卡）：点开会话时先显示它 */
  lastTaskId: string | null;
  /** 最后一句用户消息的片段，左栏不给看就用它做 title 兜底 */
  preview: string;
}
