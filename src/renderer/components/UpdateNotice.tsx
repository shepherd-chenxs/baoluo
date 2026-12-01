import { useCallback, useEffect, useState, type ReactNode } from "react";
import type { UpdateApi } from "../../preload";
import type { UpdateInfo, UpdateProgress } from "../../shared/update-types";

declare global {
  interface Window {
    update: UpdateApi;
  }
}

type Phase = "confirm" | "downloading" | "done" | "error";

function formatMb(bytes: number): string {
  return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
}

/**
 * 版本更新入口：顶部版本号旁边那颗「有新版本」按钮 + 确认 / 进度弹窗。
 *
 * 只在启动时查一次（主进程按 GitHub Releases 比较版本），查不到 / 已是最新
 * 就什么都不显示——不要拿更新提示打扰正常使用。
 */
export function useUpdateNotice(): {
  button: ReactNode;
  dialog: ReactNode;
  /** 手动检查（绕过缓存），「关于」页用；发现新版本会同步顶栏按钮 */
  checkNow: () => Promise<UpdateInfo>;
  /** 用检查结果直接打开确认框 */
  openUpdate: (info: UpdateInfo) => void;
} {
  const [info, setInfo] = useState<UpdateInfo | null>(null);
  const [open, setOpen] = useState(false);
  const [phase, setPhase] = useState<Phase>("confirm");
  const [progress, setProgress] = useState<UpdateProgress | null>(null);
  const [message, setMessage] = useState("");
  const [devDone, setDevDone] = useState(false);

  useEffect(() => {
    let alive = true;
    window.update
      .check()
      .then((r) => {
        if (alive && r.hasUpdate) setInfo(r);
      })
      .catch(() => {
        /* 网络不通 / API 限流：静默，不打扰用户 */
      });
    return () => {
      alive = false;
    };
  }, []);

  useEffect(() => window.update.onProgress(setProgress), []);

  /** 手动检查：跳过主进程缓存，拿到的结果同时喂给顶栏按钮 */
  const checkNow = useCallback(async (): Promise<UpdateInfo> => {
    const r = await window.update.check(true);
    if (r.hasUpdate) setInfo(r);
    return r;
  }, []);

  /** 用检查结果直接打开确认框（「关于」页发现新版本后的「立即更新」） */
  const openUpdate = useCallback((next: UpdateInfo) => {
    setInfo(next);
    setPhase("confirm");
    setProgress(null);
    setMessage("");
    setDevDone(false);
    setOpen(true);
  }, []);

  function openDialog() {
    if (phase === "downloading") return;
    setPhase("confirm");
    setMessage("");
    setDevDone(false);
    setOpen(true);
  }

  async function startUpdate() {
    setPhase("downloading");
    setProgress(null);
    setMessage("");
    try {
      const r = await window.update.install();
      setDevDone(r.dev);
      setPhase("done");
    } catch (e) {
      setMessage(String((e as Error)?.message ?? e ?? "更新失败"));
      setPhase("error");
    }
  }

  const button = info ? (
    <button
      type="button"
      className="topnav-update"
      title={`发现新版本 v${info.latestVersion}，点击更新`}
      onClick={openDialog}
    >
      <span className="topnav-update-dot" aria-hidden />
      有新版本 v{info.latestVersion}
    </button>
  ) : null;

  const dialog =
    info && open ? (
      <div
        className="modal-overlay"
        role="dialog"
        aria-modal="true"
        aria-label="软件更新"
        onClick={() => phase !== "downloading" && setOpen(false)}
      >
        <div className="modal-card update-modal" onClick={(e) => e.stopPropagation()}>
          <div className="update-head">
            <span className="update-title">发现新版本 v{info.latestVersion}</span>
            <span className="update-version">当前 v{info.currentVersion}</span>
          </div>

          {phase === "confirm" && (
            <>
              <p className="update-desc">更新会下载安装包并自动启动安装程序，按向导完成后重新打开即可。</p>
              {info.notes && <div className="update-notes">{info.notes}</div>}
              <div className="modal-actions">
                <button type="button" className="secondary" onClick={() => setOpen(false)}>
                  稍后
                </button>
                <button type="button" className="primary" onClick={startUpdate}>
                  立即更新
                </button>
              </div>
            </>
          )}

          {phase === "downloading" && (
            <>
              <div className="progress-track">
                <div
                  className="progress-fill"
                  style={{ width: `${progress?.percent ?? 0}%` }}
                />
              </div>
              <div className="update-progress-text">
                {progress
                  ? progress.total > 0
                    ? `正在下载安装包 ${progress.percent}%（${formatMb(progress.received)} / ${formatMb(progress.total)}）`
                    : `正在下载安装包（已下载 ${formatMb(progress.received)}）`
                  : "正在准备下载…"}
              </div>
              <p className="update-desc">下载完成后会自动启动安装程序，宝螺将随之退出。</p>
            </>
          )}

          {phase === "done" && (
            <>
              <p className="update-desc">
                {devDone
                  ? "开发模式不会自动安装，已在浏览器打开下载页面。"
                  : "安装程序已启动，宝螺即将退出；按向导完成安装即可。"}
              </p>
              <div className="modal-actions">
                <button type="button" className="primary" onClick={() => setOpen(false)}>
                  知道了
                </button>
              </div>
            </>
          )}

          {phase === "error" && (
            <>
              <p className="update-desc update-error">{message}</p>
              <div className="modal-actions">
                <button type="button" className="secondary" onClick={() => setOpen(false)}>
                  关闭
                </button>
                <button
                  type="button"
                  className="primary"
                  onClick={() => void window.update.openRelease(info.releaseUrl)}
                >
                  手动下载
                </button>
              </div>
            </>
          )}
        </div>
      </div>
    ) : null;

  return { button, dialog, checkNow, openUpdate };
}
