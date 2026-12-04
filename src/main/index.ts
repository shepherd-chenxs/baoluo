import { app, BrowserWindow, protocol, net, session, screen, nativeImage } from "electron";
import path from "node:path";
import fs from "node:fs";
import { registerIpc } from "./ipc";
import { setupUserDataDir } from "./userData";
import { genieManager } from "./dialogue/genie-manager";
import { disposeDoubao } from "./doubao";
import { applyChromiumSwitches } from "./chromium-switches";

// 必须在 app ready 之前：让屏幕外的豆包窗口在页面看来仍是可见窗口（否则填词会失效）
applyChromiumSwitches();

// 统一数据目录为 %APPDATA%/Baoluo，并迁移旧版（小蜜蜂 / bee）数据
setupUserDataDir();

// 必须提前注册协议（必须在 app.ready 之前）
protocol.registerSchemesAsPrivileged([
  { scheme: "bee-file", privileges: { standard: true, secure: true, supportFetchAPI: true, stream: true, bypassCSP: true } },
]);

const isDev = process.env.NODE_ENV === "development";

/** 主窗口引用：second-instance 时用它把已有窗口顶到最前面 */
let mainWindow: BrowserWindow | null = null;
/** 主窗口是否已完成闪屏交接（还没交接就 show，会露一下白底） */
let mainWindowRevealed = false;

/** headless 服务进程（由 bridge 拉起）：见下方豁免说明 */
const isServiceProcess = process.argv.includes("--service");

/**
 * 单实例锁 —— 桌面图标点第二次不再开第二个宝螺。
 *
 * 不加锁的代价不只是"多一个窗口"：两个进程共用同一个 userData，
 * 设置 / 会话 / 缓存互相覆盖；genieManager 是模块级单例（import 时就建目录、
 * 起子进程），两份实例会争同一套 python 服务和端口；headless 的 8765 也各起各的。
 *
 * 两处刻意豁免：
 *   · --service —— bridge 只在 8765 不通时才拉起它，这个进程本来就不该有窗口。
 *     若让它也抢锁，"GUI 在跑、服务没起"这种局面就永远补不上服务（bridge 20 秒超时）。
 *   · 开发态 —— 开发者常要同时跑 dev 窗口和装好的包，共用一把锁会互相踢掉。
 *
 * 注意位置：必须在 setupUserDataDir() 之后调用 —— 锁文件落在当前数据目录里，
 * 换了数据目录（便携 / 自定义盘）就是另一个实例，符合预期。
 */
const gotSingleInstanceLock =
  isDev || isServiceProcess ? true : app.requestSingleInstanceLock();

if (!gotSingleInstanceLock) {
  // 已有实例在跑：激活它（见下面的 second-instance），本进程立刻退出
  app.quit();
}

/**
 * 第二个实例被拦下后，由第一个实例收到这个事件 —— 负责把窗口叫回前台。
 * 用户视角：点了图标就应该回到那个已经在跑的窗口，而不是原地没反应。
 */
app.on("second-instance", () => {
  const win = mainWindow;
  // 窗口还没建好（正在启动）或已被关掉：启动流程 / activate 会负责，这里不抢
  if (!win || win.isDestroyed() || !mainWindowRevealed) return;
  if (win.isMinimized()) win.restore();
  if (!win.isVisible()) win.show();
  win.focus();
  win.moveTop();
});

/** 窗口/任务栏图标：优先打包资源，其次开发目录下的透明 ICO */
function resolveWindowIcon(): string | undefined {
  const candidates = [
    path.join(process.resourcesPath, "icon.ico"),
    path.join(__dirname, "..", "..", "build", "icon.ico"),
  ];
  for (const p of candidates) {
    if (fs.existsSync(p)) return p;
  }
  return undefined;
}

// 兜底：不让瞬时文件锁（如杀软扫描）等可恢复错误直接弹崩溃框/退出进程
process.on("uncaughtException", (err) => {
  console.error("[main] uncaughtException:", err);
});
process.on("unhandledRejection", (reason) => {
  console.error("[main] unhandledRejection:", reason);
});

/** 自定义协议：bee-file://local/<encoded-absolute-path> → 返回本地文件流 */
function registerBeeFileProtocol() {
  protocol.handle("bee-file", async (req) => {
    try {
      const url = new URL(req.url);
      // pathname 长这样: "/E:/xxx"（Chromium 可能已解码，也可能保留 %xx）
      let p = url.pathname.replace(/^\//, "");
      try {
        p = decodeURIComponent(p);
      } catch {
        /* 已是明文路径 */
      }
      // Windows 上 URL 可能带斜杠形式 "E:/..."，fs 也能识别
      if (process.platform === "win32" && /^[A-Za-z]:\//.test(p)) {
        p = p.replace(/\//g, "\\");
      }
      if (!fs.existsSync(p)) return new Response("not found", { status: 404 });
      const stat = fs.statSync(p);
      const ext = path.extname(p).toLowerCase();
      const mimeMap: Record<string, string> = {
        ".mp4": "video/mp4",
        ".webm": "video/webm",
        ".mov": "video/quicktime",
        ".mp3": "audio/mpeg",
        ".wav": "audio/wav",
        ".m4a": "audio/mp4",
        ".aac": "audio/aac",
        ".ogg": "audio/ogg",
        ".flac": "audio/flac",
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg",
        ".png": "image/png",
        ".webp": "image/webp",
        ".bmp": "image/bmp",
      };
      const mime = mimeMap[ext] ?? "application/octet-stream";

      // 关键：range 请求支持，让 <video> 能拖进度条
      const range = req.headers.get("range");
      let stream: fs.ReadStream;
      let status = 200;
      let headers: Record<string, string> = {
        "Content-Type": mime,
        "Content-Length": String(stat.size),
        "Accept-Ranges": "bytes",
      };
      if (range) {
        const m = /bytes=(\d+)-(\d*)/.exec(range);
        if (m) {
          const start = +m[1];
          const end = m[2] ? +m[2] : stat.size - 1;
          status = 206;
          headers["Content-Range"] = `bytes ${start}-${end}/${stat.size}`;
          headers["Content-Length"] = String(end - start + 1);
          stream = fs.createReadStream(p, { start, end });
        } else {
          stream = fs.createReadStream(p);
        }
      } else {
        stream = fs.createReadStream(p);
      }
      // Electron 30+ protocol.handle 期望返回 Response with Web stream
      const { Readable } = require("node:stream");
      const webStream = Readable.toWeb(stream) as ReadableStream;
      return new Response(webStream, { status, headers });
    } catch (e: any) {
      return new Response(String(e?.message ?? e), { status: 500 });
    }
  });
}

/**
 * 顶部菜单条的高度。
 *
 * 它同时是系统绘制的最小化/最大化/关闭按钮那一行的高度：主进程这里定死，
 * 渲染层用 env(titlebar-area-height) 取同一个值（取不到就用同值兜底），
 * 菜单才会和三个按钮在同一行、同一高度上对齐。
 */
const TOPBAR_HEIGHT = 46;

/**
 * 窗口透明度过渡。安装器点「立即启动」后会先淡出，主窗口用同样的节奏淡入；
 * 闪屏则反向淡出，避免出现“桌面空白 → 窗口突然弹出”的硬切。
 */
function fadeWindow(win: BrowserWindow, from: number, to: number, ms: number, done?: () => void) {
  const started = Date.now();
  win.setOpacity(from);
  const timer = setInterval(() => {
    if (win.isDestroyed()) {
      clearInterval(timer);
      return;
    }
    const t = Math.min(1, (Date.now() - started) / ms);
    win.setOpacity(from + (to - from) * t);
    if (t >= 1) {
      clearInterval(timer);
      win.setOpacity(to);
      done?.();
    }
  }, 16);
}

/**
 * 启动闪屏：进程起来后立刻显示，主窗口 ready-to-show 后再淡出。
 * 首次启动被杀软扫描/解压拖慢时，用户看到的是品牌闪屏而不是空桌面。
 */
function createSplash(): BrowserWindow {
  const width = 360;
  const height = 240;
  const area = screen.getPrimaryDisplay().workArea;
  const splash = new BrowserWindow({
    width,
    height,
    x: Math.round(area.x + (area.width - width) / 2),
    y: Math.round(area.y + (area.height - height) / 2),
    frame: false,
    transparent: true,
    backgroundColor: "#00000000",
    resizable: false,
    movable: false,
    minimizable: false,
    maximizable: false,
    skipTaskbar: true,
    alwaysOnTop: true,
    hasShadow: true,
    show: false,
    webPreferences: {
      sandbox: true,
      contextIsolation: true,
    },
  });

  const iconPath = resolveWindowIcon();
  const iconUrl = iconPath ? nativeImage.createFromPath(iconPath).toDataURL() : "";
  const logo = iconUrl
    ? `<img class="logo" src="${iconUrl}" alt="" />`
    : `<div class="logo logo-fallback"></div>`;
  const html = `<!doctype html><html><head><meta charset="utf-8"><style>
    html,body{margin:0;height:100%;background:transparent;overflow:hidden;
      font-family:"Microsoft YaHei UI","Segoe UI",system-ui,sans-serif;user-select:none}
    .card{position:absolute;inset:0;background:#f7f8fa;border-radius:18px;
      box-shadow:0 18px 48px rgba(0,0,0,.22);display:flex;flex-direction:column;
      align-items:center;justify-content:center;gap:8px}
    .logo{width:84px;height:84px;object-fit:contain;animation:pop .45s cubic-bezier(.2,.9,.3,1.25)}
    .logo-fallback{background:#1d1d1f;border-radius:24px}
    .name{font-size:22px;font-weight:700;color:#1d1d1f;letter-spacing:3px;margin-top:2px}
    .tip{font-size:12px;color:#86868b;letter-spacing:1px}
    .spinner{width:14px;height:14px;border:2px solid #e2e4e8;border-top-color:#007aff;
      border-radius:50%;animation:spin .8s linear infinite;margin-top:2px}
    @keyframes spin{to{transform:rotate(360deg)}}
    @keyframes pop{from{transform:scale(.85);opacity:0}to{transform:scale(1);opacity:1}}
  </style></head><body><div class="card">${logo}<div class="name">宝螺</div>
    <div class="tip">正在启动…</div><div class="spinner"></div></div></body></html>`;
  splash.loadURL("data:text/html;charset=utf-8," + encodeURIComponent(html));
  splash.once("ready-to-show", () => {
    if (!splash.isDestroyed()) splash.showInactive();
  });
  splash.setIgnoreMouseEvents(true);
  return splash;
}

function createWindow(): BrowserWindow {
  const win = new BrowserWindow({
    // 1280 起步：三区式布局下中间的对话区才有富余（1100 时对话区只剩 ~320px）
    width: 1280,
    height: 760,
    // 先隐藏，等 ready-to-show 后由闪屏交接到主窗口（见 revealWindow）
    show: false,
    backgroundColor: "#f2f3f5",
    minWidth: 880,
    minHeight: 600,
    // 版本号取自 package.json（app.getVersion()），不再在这里写死
    title: `宝螺 - v${app.getVersion()}`,
    icon: resolveWindowIcon(),
    autoHideMenuBar: true,
    // 隐藏原生标题栏，把这一行让给页面自己画（菜单 + 授权徽标），
    // 右上角那三个按钮仍由系统绘制，于是就能和菜单并排一行。
    titleBarStyle: "hidden",
    titleBarOverlay: {
      // 跟渲染层顶栏（.topnav）同色，否则右上角系统按钮那块会露出一条白底
      color: "#f2f3f5",
      symbolColor: "#3a3a3c",
      height: TOPBAR_HEIGHT,
    },
    webPreferences: {
      preload: path.join(__dirname, "..", "preload", "index.js"),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: false,
    },
  });

  // 页面里的 <title> 不参与窗口标题，避免出现第二个版本号来源
  win.on("page-title-updated", (e) => e.preventDefault());

  // 内嵌豆包视图是原生子视图，窗口关了要顺手拆掉，否则留下孤儿 WebContents
  win.on("closed", () => disposeDoubao(win));
  if (isDev) {
    win.loadURL("http://localhost:5173");
    win.webContents.openDevTools({ mode: "detach" });
  } else {
    win.loadFile(path.join(__dirname, "..", "renderer", "index.html"));
  }

  return win;
}

app.whenReady().then(async () => {
  // 抢锁失败 = 已经有宝螺在跑，本进程上面已 app.quit()，这里什么都不做
  if (!gotSingleInstanceLock) return;

  /*
   * headless 分流（2026-12-03）—— 打包版必须在这里主动转交，否则永远连不上。
   *
   * 桥（dist/headless/bridge.cjs）拉起服务用的是：
   *     "Baoluo.exe" "<...>/dist/headless/bundle.cjs" --service
   *
   * 但**打包后的 Electron 不会执行作为参数传进来的外部脚本** —— bundle.cjs 只会被
   * 当成一个普通 argv，进程照常加载本文件、创建主窗口，8765 永远不监听。
   * 表现就是：班底一点「连接」就多开一个宝螺窗口，然后 20 秒超时报「未连接」，
   * 而且那个窗口不会自己退出（用户机器上曾累积到 56 个进程）。
   *
   * 开发态之所以看起来是好的：`electron bundle.cjs --service` 走 defaultApp 分支，
   * 那边支持脚本参数。所以这个 bug 只有装上包才会暴露（2026-12-03 实装复现）。
   *
   * 放在 whenReady 里是最小侵入点：上面的 applyChromiumSwitches / setupUserDataDir /
   * registerSchemesAsPrivileged 都是幂等或无害的（headless 入口自己也会调前两个），
   * 而窗口、IPC、权限 handler 这些**只属于 GUI** 的东西一律不再执行。
   */
  if (process.argv.includes("--service")) {
    await import("../headless/index");
    return;
  }

  registerBeeFileProtocol();
  registerIpc();

  /*
   * 真人解说要录麦克风：Electron 默认拒绝 getUserMedia，不放行则录音直接失败、
   * 报错还很隐晦。这里放行 media（麦克风）——只对本应用自己的窗口，用户点录音才触发。
   *
   * 注意必须一并放行 fullscreen：Chromium 把 HTML5 <video> 全屏也当成一种权限请求，
   * 一旦设了这个 handler 又只放行 media，成片预览的全屏按钮就会点了没反应。
   */
  const ses = session.defaultSession;
  ses.setPermissionRequestHandler((_wc, permission, callback) => {
    callback(permission === "media" || permission === "fullscreen");
  });

  const splash = createSplash();
  const win = createWindow();
  mainWindow = win;
  let revealed = false;
  const reveal = () => {
    if (revealed || win.isDestroyed()) return;
    revealed = true;
    mainWindowRevealed = true;
    if (!splash.isDestroyed()) {
      fadeWindow(splash, 1, 0, 150, () => {
        if (!splash.isDestroyed()) splash.destroy();
      });
    }
    win.setOpacity(0);
    win.show();
    fadeWindow(win, 0, 1, 220, () => win.focus());
  };
  win.once("ready-to-show", reveal);
  // 兜底：页面加载异常时也别让闪屏一直转
  setTimeout(reveal, 8000);
  win.on("closed", () => {
    if (!splash.isDestroyed()) splash.destroy();
    // 交给 activate 重建时，别让 second-instance 对着已销毁的窗口操作
    if (mainWindow === win) {
      mainWindow = null;
      mainWindowRevealed = false;
    }
  });

  app.on("activate", () => {
    if (BrowserWindow.getAllWindows().length === 0) {
      const w = createWindow();
      mainWindow = w;
      w.once("ready-to-show", () => {
        mainWindowRevealed = true;
        w.setOpacity(0);
        w.show();
        fadeWindow(w, 0, 1, 200, () => w.focus());
      });
    }
  });
});

app.on("window-all-closed", () => {
  /* headless 服务要常驻：它本来就没有常规窗口，而抖音解析的离屏窗口用完即毁 ——
     下面这句 app.quit() 会在那一下把整个服务带走（headless 入口自己的空 handler
     是并行注册的，拦不住这一句）。所以 --service 下直接不退出。 */
  if (process.argv.includes("--service")) return;
  if (process.platform !== "darwin") app.quit();
});

/**
 * 退出前收尾：后台下载是"不 await 继续跑"的，进程退出不会等它。
 * python / pip 是独立子进程，不杀就会留在系统里继续占带宽和目录；
 * 已下到一半的数据保留在缓存里，下次点下载接着续传。
 */
app.on("before-quit", () => {
  genieManager.shutdown();
});
