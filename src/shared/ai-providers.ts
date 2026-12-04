/**
 * AI 服务商预设 —— 让「设置 → AI 服务」从"手抄 baseUrl"变成"选一家、填个 key"。
 *
 * 协议约定：所有预设都是 OpenAI 兼容的 /chat/completions（宝螺三个调用点只依赖这一种协议）。
 */
export interface AiProviderPreset {
  key: string;
  label: string;
  /** /chat/completions 之前的 base（不要带结尾斜杠） */
  baseUrl: string;
  /** 预设的默认模型名；用户改完保存在 settings.model 里 */
  model: string;
  /** 这家要不要 API Key（本地网关一般不用） */
  needsKey: boolean;
  /** 申请入口，界面上做成可点的提示 */
  keyUrl?: string;
  /** 没有申请入口时（本机服务）改显示这句话，告诉用户 key 从哪儿抄 */
  keyHint?: string;
  /** 拉模型列表的路径；OpenAI 兼容网关都是 /models */
  modelsPath: string;
}

export const AI_PROVIDERS: AiProviderPreset[] = [
  {
    key: "magpie",
    label: "Magpie 网关",
    baseUrl: "http://127.0.0.1:3425/v1",
    model: "group/group-baoluo",
    needsKey: true,
    modelsPath: "/models",
  },
  {
    key: "token-station",
    label: "词元驿站",
    /*
     * 词元驿站（token-station）自带的本机网关：`node packages/standalone/cli.mjs --port 18063`。
     * 端口是它的默认值，被占用时它会自己挑一个空闲端口 —— 那种情况下以控制台「客户端接入」
     * 那页显示的地址为准，这里只能给个最常见的。
     */
    baseUrl: "http://127.0.0.1:18063/v1",
    /* 不猜模型：网关里能调哪些模型，取决于用户在驿站里开了哪些渠道（形如 codearts/glm-5.3-flash） */
    model: "",
    needsKey: true,
    keyHint: "Key 在词元驿站控制台「设置 → API Key」里取（ofm- 开头）；模型先拉列表再选。",
    modelsPath: "/models",
  },
  {
    key: "deepseek",
    label: "DeepSeek",
    baseUrl: "https://api.deepseek.com/v1",
    model: "deepseek-chat",
    needsKey: true,
    keyUrl: "https://platform.deepseek.com/api_keys",
    modelsPath: "/models",
  },
  {
    key: "moonshot",
    label: "Kimi / 月之暗面",
    baseUrl: "https://api.moonshot.cn/v1",
    model: "moonshot-v1-8k",
    needsKey: true,
    keyUrl: "https://platform.moonshot.cn/console/api-keys",
    modelsPath: "/models",
  },
  {
    key: "dashscope",
    label: "通义千问（阿里）",
    baseUrl: "https://dashscope.aliyuncs.com/compatible-mode/v1",
    model: "qwen-plus",
    needsKey: true,
    keyUrl: "https://bailian.console.aliyun.com/",
    modelsPath: "/models",
  },
  {
    key: "zhipu",
    label: "智谱 GLM",
    baseUrl: "https://open.bigmodel.cn/api/paas/v4",
    model: "glm-4-flash",
    needsKey: true,
    keyUrl: "https://open.bigmodel.cn/usercenter/apikeys",
    modelsPath: "/models",
  },
  {
    key: "openai",
    label: "OpenAI",
    baseUrl: "https://api.openai.com/v1",
    model: "gpt-4o-mini",
    needsKey: true,
    keyUrl: "https://platform.openai.com/api-keys",
    modelsPath: "/models",
  },
];

/** 默认预设 = DeepSeek（保持现有行为，老用户无感） */
export const DEFAULT_PROVIDER_KEY = "deepseek";

/**
 * 本机网关的"信封"密钥：网关只信任本机回环请求，值本身不重要。
 * 「模型列表 / 测试连接」用它；真正的路由鉴权在网关侧配置。
 */
export const LOCAL_GATEWAY_HINT_KEY = "magpie";
