; 高 DPI 下必须声明 DPI 感知：否则整个自绘界面会被 DWM 按位图放大，文字和圆角都会发虚。
ManifestDPIAware true
ManifestDPIAwareness PerMonitorV2

; 安装器界面挂载点（electron-builder 的 assistedInstaller.nsh 会展开这些宏）
; 自绘页面函数在 MUI2 / nsDialogs 之后展开（customHeader 位于 assistedInstaller 之后）
!ifndef BUILD_UNINSTALLER
  !define MUI_CUSTOMFUNCTION_GUIINIT OnGuiInitCustom
!else
  !define MUI_CUSTOMFUNCTION_UNGUIINIT un.UnOnGuiInitCustom
!endif

; 启用 MUI 标准的“取消确认”：安装尚未完成时点取消会先询问，默认按钮为“否”（继续安装）。
; 注意：MUI2 已经定义了 .onUserAbort，脚本里不要再自定义同名函数，否则编译报重复。
!define MUI_ABORTWARNING
!define MUI_ABORTWARNING_CANCEL_DEFAULT

!macro customWelcomePage
  Page custom MainPage MainPageLeave
!macroend

; 目录页在 electron-builder.yml 里关掉了，这个宏仍会在安装页前展开：
; 给 MUI 内置的安装进度页挂上自绘 SHOW/LEAVE。
!macro customPageAfterChangeDir
  !insertmacro MUI_PAGE_INIT

  !define MUI_PAGE_CUSTOMFUNCTION_SHOW InstFilesShow
  !define MUI_PAGE_CUSTOMFUNCTION_LEAVE InstFilesLeave
!macroend

!macro customFinishPage
  Page custom FinishPage
!macroend

!macro customHeader
  !ifndef BUILD_UNINSTALLER
    !include "${BUILD_RESOURCES_DIR}\installer-ui.nsh"
  !else
    !include "${BUILD_RESOURCES_DIR}\uninstaller-ui.nsh"
  !endif
!macroend

; 跳过“为谁安装”页：默认当前用户（与班底一致，免管理员）
!macro customInstallMode
  StrCpy $isForceCurrentInstall "1"
!macroend

; 覆盖 electron-builder 默认的“程序正在运行”弹窗检查：
; 检测到 Baoluo.exe 运行时自动关闭，不要求用户手动操作。
!macro customCheckAppRunning
  nsProcess::_FindProcess /NOUNLOAD "${APP_EXECUTABLE_FILENAME}"
  Pop $R0
  StrCmp $R0 "0" app_found app_not_running

  app_found:
    DetailPrint "正在自动关闭已运行的 ${PRODUCT_NAME}..."
    ; 先请求正常退出，给程序一点保存状态的时间
    nsProcess::_CloseProcess /NOUNLOAD "${APP_EXECUTABLE_FILENAME}"
    Sleep 1200

    StrCpy $R1 "0"
    kill_loop:
      nsProcess::_FindProcess /NOUNLOAD "${APP_EXECUTABLE_FILENAME}"
      Pop $R0
      StrCmp $R0 "0" still_running app_not_running

      still_running:
        IntOp $R1 $R1 + 1
        nsProcess::_KillProcess /NOUNLOAD "${APP_EXECUTABLE_FILENAME}"
        Sleep 600
        ${If} $R1 > 5
          nsExec::Exec `%SYSTEMROOT%\System32\taskkill.exe /f /im "${APP_EXECUTABLE_FILENAME}" /fi "USERNAME eq %USERNAME%"`
          Sleep 600
        ${EndIf}
        ${If} $R1 > 10
          ; 实在无法结束（例如以更高权限运行）时不再无限循环，
          ; 让安装流程自行处理文件占用，而不是卡死安装器。
          Goto app_not_running
        ${EndIf}
        Goto kill_loop

  app_not_running:
    nsProcess::_Unload
!macroend

; 装完：欢迎页的“创建桌面快捷方式”没勾时，把 installSection 刚建出来的快捷方式撤掉。
; 默认勾选（DeskState=1/空），静默安装不会设置这个变量，同样按默认保留。
!macro customInstall
  ${If} $DeskState == "0"
    Delete "$newDesktopLink"
    System::Call 'shell32::SHChangeNotify(i 0x8000000, i 0, i 0, i 0)'
  ${EndIf}

  ; 开机自启：勾选时在当前用户的「启动」文件夹放快捷方式，取消时删掉。
  ; 静默安装/更新不设置 $BootState（为空），保持现状，避免升级把用户的自启项弄丢。
  ${If} $BootState == "1"
    CreateShortcut "$SMSTARTUP\${PRODUCT_NAME}.lnk" "$INSTDIR\${APP_EXECUTABLE_FILENAME}" "" "$INSTDIR\${APP_EXECUTABLE_FILENAME}" 0
  ${ElseIf} $BootState == "0"
    Delete "$SMSTARTUP\${PRODUCT_NAME}.lnk"
  ${EndIf}
  !ifmacrodef PROGRESS_STEP
    !insertmacro PROGRESS_STEP 96 "正在写入配置"
    !insertmacro POST_FINISH
  !endif
  ; POST_FINISH 本身是竞态：section 结束时 MUI 往往还没启用“下一步”，消息会被直接丢掉，进度页就卡在 96%。
  ; 兜底：起一个隐藏 PowerShell，轮询到“下一步”真正可点击后再点一次。
  ; 进度页会在外壳窗口上挂属性 BOLUO-INSTALLING（进入时挂、离开时撤），
  ; 脚本只在属性存在时点击，避免完成页出现后被误点关闭。
  nsExec::Exec 'cmd /c set "BOLUO_HWND=$HWNDPARENT" && start "" /b powershell -NoProfile -WindowStyle Hidden -EncodedCommand UwB0AGEAcgB0AC0AUwBsAGUAZQBwACAALQBNAGkAbABsAGkAcwBlAGMAbwBuAGQAcwAgADUAMAAwAAoAJABoACAAPQAgAFsASQBuAHQAUAB0AHIAXQBbAGwAbwBuAGcAXQAkAGUAbgB2ADoAQgBPAEwAVQBPAF8ASABXAE4ARAAKAGkAZgAgACgAJABoACAALQBlAHEAIABbAEkAbgB0AFAAdAByAF0AOgA6AFoAZQByAG8AKQAgAHsAIABlAHgAaQB0ACAAfQAKACQAcwByAGMAIAA9ACAAQAAiAAoAdQBzAGkAbgBnACAAUwB5AHMAdABlAG0AOwAKAHUAcwBpAG4AZwAgAFMAeQBzAHQAZQBtAC4AUgB1AG4AdABpAG0AZQAuAEkAbgB0AGUAcgBvAHAAUwBlAHIAdgBpAGMAZQBzADsACgBwAHUAYgBsAGkAYwAgAGMAbABhAHMAcwAgAEIAbwBsAG8ARgBpAG4AaQBzAGgAIAB7AAoAIAAgAFsARABsAGwASQBtAHAAbwByAHQAKAAiAHUAcwBlAHIAMwAyAC4AZABsAGwAIgAsACAAQwBoAGEAcgBTAGUAdAA9AEMAaABhAHIAUwBlAHQALgBVAG4AaQBjAG8AZABlACkAXQAgAHAAdQBiAGwAaQBjACAAcwB0AGEAdABpAGMAIABlAHgAdABlAHIAbgAgAEkAbgB0AFAAdAByACAARwBlAHQAUAByAG8AcAAoAEkAbgB0AFAAdAByACAAaAAsACAAcwB0AHIAaQBuAGcAIABuAGEAbQBlACkAOwAKACAAIABbAEQAbABsAEkAbQBwAG8AcgB0ACgAIgB1AHMAZQByADMAMgAuAGQAbABsACIAKQBdACAAcAB1AGIAbABpAGMAIABzAHQAYQB0AGkAYwAgAGUAeAB0AGUAcgBuACAASQBuAHQAUAB0AHIAIABHAGUAdABEAGwAZwBJAHQAZQBtACgASQBuAHQAUAB0AHIAIABoACwAIABpAG4AdAAgAGkAZAApADsACgAgACAAWwBEAGwAbABJAG0AcABvAHIAdAAoACIAdQBzAGUAcgAzADIALgBkAGwAbAAiACkAXQAgAHAAdQBiAGwAaQBjACAAcwB0AGEAdABpAGMAIABlAHgAdABlAHIAbgAgAGIAbwBvAGwAIABJAHMAVwBpAG4AZABvAHcAKABJAG4AdABQAHQAcgAgAGgAKQA7AAoAIAAgAFsARABsAGwASQBtAHAAbwByAHQAKAAiAHUAcwBlAHIAMwAyAC4AZABsAGwAIgApAF0AIABwAHUAYgBsAGkAYwAgAHMAdABhAHQAaQBjACAAZQB4AHQAZQByAG4AIABiAG8AbwBsACAASQBzAFcAaQBuAGQAbwB3AEUAbgBhAGIAbABlAGQAKABJAG4AdABQAHQAcgAgAGgAKQA7AAoAIAAgAFsARABsAGwASQBtAHAAbwByAHQAKAAiAHUAcwBlAHIAMwAyAC4AZABsAGwAIgApAF0AIABwAHUAYgBsAGkAYwAgAHMAdABhAHQAaQBjACAAZQB4AHQAZQByAG4AIABJAG4AdABQAHQAcgAgAFMAZQBuAGQATQBlAHMAcwBhAGcAZQAoAEkAbgB0AFAAdAByACAAaAAsACAAdQBpAG4AdAAgAG0ALAAgAEkAbgB0AFAAdAByACAAdwAsACAASQBuAHQAUAB0AHIAIABsACkAOwAKAH0ACgAiAEAACgBBAGQAZAAtAFQAeQBwAGUAIAAtAFQAeQBwAGUARABlAGYAaQBuAGkAdABpAG8AbgAgACQAcwByAGMACgBmAG8AcgAgACgAJABpACAAPQAgADAAOwAgACQAaQAgAC0AbAB0ACAAMQA1ADAAOwAgACQAaQArACsAKQAgAHsACgAgACAAaQBmACAAKAAtAG4AbwB0ACAAWwBCAG8AbABvAEYAaQBuAGkAcwBoAF0AOgA6AEkAcwBXAGkAbgBkAG8AdwAoACQAaAApACkAIAB7ACAAZQB4AGkAdAAgAH0ACgAgACAAaQBmACAAKABbAEIAbwBsAG8ARgBpAG4AaQBzAGgAXQA6ADoARwBlAHQAUAByAG8AcAAoACQAaAAsACAAJwBCAE8ATABVAE8ALQBJAE4AUwBUAEEATABMAEkATgBHACcAKQAgAC0AZQBxACAAWwBJAG4AdABQAHQAcgBdADoAOgBaAGUAcgBvACkAIAB7ACAAZQB4AGkAdAAgAH0ACgAgACAAJABiAHQAbgAgAD0AIABbAEIAbwBsAG8ARgBpAG4AaQBzAGgAXQA6ADoARwBlAHQARABsAGcASQB0AGUAbQAoACQAaAAsACAAMQApAAoAIAAgAGkAZgAgACgAJABiAHQAbgAgAC0AbgBlACAAWwBJAG4AdABQAHQAcgBdADoAOgBaAGUAcgBvACAALQBhAG4AZAAgAFsAQgBvAGwAbwBGAGkAbgBpAHMAaABdADoAOgBJAHMAVwBpAG4AZABvAHcARQBuAGEAYgBsAGUAZAAoACQAYgB0AG4AKQApACAAewAKACAAIAAgACAAWwBCAG8AbABvAEYAaQBuAGkAcwBoAF0AOgA6AFMAZQBuAGQATQBlAHMAcwBhAGcAZQAoACQAYgB0AG4ALAAgADAAeAAwADAARgA1ACwAIABbAEkAbgB0AFAAdAByAF0AOgA6AFoAZQByAG8ALAAgAFsASQBuAHQAUAB0AHIAXQA6ADoAWgBlAHIAbwApACAAfAAgAE8AdQB0AC0ATgB1AGwAbAAKACAAIAAgACAAZQB4AGkAdAAKACAAIAB9AAoAIAAgAFMAdABhAHIAdAAtAFMAbABlAGUAcAAgAC0ATQBpAGwAbABpAHMAZQBjAG8AbgBkAHMAIAAxADAAMAAKAH0A'
!macroend

; 卸载向导第一页：自绘确认页（数据默认保留，勾选后才删除）。
!include "nsDialogs.nsh"
; 读指针文件（自定义数据目录路径）时要用到 TrimNewLines
!include "TextFunc.nsh"

!macro customUnWelcomePage
  UninstPage custom un.UnConfirmPage un.UnConfirmLeave
  ; MUI 的自定义页面回调宏不带 UN 前缀
  !define MUI_PAGE_CUSTOMFUNCTION_SHOW un.UnInstFilesShow
  !define MUI_PAGE_CUSTOMFUNCTION_LEAVE un.UnInstFilesLeave
!macroend

!macro customUninstallPage
  !define MUI_PAGE_CUSTOMFUNCTION_SHOW un.UnFinishShow
!macroend

!macro customUnInstall
  ; 更新安装时 uninstaller 也会跑一遍，这时候不能删数据
  ${if} ${isUpdated}
    Goto boloSkipAppData
  ${endIf}

  ; 安装器创建的开机自启快捷方式：真正卸载时清掉，更新时保留
  ${If} $installMode == "all"
    SetShellVarContext current
  ${EndIf}
  Delete "$SMSTARTUP\${PRODUCT_NAME}.lnk"
  ${If} $installMode == "all"
    SetShellVarContext all
  ${EndIf}

  ${If} ${Silent}
    ; 静默卸载：只有显式带 --delete-app-data 才删
    ClearErrors
    ${GetParameters} $R0
    ${GetOptions} $R0 "--delete-app-data" $R1
    ${If} ${Errors}
      Goto boloSkipAppData
    ${EndIf}
  ${Else}
    ${If} $boloDeleteAppData != 1
      Goto boloSkipAppData
    ${EndIf}
  ${EndIf}

  DetailPrint "正在清除应用数据…"

  ; 与 electron-builder 自带逻辑一致：全机器安装时切到"当前用户"上下文再删
  ${if} $installMode == "all"
    SetShellVarContext current
  ${endif}

  RMDir /r "$APPDATA\Baoluo"
  ; 更名/改 productName 之前留下的历史目录（见 src/main/userData.ts）
  RMDir /r "$APPDATA\宝螺"
  RMDir /r "$APPDATA\bee"
  RMDir /r "$APPDATA\XiaoMiFeng"
  RMDir /r "$LOCALAPPDATA\baoluo-updater"
  RMDir /r "$LOCALAPPDATA\bee-updater"
  RMDir /r "$LOCALAPPDATA\Baoluo"
  ; 老版本（v0.9.x）的默认数据目录写在 C:\Baoluo\data，升级过的用户可能还留着
  RMDir /r "C:\Baoluo\data"

  ; 用户可能把数据目录改到了别的盘（设置 → 通用设置 → 数据目录），
  ; 指针文件里记着路径，这里一并清掉，避免卸载后残留几 GB。
  ClearErrors
  FileOpen $R2 "$APPDATA\Baoluo\data-root.txt" r
  ${IfNot} ${Errors}
    FileRead $R2 $R3
    FileClose $R2
    ${TrimNewLines} "$R3" $R3
    ${If} $R3 != ""
      DetailPrint "正在清除自定义数据目录：$R3"
      RMDir /r "$R3"
    ${EndIf}
  ${EndIf}

  ; 老版本的指针文件在 C:\Baoluo\data 下，同样要认
  ClearErrors
  FileOpen $R2 "C:\Baoluo\data\data-root.txt" r
  ${IfNot} ${Errors}
    FileRead $R2 $R3
    FileClose $R2
    ${TrimNewLines} "$R3" $R3
    ${If} $R3 != ""
      DetailPrint "正在清除自定义数据目录：$R3"
      RMDir /r "$R3"
    ${EndIf}
  ${EndIf}

  ${if} $installMode == "all"
    SetShellVarContext all
  ${endif}

  boloSkipAppData:
  ; 卸载完成：自动进入自绘完成页
  ${IfNot} ${Silent}
    System::Call 'user32::PostMessage(p $HWNDPARENT, i 0x0111, i 1, i 0) i'
  ${EndIf}
!macroend
