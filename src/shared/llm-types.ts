/**
 * 「文本生成走哪条路」的共享形状（主进程算、界面显示）。
 *
 * 只有一条路：「设置 → AI 服务」里那套 OpenAI 兼容接口。
 * 界面只拿 label 一句话（「AI 服务 · deepseek-chat」），不关心底层协议。
 */

export type LlmSource = "api" | "none";

export interface LlmRoute {
  source: LlmSource;
  /** 界面上直接显示：「AI 服务 · deepseek-chat」/ 空 */
  label: string;
  /** 一条路都没有时给用户看的下一步 */
  message?: string;
}
