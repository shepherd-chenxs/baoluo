/** 版本更新（GitHub Releases）相关的共享类型 */

export interface UpdateInfo {
  /** 线上版本是否比当前版本新 */
  hasUpdate: boolean;
  currentVersion: string;
  latestVersion: string;
  /** Release 页面（安装包下载失败时的兜底入口） */
  releaseUrl: string;
  /** 安装包直链；没找到 exe 时为空 */
  assetUrl: string;
  assetName: string;
  /** Release 说明（纯文本） */
  notes: string;
}

export interface UpdateProgress {
  received: number;
  total: number;
  /** total 为 0（服务端没给 content-length）时恒为 0 */
  percent: number;
}

export interface UpdateInstallResult {
  /** 开发模式不真装：只打开下载页 */
  dev: boolean;
}
