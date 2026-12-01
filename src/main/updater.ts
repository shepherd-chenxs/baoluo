import { app, net } from "electron";
import fs from "node:fs";
import path from "node:path";
import { Readable, Transform } from "node:stream";
import { pipeline } from "node:stream/promises";
import { spawn } from "node:child_process";
import type { UpdateInfo, UpdateProgress } from "../shared/update-types";
import { getAppSettings } from "./dialogue/settings";

/**
 * 版本更新：查 GitHub Releases，有新版本就把安装包下到临时目录并静默启动。
 *
 * 为什么不用 electron-updater：发布流程只上传了 exe（没有 latest.yml），
 * 历史版本也没有增量清单，接 updater 得先把旧 Release 全补齐。
 * 这里只认「最新 Release + setup exe」，够用且不挑历史版本。
 */

const RELEASE_API = "https://api.github.com/repos/shepherd-chenxs/baoluo/releases/latest";
const RELEASES_PAGE = "https://github.com/shepherd-chenxs/baoluo/releases";
/** 同一次启动里 check → install 会连着调，缓存一会儿，别把匿名 API 额度（60 次/时）耗光 */
const CACHE_MS = 10 * 60 * 1000;

/**
 * GitHub 国内加速镜像，和语音合成组件下载用同一批（见 genie-manager.ts）。
 * 依次尝试，最后回退直连（国内通常不通，兜底用）。
 */
const GH_MIRRORS = [
  "https://ghfast.top/",
  "https://gh-proxy.com/",
  "https://ghproxy.net/",
];

let cache: { at: number; info: UpdateInfo } | null = null;

/** 是否启用 GitHub 国内镜像；设置里未写这个键时按开处理（国内网络默认） */
function mirrorEnabled(): boolean {
  return getAppSettings().githubMirror !== false;
}

/** GitHub 地址展开成「镜像在前、直连兜底」的候选列表；非 GitHub 地址原样返回 */
function urlCandidates(url: string): string[] {
  if (!/^https?:\/\/(api\.)?github\.com\//i.test(url)) return [url];
  if (!mirrorEnabled()) return [url];
  return [...GH_MIRRORS.map((m) => `${m}${url}`), url];
}

/** 依次试各镜像，拿到第一个 2xx 响应就返回 */
async function fetchViaMirrors(
  url: string,
  init: RequestInit,
  timeoutMs: number
): Promise<Response> {
  let lastErr: unknown = null;
  for (const candidate of urlCandidates(url)) {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), timeoutMs);
    try {
      const res = await net.fetch(candidate, { ...init, signal: ctrl.signal });
      if (res.ok) return res;
      lastErr = new Error(`HTTP ${res.status}`);
      console.warn(`[update] 下载源失败（HTTP ${res.status}），换下一个: ${candidate}`);
    } catch (e) {
      lastErr = e;
      console.warn("[update] 下载源失败，换下一个:", candidate, e);
    } finally {
      clearTimeout(timer);
    }
  }
  throw lastErr instanceof Error ? lastErr : new Error(String(lastErr ?? "网络请求失败"));
}

/** 只比前三段数字（1.2.3 / v1.2.3 / 1.2.3-beta 都按 1.2.3 算） */
function versionParts(v: string): number[] {
  return v
    .replace(/^v/i, "")
    .split(/[.\-+]/)
    .slice(0, 3)
    .map((n) => parseInt(n, 10) || 0);
}

export function isNewerVersion(latest: string, current: string): boolean {
  const a = versionParts(latest);
  const b = versionParts(current);
  for (let i = 0; i < 3; i++) {
    const x = a[i] ?? 0;
    const y = b[i] ?? 0;
    if (x !== y) return x > y;
  }
  return false;
}

/** 查最新 Release；force=true 跳过缓存（用户手动触发时用） */
export async function checkForUpdate(force = false): Promise<UpdateInfo> {
  if (!force && cache && Date.now() - cache.at < CACHE_MS) return cache.info;

  let res: Response;
  try {
    res = await fetchViaMirrors(
      RELEASE_API,
      {
        headers: {
          Accept: "application/vnd.github+json",
          "User-Agent": `baoluo/${app.getVersion()}`,
        },
      },
      15_000
    );
  } catch (e) {
    throw new Error(`检查更新失败：${(e as Error).message}`);
  }

  const rel = (await res.json()) as {
    tag_name?: string;
    html_url?: string;
    body?: string;
    assets?: Array<{ name?: string; browser_download_url?: string }>;
  };
  const latestVersion = String(rel.tag_name ?? "").replace(/^v/i, "");
  const assets = rel.assets ?? [];
  // 产物名固定是 baoluo-setup-x.y.z.exe（见 electron-builder.yml）
  const asset = assets.find((a) => /setup.*\.exe$/i.test(a.name ?? "")) ?? assets[0];

  const info: UpdateInfo = {
    hasUpdate: !!latestVersion && isNewerVersion(latestVersion, app.getVersion()),
    currentVersion: app.getVersion(),
    latestVersion: latestVersion || app.getVersion(),
    releaseUrl: rel.html_url || RELEASES_PAGE,
    assetUrl: asset?.browser_download_url ?? "",
    assetName: asset?.name ?? "",
    notes: String(rel.body ?? "").trim(),
  };
  cache = { at: Date.now(), info };
  return info;
}

/** 依次试各镜像把安装包下到 tmp；成功后才 rename，失败清掉半截文件再换源 */
async function downloadAsset(
  url: string,
  file: string,
  onProgress: (p: UpdateProgress) => void
): Promise<void> {
  const tmp = `${file}.part`;
  let lastErr: unknown = null;
  for (const candidate of urlCandidates(url)) {
    try {
      const res = await net.fetch(candidate, { redirect: "follow" });
      if (!res.ok || !res.body) throw new Error(`HTTP ${res.status}`);

      const total = Number(res.headers.get("content-length")) || 0;
      let received = 0;
      let lastAt = 0;
      const counter = new Transform({
        transform(chunk: Buffer, _enc, cb) {
          received += chunk.length;
          const now = Date.now();
          // 200ms 节流：一百多兆全量广播会把渲染进程刷死
          if (now - lastAt > 200) {
            lastAt = now;
            onProgress({
              received,
              total,
              percent: total ? Math.min(100, Math.round((received / total) * 100)) : 0,
            });
          }
          cb(null, chunk);
        },
      });

      try {
        await pipeline(Readable.fromWeb(res.body as never), counter, fs.createWriteStream(tmp));
        fs.renameSync(tmp, file);
      } catch (e) {
        try {
          if (fs.existsSync(tmp)) fs.unlinkSync(tmp);
        } catch {
          /* 清不掉就算了，下次覆盖 */
        }
        throw e;
      }
      onProgress({ received, total, percent: 100 });
      return;
    } catch (e) {
      lastErr = e;
      console.warn("[update] 安装包下载源失败，换下一个:", candidate, e);
    }
  }
  throw new Error(`所有下载源都失败：${(lastErr as Error)?.message ?? lastErr}`);
}

/**
 * 下载安装包并启动它，随后退出当前进程（NSIS 要覆盖正在运行的文件）。
 * 下载没有总超时：一百多兆，慢网速的用户不该被中途掐断；
 * 应用退出时子进程（安装程序）是 detached 的，不受影响。
 */
export async function downloadAndInstall(
  info: UpdateInfo,
  onProgress: (p: UpdateProgress) => void
): Promise<void> {
  if (!info.assetUrl) throw new Error("这个版本没找到安装包，请到 Releases 页面手动下载。");

  const dir = path.join(app.getPath("temp"), "baoluo-update");
  fs.mkdirSync(dir, { recursive: true });
  const file = path.join(dir, info.assetName);

  // 之前下完但没装成的同一版本：直接复用，别重下一百多兆
  if (!fs.existsSync(file)) {
    await downloadAsset(info.assetUrl, file, onProgress);
  }

  // 启动安装程序后自己退出；spawn 失败（杀软拦截等）就别退，把错误交给界面
  const child = spawn(file, [], { detached: true, stdio: "ignore" });
  try {
    await new Promise<void>((resolve, reject) => {
      child.once("spawn", resolve);
      child.once("error", reject);
    });
    child.unref();
  } catch (e) {
    throw new Error(`安装程序启动失败：${(e as Error).message}`);
  }
  setTimeout(() => app.quit(), 600);
}
