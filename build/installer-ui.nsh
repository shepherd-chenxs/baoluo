; 宝螺 · 安装器界面（仿班底安装器的自绘三页）
;
; 版式说明：
;   · 欢迎页：无边框窗口 + 居中图标/字标 + “立即安装”主按钮 + 折叠的“自定义安装”
;             （安装路径 / 桌面快捷方式）+ 开源许可勾选；
;   · 进度页：左上角品牌角标、居中图标与标语、底部自绘进度条；
;   · 完成页：与进度页同一张画布，进度条定格 100%，主按钮换成“立即启动”。
;
; 2026-12-02 参照 E:\CodeSpace\github\bandi 的 installer.nsi 改写，
; 去掉班底独有的“开机自动启动”和外部服务内容，换成宝螺的文案与品牌色。

!ifndef BUILD_UNINSTALLER

  !define CANVAS_COMPACT  198
  !define CANVAS_EXPANDED 246
  !define ROW_Y_COMPACT   176
  !define ROW_Y_EXPANDED  226

  ; SetCtlColors 使用 0xRRGGBB；GDI 画刷（COLORREF）使用 0x00BBGGRR，两类分开定义。
  !define CLR_BLUE         0x007AFF
  !define CLR_CAPTION      0x00FF7A00
  !define CLR_WHITE        0xFFFFFF
  !define CLR_DARK         0x1D1D1F
  !define CLR_GRAY         0x5F6672
  ; 浏览按钮描边（SetCtlColors 用 0xRRGGBB）
  !define CLR_BTN_BORDER   0xBCC2CB
  !define CLR_BTN_OFF      0xE2E4E8
  !define CLR_BTN_OFFTXT   0x5F6672
  !define CLR_BTN_FILL     0xF7F9FC
  !define CLR_BTN_GDI      0x001F1D1D
  !define CLR_BLUE_GDI     0x00FF7A00
  !define CLR_BTN_OFF_GDI  0x00EEEAE9

  !define CLR_PAGE       0xF7F8FA
  !define CLR_TRACK      0xE7EAF0
  !define CLR_PAGETEXT   0x1D1D1F
  !define CLR_PAGESUB    0x86868B
  !define CLR_PAGESTATUS 0x6B7280

  Var MainDialog
  Var MainBg
  Var HeroBar
  Var HeroIcon
  Var HeroIconH
  Var HeroWord
  Var InstallBtn
  Var PathField
  Var PathFrame

  Var BrdBtnFrame
  Var BrowseBtn
  Var DeskChk
  Var BootChk
  Var AgreeChk
  Var AgreeText
  Var AgreeLink
  Var CustomToggle
  Var CustomArrow
  Var CustomOpen

  Var AgreeState
  Var Dragging
  Var DragLastX
  Var DragLastY
  Var DragWinX
  Var DragWinY
  Var FinishDialog
  Var FinishIcon
  Var FinishTitle
  Var FinishBtn

  Var BodyFont
  Var MidFont
  Var BigFont
  Var TitleFont
  Var ArrowFont
  Var ScaleX
  Var ScaleY
  Var DeskState
  Var BootState
  Var BtnMin
  Var BtnClose
  Var CapFont
  Var BrandFont

  Var PageBg
  Var PageBrandIcon
  Var PageBrandName
  Var PageTitle
  Var PageSub
  Var PageTrack
  Var PageFill
  Var PagePercent
  Var PageStatus
  Var PageBarX
  Var PageBarY
  Var PageBarW
  Var PageBarH



  ; ---------------- 共用函数 ----------------
  ; $0 = 画布高度（对话框单位）
  Function ApplyCanvasHeight
    Push $0
    Push $1
    Push $2
    Push $3
    StrCpy $3 $0
    StrCpy $0 331
    Call UX
    StrCpy $2 $1
    StrCpy $0 $3
    Call UY
    StrCpy $3 $1
    System::Call 'user32::SetWindowPos(p $HWNDPARENT, p0, i0, i0, i $2, i $3, i 0x0006)'
    System::Call 'user32::SetWindowPos(p $MainDialog, p0, i0, i0, i r2, i r3, i 0x0006)'
    Pop $3
    Pop $2
    Pop $1
    Pop $0
  FunctionEnd

  ; 按对话框单位重新定位一个控件（HDL 传句柄变量，X/Y/W/H 可传变量）
  !macro PLACE_CTL HDL X Y W HH
    StrCpy $3 ${X}
    IntOp $3 $3 * $ScaleX
    IntOp $3 $3 / 1000
    StrCpy $4 ${Y}
    IntOp $4 $4 * $ScaleY
    IntOp $4 $4 / 1000
    StrCpy $6 ${W}
    IntOp $6 $6 * $ScaleX
    IntOp $6 $6 / 1000
    StrCpy $7 ${HH}
    IntOp $7 $7 * $ScaleY
    IntOp $7 $7 / 1000
    System::Call 'user32::SetWindowPos(p ${HDL}, p 0, i $3, i $4, i $6, i $7, i 0x0014)'
  !macroend

  ; $0 = 协议行 Y（对话框单位）：整行跟随画布高度移动
  Function LayoutBottomRow
    StrCpy $R2 $0
    !insertmacro PLACE_CTL $AgreeChk 10 $R2 14 14
    !insertmacro PLACE_CTL $AgreeText 26 $R2 36 14
    !insertmacro PLACE_CTL $AgreeLink 64 $R2 52 14
    System::Call 'user32::InvalidateRect(p $AgreeChk, p 0, i 1)'
    System::Call 'user32::InvalidateRect(p $AgreeText, p 0, i 1)'
    System::Call 'user32::InvalidateRect(p $AgreeLink, p 0, i 1)'
  FunctionEnd

  ; $0 = 1 表示已勾选协议：切换安装按钮的底色与文字颜色
  Function SetInstallState
    ${If} $0 = 1
      SetCtlColors $InstallBtn "${CLR_WHITE}" "${CLR_DARK}"
    ${Else}
      SetCtlColors $InstallBtn "${CLR_BTN_OFFTXT}" "${CLR_BTN_OFF}"
    ${EndIf}
    System::Call 'user32::InvalidateRect(p $InstallBtn, p 0, i 1)'
  FunctionEnd

  ; 字体高度沿用班底的点值（-11/-13/-20/-22）：CreateFont 的点值本身会随系统 DPI 放大，
; 再乘 ScaleY 会二次放大，导致文字把控件撑满、被上下裁切。
  Function CreateUiFonts
    CreateFont $BodyFont "Microsoft YaHei UI" "-11" "400"
    CreateFont $BrandFont "Microsoft YaHei UI" "-12" "700"
    CreateFont $MidFont "Microsoft YaHei UI" "-13" "700"
    CreateFont $CapFont "Microsoft YaHei UI" "-13" "400"
    CreateFont $BigFont "Microsoft YaHei UI" "-20" "700"
    CreateFont $TitleFont "Microsoft YaHei UI" "-22" "400"
    ; 折叠图标用系统图标字体：chevron 的角度和线条比普通字符更像 UI 图标
    CreateFont $ArrowFont "Segoe MDL2 Assets" "-6" "400"
  FunctionEnd

  ; $0 = EDIT 句柄：单行 EDIT 的文字总是贴着顶边画，多行 EDIT 可以用 EM_SETRECTNP
  ; 把排版矩形上下收紧，让唯一的一行文字落在控件正中（路径框因此可以做得更高）。
  Function CenterEditText
    Push $0
    Push $1
    Push $2
    Push $3
    Push $4
    Push $5
    Push $6
    Push $7
    Push $8
    Push $9

    StrCpy $9 $0 ; 控件句柄

    ; 水平内边距 5u → 像素（EM_SETRECTNP 会覆盖 EM_SETMARGINS，所以直接写进排版矩形）
    StrCpy $0 5
    Call UX
    StrCpy $8 $1

    ; 客户区尺寸（对话框单位换算后的实际像素）
    System::Alloc 16
    Pop $1
    System::Call 'user32::GetClientRect(p r9, p r1)'
    System::Call '*$1(i .r2, i .r3, i .r4, i .r5)' ; left / top / right / bottom
    System::Free $1

    ; 取控件字体的行高
    SendMessage $9 ${WM_GETFONT} 0 0 $1
    System::Call 'user32::GetDC(p 0) p .r6'
    System::Call 'gdi32::SelectObject(p r6, p r1) p .r7'
    System::Alloc 64
    Pop $2
    System::Call 'gdi32::GetTextMetrics(p r6, p r2) i .r3'
    System::Call '*$2(i .r1)' ; TEXTMETRIC.tmHeight
    System::Free $2
    System::Call 'gdi32::SelectObject(p r6, p r7)'
    System::Call 'user32::ReleaseDC(p 0, p r6)'

    ; 上下留出等量空白：(客户区高 - 行高) / 2
    IntOp $3 $5 - $1
    ${If} $3 < 0
      StrCpy $3 0
    ${EndIf}
    IntOp $3 $3 / 2
    IntOp $7 $3 + $1 ; 排版矩形底边 = 顶边 + 行高

    System::Alloc 16
    Pop $2
    System::Call '*$2(i $8, i $3, i $4, i $7)'
    SendMessage $9 ${EM_SETRECTNP} 0 $2
    System::Free $2

    Pop $9
    Pop $8
    Pop $7
    Pop $6
    Pop $5
    Pop $4
    Pop $3
    Pop $2
    Pop $1
    Pop $0
  FunctionEnd

  ; 大图标留给任务栏/Alt-Tab；小图标清空，标题栏左上角不显示图标
  Function ApplyWindowIcon
    Push $0
    Push $1
    Push $2
    System::Call 'user32::GetSystemMetrics(i 11) i .r0'
    System::Call 'user32::GetSystemMetrics(i 12) i .r1'
    System::Call 'user32::LoadImage(p 0, t "$PLUGINSDIR\app.ico", i 1, i r0, i r1, i 0x10) p .r2'
    SendMessage $HWNDPARENT ${WM_SETICON} 1 $2
    SendMessage $HWNDPARENT ${WM_SETICON} 0 0
    Pop $2
    Pop $1
    Pop $0
  FunctionEnd

  Function OnGuiInitCustom
    Call FixWindowStyle
    SendMessage $HWNDPARENT ${WM_SETTEXT} 0 "STR:"
    Call TintCaption
  FunctionEnd

  ; 无边框窗口：去掉整个系统标题栏（图标与最小化/最大化/关闭改由自定义控件承担）
  Function FixWindowStyle
    System::Call 'user32::GetWindowLong(p $HWNDPARENT, i -16) i .r0'
    IntOp $0 $0 & 0xFF3BFFFF ; 清除 WS_CAPTION 与 WS_THICKFRAME
    System::Call 'user32::SetWindowLong(p $HWNDPARENT, i -16, i r0)'
    ; Windows 11 圆角（Win10 不支持时静默失败）
    System::Call '*(&i4 2) p .r4'
    System::Call 'dwmapi::DwmSetWindowAttribute(p $HWNDPARENT, i 33, p r4, i 4)'
    System::Free $r4
    ; 关掉 DWM 画的那圈系统边框：它是矩形的，不跟圆角走，四角会露出黑色直角线
    ; DWMWA_BORDER_COLOR=34, DWMWA_COLOR_NONE=0xFFFFFFFE
    System::Call '*(&i4 -2) p .r4'
    System::Call 'dwmapi::DwmSetWindowAttribute(p $HWNDPARENT, i 34, p r4, i 4)'
    System::Free $r4
    System::Call 'user32::SetWindowPos(p $HWNDPARENT, p0, i0, i0, i0, i0, i 0x0027)'
  FunctionEnd

  Function TintCaption
    System::Call '*(&i4 ${CLR_CAPTION}) p .r4'
    System::Call 'dwmapi::DwmSetWindowAttribute(p $HWNDPARENT, i 35, p r4, i 4)'
    System::Free $r4
    System::Call 'user32::SetWindowPos(p $HWNDPARENT, p0, i0, i0, i0, i0, i 0x0027)'
  FunctionEnd

  ; 从页面对话框（331u x 193u）实测对话框单位到像素的比例（千分比）
  Function MeasureScale
    System::Alloc 16
    Pop $0
    System::Call 'user32::GetWindowRect(p $MainDialog, p $0)'
    System::Call '*$0(i .r1, i .r2, i .r3, i .r4)'
    System::Free $0
    IntOp $1 $3 - $1
    IntOp $2 $4 - $2
    IntOp $ScaleX $1 * 1000
    IntOp $ScaleX $ScaleX / 331
    IntOp $ScaleY $2 * 1000
    IntOp $ScaleY $ScaleY / 193
  FunctionEnd

  ; $0(对话框单位) → $1(像素，横向)
  Function UX
    IntOp $1 $0 * $ScaleX
    IntOp $1 $1 / 1000
  FunctionEnd

  ; $0(对话框单位) → $1(像素，纵向)
  Function UY
    IntOp $1 $0 * $ScaleY
    IntOp $1 $1 / 1000
  FunctionEnd

  Function CleanChrome
    ShowWindow $mui.Button.Next ${SW_HIDE}
    ShowWindow $mui.Button.Back ${SW_HIDE}
    ShowWindow $mui.Button.Cancel ${SW_HIDE}
    ShowWindow $mui.Branding.Background ${SW_HIDE}
    ShowWindow $mui.Branding.Text ${SW_HIDE}
    ShowWindow $mui.Line.Standard ${SW_HIDE}
    ; MUI 的页面头部：安装完成时会被自动填成「安装完成 / 安装程序已成功…」
    ; 并显示在主窗口最上层（盖住自绘完成页的白底 + 文案），整组移出窗口。
    ShowWindow $mui.Header.Background ${SW_HIDE}
    ShowWindow $mui.Header.Text ${SW_HIDE}
    ShowWindow $mui.Header.SubText ${SW_HIDE}
    ShowWindow $mui.Header.Image ${SW_HIDE}
    ; MUI 页面切换会重新显示品牌文字与按钮，直接移出窗口外（移动不会被重置）
    System::Call 'user32::SetWindowPos(p $mui.Branding.Text, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Branding.Background, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Line.Standard, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Header.Background, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Header.Text, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Header.SubText, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Header.Image, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Button.Next, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Button.Back, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    System::Call 'user32::SetWindowPos(p $mui.Button.Cancel, p0, i -3000, i -3000, i0, i0, i 0x0005)'
    SendMessage $HWNDPARENT ${WM_SETTEXT} 0 "STR:"
    Call TintCaption
    Call FixWindowStyle
    Call HideHeaderStrip
  FunctionEnd

  ; MUI 头部区域控件位于主窗口顶部且带 SS_NOTIFY，透明显示但会吞掉自定义标题栏按钮的点击，
  ; 把它们全部移出屏幕。页面自身控件都在内层对话框中，不受影响。
  Function HideHeaderStrip
    Push $0
    Push $1
    Push $2
    Push $3
    Push $4
    Push $5
    System::Alloc 16
    Pop $2
    System::Alloc 16
    Pop $3
    System::Call 'user32::GetWindowRect(p $HWNDPARENT, p r2)'
    System::Call '*$2(i .r4, i .r5)'
    System::Call 'user32::GetWindow(p $HWNDPARENT, i 5) p .r0'
  HideHeaderStrip_loop:
    IntCmp $0 0 HideHeaderStrip_done
    ; 跳过对话框窗口（内层页面对话框也是主窗口顶部子控件，不能动）
    System::Call 'user32::GetClassName(p r0, t .r1, i 32)'
    StrCmp $1 "#32770" HideHeaderStrip_next 0
    System::Call 'user32::GetWindowRect(p r0, p r3)'
    System::Call '*$3(i .r1, i .r1)'
    IntOp $1 $1 - $5
    IntCmp $1 120 HideHeaderStrip_hide HideHeaderStrip_hide HideHeaderStrip_next
  HideHeaderStrip_hide:
    System::Call 'user32::SetWindowPos(p r0, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  HideHeaderStrip_next:
    System::Call 'user32::GetWindow(p r0, i 2) p .r0'
    Goto HideHeaderStrip_loop
  HideHeaderStrip_done:
    System::Free $2
    System::Free $3
    Pop $5
    Pop $4
    Pop $3
    Pop $2
    Pop $1
    Pop $0
  FunctionEnd

  ; 从提取到临时目录的 .ico 加载指定像素尺寸的图标，结果放栈顶
  Function LoadHeroIcon
    Exch $0
    Push $1
    Push $2
    StrCpy $2 $0
    System::Call 'user32::LoadImage(p 0, t "$PLUGINSDIR\app.ico", i 1, i r2, i r2, i 0x10) p .r0'
    Pop $2
    Pop $1
    Exch $0
  FunctionEnd

  Function BtnMinClick
    System::Call 'user32::ShowWindow(p $HWNDPARENT, i 6)' ; SW_MINIMIZE
  FunctionEnd

  Function BtnCloseClick
    SendMessage $HWNDPARENT 0x0010 0 0 ; WM_CLOSE
  FunctionEnd

  ; 无边框窗口的拖动定时器：轮询鼠标左键，在顶部图标/标题/空白区域按下并移动时
  ; 直接移动外层安装器窗口。NSIS 的 System 回调不能当窗口过程用，所以用 nsDialogs 定时器。
  Function OnDragTimer
    Push $0
    Push $1
    Push $2
    Push $3
    Push $4
    Push $5
    Push $6
    Push $7
    Push $8
    Push $9

    System::Alloc 8
    Pop $0
    System::Call 'user32::GetCursorPos(p r0)'
    System::Call '*$0(i .r1, i .r2)'
    System::Free $0

    System::Call 'user32::GetAsyncKeyState(i 1) i .r3'
    IntOp $3 $3 & 0x8000
    ${If} $3 = 0
      StrCpy $Dragging 0
      Goto drag_timer_done
    ${EndIf}

    System::Alloc 16
    Pop $0
    System::Call 'user32::GetWindowRect(p $HWNDPARENT, p r0)'
    System::Call '*$0(i .r4, i .r5, i .r6, i .r7)'
    System::Free $0

    IntOp $8 $1 - $4
    IntOp $9 $2 - $5

    ; 已经开始拖动：不再限制区域，跟随鼠标移动
    ${If} $Dragging = 1
      IntOp $0 $1 - $DragLastX
      IntOp $6 $2 - $DragLastY
      ${If} $0 != 0
      ${OrIf} $6 != 0
        IntOp $4 $DragWinX + $0
        IntOp $5 $DragWinY + $6
        System::Call 'user32::SetWindowPos(p $HWNDPARENT, p 0, i $4, i $5, i 0, i 0, i 0x0015)'
        StrCpy $DragWinX $4
        StrCpy $DragWinY $5
        StrCpy $DragLastX $1
        StrCpy $DragLastY $2
      ${EndIf}
      Goto drag_timer_done
    ${EndIf}

    ; 只允许从顶部图标/标题/空白区开始拖动（避开主按钮、折叠开关和窗口按钮）
    IntOp $0 $ScaleY * 110
    IntOp $0 $0 / 1000
    ${If} $9 < 0
    ${OrIf} $9 > $0
      Goto drag_timer_done
    ${EndIf}
    IntOp $0 $ScaleX * 270
    IntOp $0 $0 / 1000
    IntOp $6 $ScaleY * 20
    IntOp $6 $6 / 1000
    ${If} $8 > $0
    ${AndIf} $9 < $6
      Goto drag_timer_done
    ${EndIf}

    StrCpy $Dragging 1
    StrCpy $DragWinX $4
    StrCpy $DragWinY $5
    StrCpy $DragLastX $1
    StrCpy $DragLastY $2

    drag_timer_done:
    Pop $9
    Pop $8
    Pop $7
    Pop $6
    Pop $5
    Pop $4
    Pop $3
    Pop $2
    Pop $1
    Pop $0
  FunctionEnd

  ; ---------------- 1. 欢迎页 ----------------
  Function MainPage
    ${If} ${Silent}
      Abort
    ${EndIf}
    nsDialogs::Create 1044
    Pop $MainDialog
    nsDialogs::SetRTL $(^RTL)
    Call CleanChrome
    Call MeasureScale
    StrCpy $0 ${CANVAS_EXPANDED}
    Call ApplyCanvasHeight
    InitPluginsDir
    !ifdef MUI_ICON
      File "/oname=$PLUGINSDIR\app.ico" "${MUI_ICON}"
    !endif
    Call ApplyWindowIcon

    Call CreateUiFonts

    ; 整页底色：白，保证浅灰主按钮与圆角边缘都能干净显示
    ${NSD_CreateLabel} 0u 0u 331u ${CANVAS_EXPANDED}u ""
    Pop $MainBg
    SetCtlColors $MainBg "${CLR_WHITE}" "${CLR_WHITE}"

    ; 顶部头图区：整页浅色，图标与产品名深色。头图三件套还是无边框窗口的拖拽区。
    ${NSD_CreateIcon} 143u 30u 44u 44u ""
    Pop $HeroIcon
    StrCpy $0 44
    Call UX
    Push $1
    Call LoadHeroIcon
    Pop $HeroIconH
    SendMessage $HeroIcon 0x0170 $HeroIconH 0
    SetCtlColors $HeroIcon "" "${CLR_WHITE}"
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}" 0 0u 78u 331u 22u "${PRODUCT_NAME}"
    Pop $HeroWord
    SendMessage $HeroWord ${WM_SETFONT} $BigFont 0
    SetCtlColors $HeroWord "${CLR_DARK}" "${CLR_WHITE}"

    ; 大按钮：单个 STATIC 铺底色 + SetWindowRgn 裁圆角，避免位图在 DPI 下出现黑边
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 110u 118u 111u 24u "立即安装"
    Pop $InstallBtn
    SendMessage $InstallBtn ${WM_SETFONT} $MidFont 0
    ${NSD_OnClick} $InstallBtn InstallBtnClick
    StrCpy $0 111
    Call UX
    StrCpy $R6 $1
    StrCpy $0 24
    Call UY
    StrCpy $R7 $1
    IntOp $R8 $R7 / 2
    System::Call 'gdi32::CreateRoundRectRgn(i 0, i 0, i $R6, i $R7, i $R8, i $R8) p .r8'
    System::Call 'user32::SetWindowRgn(p $InstallBtn, p $8, i 1)'
    StrCpy $0 0
    Call SetInstallState
    StrCpy $AgreeState 0

    ; 自定义安装区域：路径框（22u 高）
    ; 外圈 1u 描边 + 内层无边框白底 EDIT：描边由实心 STATIC 画出，
    ; 不用 EDIT 的 WS_BORDER——EM_SETRECTNP 收窄排版矩形时，原生右边框
    ; 会在文字行的高度范围内被擦掉一段，看起来像缺了一块。
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}" 0 10u 172u 271u 22u ""
    Pop $PathFrame
    SetCtlColors $PathFrame "${CLR_BTN_BORDER}" "${CLR_BTN_BORDER}"
    ${NSD_OnClick} $PathFrame PathFrameClick
    ; 多行 EDIT（ES_AUTOHSCROLL 保证不换行），再用 CenterEditText 收窄排版矩形，
    ; 让单行路径在 22u 高的框里垂直居中。
    nsDialogs::CreateControl EDIT "${WS_CHILD}|${WS_VISIBLE}|${WS_TABSTOP}|${ES_LEFT}|${ES_MULTILINE}|${ES_AUTOHSCROLL}" 0 11u 173u 269u 20u "$INSTDIR"
    Pop $PathField
    SendMessage $PathField ${WM_SETFONT} $BodyFont 0
    SetCtlColors $PathField "${CLR_DARK}" "${CLR_WHITE}"
    StrCpy $0 $PathField
    Call CenterEditText
    ; 浏览按钮：外圈 1u 描边 + 内层白底（两层都是实心 STATIC，
    ; 比 1u 细条可靠——透明标签的细边在部分 DPI 下会漏画顶边）
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}" 0 284u 172u 36u 22u ""
    Pop $BrdBtnFrame
    SetCtlColors $BrdBtnFrame "${CLR_BTN_BORDER}" "${CLR_BTN_BORDER}"
    ${NSD_OnClick} $BrdBtnFrame BrowseInstallDirectory
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 285u 173u 34u 20u "浏览"
    Pop $BrowseBtn
    SendMessage $BrowseBtn ${WM_SETFONT} $BodyFont 0
    SetCtlColors $BrowseBtn "${CLR_DARK}" "${CLR_WHITE}"
    ${NSD_OnClick} $BrowseBtn BrowseInstallDirectory

    ${NSD_CreateCheckbox} 10u 204u 80u 11u "创建桌面快捷方式"
    Pop $DeskChk
    SendMessage $DeskChk ${WM_SETFONT} $BodyFont 0
    SendMessage $DeskChk ${BM_SETCHECK} ${BST_CHECKED} 0
    ; 去掉复选框自带的灰色底块，和白色页面融为一体
    SetCtlColors $DeskChk "${CLR_DARK}" "${CLR_WHITE}"

    ; 开机自启：默认不勾选；升级安装时如果「启动」文件夹里已有快捷方式则自动勾上，
    ; 避免更新后把用户之前开启的自启项弄丢。
    ${NSD_CreateCheckbox} 92u 204u 64u 11u "开机自启"
    Pop $BootChk
    SendMessage $BootChk ${WM_SETFONT} $BodyFont 0
    SetCtlColors $BootChk "${CLR_DARK}" "${CLR_WHITE}"
    StrCpy $BootState 0
    ${If} ${FileExists} "$SMSTARTUP\${PRODUCT_NAME}.lnk"
      StrCpy $BootState 1
      SendMessage $BootChk ${BM_SETCHECK} ${BST_CHECKED} 0
    ${EndIf}

    ; 底部协议行（默认展开安装选项，协议行靠左）
    ${NSD_CreateCheckbox} 10u ${ROW_Y_COMPACT}u 14u 14u ""
    Pop $AgreeChk
    SetCtlColors $AgreeChk "${CLR_DARK}" "${CLR_WHITE}"
    ${NSD_OnClick} $AgreeChk AgreeClick
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 26u ${ROW_Y_COMPACT}u 36u 14u "阅读并同意"
    Pop $AgreeText
    SendMessage $AgreeText ${WM_SETFONT} $BodyFont 0
    SetCtlColors $AgreeText "${CLR_GRAY}" "${CLR_WHITE}"
    ${NSD_OnClick} $AgreeText AgreeToggle
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 64u ${ROW_Y_COMPACT}u 52u 14u "开源许可（MIT）"
    Pop $AgreeLink
    SendMessage $AgreeLink ${WM_SETFONT} $BodyFont 0
    SetCtlColors $AgreeLink "${CLR_BLUE}" "${CLR_WHITE}"
    ${NSD_OnClick} $AgreeLink AgreeLinkClick

    ; 「自定义安装」开关：文字和折叠图标分成两个 STATIC，图标用系统图标字体
    ; Segoe MDL2 Assets 的 chevron（比普通字符角度更舒展、也更像 UI 图标）
    ; 图标字符：U+E70E（向上，展开态）/ U+E70D（向下，收起态）
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 116u 146u 92u 20u "默认安装"
    Pop $CustomToggle
    SendMessage $CustomToggle ${WM_SETFONT} $BodyFont 0
    SetCtlColors $CustomToggle "${CLR_DARK}" "${CLR_WHITE}"
    ${NSD_OnClick} $CustomToggle CustomToggleClick
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 179u 146u 12u 20u ""
    Pop $CustomArrow
    SendMessage $CustomArrow ${WM_SETFONT} $ArrowFont 0
    SetCtlColors $CustomArrow "${CLR_DARK}" "${CLR_WHITE}"
    ${NSD_OnClick} $CustomArrow CustomToggleClick
    StrCpy $CustomOpen 1

    ; 默认展开：安装路径、浏览按钮、桌面快捷方式直接可见
    StrCpy $0 ${ROW_Y_EXPANDED}
    Call LayoutBottomRow

    ; 标题栏右侧自绘按钮：最小化 / 关闭

    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 279u 2u 24u 16u "−"
    Pop $BtnMin
    SendMessage $BtnMin ${WM_SETFONT} $CapFont 0
    SetCtlColors $BtnMin "${CLR_DARK}" "${CLR_WHITE}"
    ${NSD_OnClick} $BtnMin BtnMinClick
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 303u 2u 26u 16u "×"
    Pop $BtnClose
    SendMessage $BtnClose ${WM_SETFONT} $CapFont 0
    SetCtlColors $BtnClose "${CLR_DARK}" "${CLR_WHITE}"
    ${NSD_OnClick} $BtnClose BtnCloseClick

    ; 头图背景（最后创建，位于最底层）；和整页一样用白色
    ${NSD_CreateLabel} 0u 0u 331u 147u ""
    Pop $HeroBar
    SetCtlColors $HeroBar "" "${CLR_WHITE}"


    System::Call 'user32::SetWindowPos(p $MainBg, p 1, i 0, i 0, i 0, i 0, i 0x0013)'
    ${NSD_CreateTimer} OnDragTimer 30

    nsDialogs::Show
    System::Call 'user32::DestroyIcon(p rHeroIconH)'
  FunctionEnd

  Function InstallBtnClick
    ${If} $AgreeState = 1
      GetDlgItem $0 $HWNDPARENT 1
      SendMessage $0 ${BM_CLICK} 0 0
    ${EndIf}
  FunctionEnd

  Function AgreeClick
    SendMessage $AgreeChk ${BM_GETCHECK} 0 0 $0
    ${If} $0 = ${BST_CHECKED}
      StrCpy $AgreeState 1
    ${Else}
      StrCpy $AgreeState 0
    ${EndIf}
    StrCpy $0 $AgreeState
    Call SetInstallState
  FunctionEnd

  ; 点击“阅读并同意”文字等同于点勾选框
  Function AgreeToggle
    SendMessage $AgreeChk ${BM_CLICK} 0 0
  FunctionEnd

  Function AgreeLinkClick
    ExecShell "open" "https://github.com/shepherd-chenxs/baoluo/blob/main/LICENSE"
  FunctionEnd

  Function CustomToggleClick
    ${If} $CustomOpen = 1
      StrCpy $CustomOpen 0
      ShowWindow $PathField ${SW_HIDE}
      ShowWindow $PathFrame ${SW_HIDE}
      ShowWindow $BrowseBtn ${SW_HIDE}
      ShowWindow $BrdBtnFrame ${SW_HIDE}
      ShowWindow $DeskChk ${SW_HIDE}
      ShowWindow $BootChk ${SW_HIDE}
      StrCpy $0 ${ROW_Y_COMPACT}
      Call LayoutBottomRow
      StrCpy $0 ${CANVAS_COMPACT}
      Call ApplyCanvasHeight
      SendMessage $CustomToggle ${WM_SETTEXT} 0 "STR:自定义安装"
      SendMessage $CustomArrow ${WM_SETTEXT} 0 "STR:"
      !insertmacro PLACE_CTL $CustomArrow 183 146 12 20
    ${Else}
      StrCpy $CustomOpen 1
      StrCpy $0 ${CANVAS_EXPANDED}
      Call ApplyCanvasHeight
      StrCpy $0 ${ROW_Y_EXPANDED}
      Call LayoutBottomRow
      ShowWindow $PathField ${SW_SHOW}
      ShowWindow $PathFrame ${SW_SHOW}
      ShowWindow $BrowseBtn ${SW_SHOW}
      ShowWindow $BrdBtnFrame ${SW_SHOW}
      ShowWindow $DeskChk ${SW_SHOW}
      ShowWindow $BootChk ${SW_SHOW}
      SendMessage $CustomToggle ${WM_SETTEXT} 0 "STR:默认安装"
      SendMessage $CustomArrow ${WM_SETTEXT} 0 "STR:"
      !insertmacro PLACE_CTL $CustomArrow 179 146 12 20
    ${EndIf}
  FunctionEnd

  Function MainPageLeave

    ${NSD_KillTimer} OnDragTimer
    ${NSD_GetText} $PathField $0
    ${If} $0 != ""
      StrCpy $INSTDIR $0
    ${EndIf}
    SendMessage $DeskChk ${BM_GETCHECK} 0 0 $DeskState
    SendMessage $BootChk ${BM_GETCHECK} 0 0 $BootState
    ; 后续页面沿用展开后的画布高度
    StrCpy $0 ${CANVAS_EXPANDED}
    Call ApplyCanvasHeight
  FunctionEnd

  ; 点在 1u 描边上时，把焦点交给输入框并全选路径（与点输入框本身区分开）
  Function PathFrameClick
    System::Call 'user32::SetFocus(p $PathField)'
    SendMessage $PathField ${EM_SETSEL} 0 -1
  FunctionEnd

  Function BrowseInstallDirectory
    ${NSD_GetText} $PathField $0
    nsDialogs::SelectFolderDialog "选择 ${PRODUCT_NAME} 的安装文件夹" $0
    Pop $1
    ${If} $1 != error
      SendMessage $PathField ${WM_SETTEXT} 0 "STR:$1"
    ${EndIf}
  FunctionEnd

  ; ---------------- 2. 安装进度页 ----------------
  ; 以内层对话框为父窗口创建 STATIC；$R0 = 内层对话框句柄，结果句柄放在 $R1
  !macro PAGE_STATIC STYLE TEXT
    System::Call 'user32::CreateWindowEx(i 0, t "Static", t "${TEXT}", i ${STYLE}, i $7, i $8, i $9, i $2, p $R0, p 0, p 0, p 0) p .R1'
  !macroend
  ; 真 Button 控件变体（外层窗口子控件）：ID 2 = IDCANCEL
  !macro PAGE_BUTTON_TOP ID TEXT
    System::Call 'user32::CreateWindowEx(i 0, t "Button", t "${TEXT}", i 0x50008000, i $7, i $8, i $9, i $2, p $HWNDPARENT, p ${ID}, p 0, p 0) p .R1'
  !macroend
  ; 对话框单位 → 像素：$7 = X，$8 = Y
  !macro PAGE_POS XU YU
    StrCpy $0 ${XU}
    Call UX
    StrCpy $7 $1
    StrCpy $0 ${YU}
    Call UY
    StrCpy $8 $1
  !macroend
  ; 对话框单位 → 像素：$9 = 宽，$2 = 高
  !macro PAGE_SIZE WU HU
    StrCpy $0 ${WU}
    Call UX
    StrCpy $9 $1
    StrCpy $0 ${HU}
    Call UY
    StrCpy $2 $1
  !macroend
  ; 安装脚本里的一步：${PCT} = 0..100，${TEXT} = 左下角状态文字（留空表示不改）
  !macro PROGRESS_STEP PCT TEXT
    StrCpy $0 ${PCT}
    StrCpy $1 "${TEXT}"
    Call ProgressApply
  !macroend
  ; 安装结束后把 IDOK 投递给外层窗口：Section 返回、MUI 重新启用“下一步”之后，
  ; 这条消息会被处理，从而自动进入自绘完成页（NSIS 3.0.4 没有 SetTimer，无法轮询）。
  !macro POST_FINISH
    System::Call 'user32::PostMessage(p $HWNDPARENT, i 0x0111, i 1, i 0) i'
  !macroend

Function InstFilesShow
    Call CleanChrome
    StrCpy $R0 $mui.InstFilesPage

    ; 以客户区宽度反推对话框单位 → 像素比例
    System::Alloc 16
    Pop $0
    System::Call 'user32::GetClientRect(p $HWNDPARENT, p $0)'
    System::Call '*$0(i .r1, i .r2, i .r3, i .r4)'
    System::Free $0
    IntOp $ScaleX $3 - $1
    IntOp $ScaleX $ScaleX * 1000
    IntOp $ScaleX $ScaleX / 331
    StrCpy $ScaleY $ScaleX

    StrCpy $0 ${CANVAS_EXPANDED}
    Call ApplyCanvasHeight
    StrCpy $0 331
    Call UX
    StrCpy $R6 $1
    StrCpy $0 ${CANVAS_EXPANDED}
    Call UY
    StrCpy $R7 $1
    System::Call 'user32::SetWindowPos(p $R0, p 0, i 0, i 0, i $R6, i $R7, i 0x0004)'

    InitPluginsDir
    !ifdef MUI_ICON
      File "/oname=$PLUGINSDIR\app.ico" "${MUI_ICON}"
    !endif

    ; MUI 自带的进度条、状态文字、日志和“显示详情”都不进入本页设计
    ShowWindow $mui.InstFilesPage.ProgressBar ${SW_HIDE}
    ShowWindow $mui.InstFilesPage.Text ${SW_HIDE}
    ShowWindow $mui.InstFilesPage.Log ${SW_HIDE}
    ShowWindow $mui.InstFilesPage.ShowLogButton ${SW_HIDE}

    Call CreateUiFonts

    ; 页面底色（压到最底层）
    !insertmacro PAGE_POS 0 0
    !insertmacro PAGE_SIZE 331 ${CANVAS_EXPANDED}
    !insertmacro PAGE_STATIC 0x50000000 ""
    StrCpy $PageBg $R1
    SetCtlColors $PageBg "${CLR_PAGE}" "${CLR_PAGE}"
    System::Call 'user32::SetWindowPos(p $PageBg, p 1, i 0, i 0, i 0, i 0, i 0x0013)'


    ; 左上角品牌角标：小图标 + 产品名
    !insertmacro PAGE_POS 18 12
    !insertmacro PAGE_SIZE 13 13
    Push $9
    Call LoadHeroIcon
    Pop $R2
    !insertmacro PAGE_STATIC 0x50000003 ""
    SendMessage $R1 0x0170 $R2 0
    StrCpy $PageBrandIcon $R1
    SetCtlColors $PageBrandIcon "${CLR_PAGE}" "${CLR_PAGE}"
    !insertmacro PAGE_POS 35 14
    !insertmacro PAGE_SIZE 150 13
    !insertmacro PAGE_STATIC 0x50000000 "${PRODUCT_NAME}"
    StrCpy $PageBrandName $R1
    SendMessage $PageBrandName ${WM_SETFONT} $BrandFont 0
    SetCtlColors $PageBrandName "${CLR_PAGETEXT}" "${CLR_PAGE}"

    ; 居中大图标
    !insertmacro PAGE_POS 141 30
    !insertmacro PAGE_SIZE 56 56
    Push $9
    Call LoadHeroIcon
    Pop $R2
    !insertmacro PAGE_STATIC 0x50000003 ""
    SendMessage $R1 0x0170 $R2 0
    SetCtlColors $R1 "${CLR_PAGE}" "${CLR_PAGE}"

    ; 主标语 / 副标语
    !insertmacro PAGE_POS 0 96
    !insertmacro PAGE_SIZE 331 28
    !insertmacro PAGE_STATIC 0x50000201 "正在安装宝螺"
    StrCpy $PageTitle $R1
    SendMessage $PageTitle ${WM_SETFONT} $TitleFont 0
    SetCtlColors $PageTitle "${CLR_PAGETEXT}" "${CLR_PAGE}"

    !insertmacro PAGE_POS 0 128
    !insertmacro PAGE_SIZE 331 14
    !insertmacro PAGE_STATIC 0x50000201 "素材捕手 · 语音合成 · 对话视频生成"
    StrCpy $PageSub $R1
    SendMessage $PageSub ${WM_SETFONT} $BodyFont 0
    SetCtlColors $PageSub "${CLR_PAGESUB}" "${CLR_PAGE}"

    ; 进度条：轨道 + 填充（填充后建，压住轨道）
    !insertmacro PAGE_POS 10 204
    !insertmacro PAGE_SIZE 311 3
    StrCpy $PageBarX $7
    StrCpy $PageBarY $8
    StrCpy $PageBarW $9
    StrCpy $PageBarH $2
    !insertmacro PAGE_STATIC 0x50000000 ""
    StrCpy $PageTrack $R1
    SetCtlColors $PageTrack "${CLR_TRACK}" "${CLR_TRACK}"
    !insertmacro PAGE_STATIC 0x50000000 ""
    StrCpy $PageFill $R1
    SetCtlColors $PageFill "${CLR_BLUE}" "${CLR_BLUE}"
    System::Call 'user32::SetWindowPos(p $PageFill, p0, i $PageBarX, i $PageBarY, i 0, i $PageBarH, i 0x0014)'

    ; 左下角状态文字（安装脚本用 ${PROGRESS_STEP} 更新）
    !insertmacro PAGE_POS 10 214
    !insertmacro PAGE_SIZE 268 13
    !insertmacro PAGE_STATIC 0x50000000 ""
    StrCpy $PageStatus $R1
    SendMessage $PageStatus ${WM_SETFONT} $BodyFont 0
    SetCtlColors $PageStatus "${CLR_PAGESTATUS}" "${CLR_PAGE}"

    ; 右下角百分比
    !insertmacro PAGE_POS 278 214
    !insertmacro PAGE_SIZE 43 13
    !insertmacro PAGE_STATIC 0x50000002 "0%"
    StrCpy $PagePercent $R1
    SendMessage $PagePercent ${WM_SETFONT} $BodyFont 0
    SetCtlColors $PagePercent "${CLR_PAGETEXT}" "${CLR_PAGE}"

    ; 右上角关闭按钮：安装过程中也允许取消，点击后走 NSIS 的取消流程，
    ; 由 .onUserAbort 做二次确认；确认取消后会清理本次已写入的内容。
    !insertmacro PAGE_POS 303 2
    !insertmacro PAGE_SIZE 26 16
    !insertmacro PAGE_BUTTON_TOP 2 "×"
    SendMessage $R1 ${WM_SETFONT} $CapFont 0
    SetCtlColors $R1 "${CLR_PAGETEXT}" "${CLR_PAGE}"

StrCpy $0 3
    StrCpy $1 "正在准备安装"
    Call ProgressApply
    ${NSD_CreateTimer} OnDragTimer 30

    ; 给外壳窗口挂一个属性标记：隐藏的兜底脚本据此确认“还停在进度页”。
    ; 用窗口属性而不是标题，既不会被 MUI 改标题覆盖，也不涉及中文编码。
    System::Call 'user32::SetProp(p $HWNDPARENT, t "BOLUO-INSTALLING", p 1)'

    ; MUI 默认在安装期间禁用“取消”；显式启用，保证 NSIS 能处理取消消息
    ; （这个原生按钮已由 CleanChrome 移出窗口，不会露出来）
    GetDlgItem $0 $HWNDPARENT 2
    EnableWindow $0 1

  FunctionEnd

  ; $0 = 0..100 进度；$1 = 左下角状态文字（空字符串表示保持不变）
  Function ProgressApply
    ${If} $0 > 100
      StrCpy $0 100
    ${EndIf}
    ${If} $0 < 0
      StrCpy $0 0
    ${EndIf}
    Push $2
    StrCpy $2 "$0%"
    SendMessage $PagePercent ${WM_SETTEXT} 0 "STR:$2"
    IntOp $2 $PageBarW * $0
    IntOp $2 $2 / 100
    System::Call 'user32::SetWindowPos(p $PageFill, p0, i $PageBarX, i $PageBarY, i $2, i $PageBarH, i 0x0014)'
    ${If} $1 != ""
      SendMessage $PageStatus ${WM_SETTEXT} 0 "STR:$1"
    ${EndIf}
    Pop $2
  FunctionEnd

  Function InstFilesLeave

    ${NSD_KillTimer} OnDragTimer
    ; 撤掉标记，确保兜底脚本不会在完成页上再点一次“下一步”
    System::Call 'user32::RemoveProp(p $HWNDPARENT, t "BOLUO-INSTALLING")'
  FunctionEnd

  ; ---------------- 3. 完成页 ----------------
  Function RunMainBinary
    ; $launchLink 通常是开始菜单的 .lnk，ExecShell 打开它要等 Shell 把应用拉起来
    ; （首次启动被杀软扫描时会卡 20-30s）。这里直接用 Exec 对 exe 做 CreateProcess，
    ; 异步启动、不等应用初始化，安装器可以立即退出。
    SetOutPath $INSTDIR
    Exec '"$INSTDIR\${APP_EXECUTABLE_FILENAME}"'
  FunctionEnd

  Function FinishPage
    ${If} ${Silent}
      Abort
    ${EndIf}
    nsDialogs::Create 1044
    Pop $FinishDialog
    nsDialogs::SetRTL $(^RTL)
    Call CleanChrome
    StrCpy $0 ${CANVAS_EXPANDED}
    Call ApplyCanvasHeight
    StrCpy $0 331
    Call UX
    StrCpy $R6 $1
    StrCpy $0 ${CANVAS_EXPANDED}
    Call UY
    StrCpy $R7 $1
    System::Call 'user32::SetWindowPos(p $FinishDialog, p0, i 0, i 0, i $R6, i $R7, i 0x0006)'

    InitPluginsDir
    !ifdef MUI_ICON
      File "/oname=$PLUGINSDIR\app.ico" "${MUI_ICON}"
    !endif

    Call CreateUiFonts

    ; 底色先建出来，等所有控件都建完再压到最底层
    ${NSD_CreateLabel} 0u 0u 331u ${CANVAS_EXPANDED}u ""
    Pop $PageBg
    SetCtlColors $PageBg "${CLR_PAGE}" "${CLR_PAGE}"


    ; 左上角品牌角标
    ${NSD_CreateIcon} 18u 12u 13u 13u ""
    Pop $PageBrandIcon
    StrCpy $0 13
    Call UX
    Push $1
    Call LoadHeroIcon
    Pop $R2
    SendMessage $PageBrandIcon 0x0170 $R2 0
    SetCtlColors $PageBrandIcon "${CLR_PAGE}" "${CLR_PAGE}"
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}" 0 35u 14u 150u 13u "${PRODUCT_NAME}"
    Pop $PageBrandName
    SendMessage $PageBrandName ${WM_SETFONT} $BrandFont 0
    SetCtlColors $PageBrandName "${CLR_PAGETEXT}" "${CLR_PAGE}"

    ; 居中大图标
    ${NSD_CreateIcon} 141u 30u 56u 56u ""
    Pop $FinishIcon
    StrCpy $0 56
    Call UX
    Push $1
    Call LoadHeroIcon
    Pop $R2
    SendMessage $FinishIcon 0x0170 $R2 0
    SetCtlColors $FinishIcon "${CLR_PAGE}" "${CLR_PAGE}"

    ; 标题与副标居中
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}" 0 0u 96u 331u 28u "安装完成"
    Pop $FinishTitle
    SendMessage $FinishTitle ${WM_SETFONT} $TitleFont 0
    SetCtlColors $FinishTitle "${CLR_PAGETEXT}" "${CLR_PAGE}"

    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}" 0 0u 128u 331u 14u "点击下方按钮完成并启动应用"
    Pop $PageSub
    SendMessage $PageSub ${WM_SETFONT} $BodyFont 0
    SetCtlColors $PageSub "${CLR_PAGESUB}" "${CLR_PAGE}"

    ; 进度条定格在 100%
    ${NSD_CreateLabel} 10u 204u 311u 3u ""
    Pop $PageTrack
    SetCtlColors $PageTrack "${CLR_TRACK}" "${CLR_TRACK}"
    ${NSD_CreateLabel} 10u 204u 311u 3u ""
    Pop $PageFill
    SetCtlColors $PageFill "${CLR_BLUE}" "${CLR_BLUE}"

    ${NSD_CreateLabel} 10u 214u 268u 13u "感谢使用 ${PRODUCT_NAME}"
    Pop $PageStatus
    SendMessage $PageStatus ${WM_SETFONT} $BodyFont 0
    SetCtlColors $PageStatus "${CLR_PAGESTATUS}" "${CLR_PAGE}"

    ; 主按钮「立即启动」：同欢迎页，用 STATIC 铺色 + 圆角裁剪
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 110u 156u 111u 24u "立即启动"
    Pop $FinishBtn
    SendMessage $FinishBtn ${WM_SETFONT} $MidFont 0
    SetCtlColors $FinishBtn "${CLR_WHITE}" "${CLR_DARK}"
    ${NSD_OnClick} $FinishBtn FinishBtnClick
    StrCpy $0 111
    Call UX
    StrCpy $R6 $1
    StrCpy $0 24
    Call UY
    StrCpy $R7 $1
    IntOp $R8 $R7 / 2
    System::Call 'gdi32::CreateRoundRectRgn(i 0, i 0, i $R6, i $R7, i $R8, i $R8) p .r8'
    System::Call 'user32::SetWindowRgn(p $FinishBtn, p $8, i 1)'

    ; 右上角窗口按钮：最小化 / 关闭
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 279u 2u 24u 16u "−"
    Pop $BtnMin
    SendMessage $BtnMin ${WM_SETFONT} $CapFont 0
    SetCtlColors $BtnMin "${CLR_DARK}" "${CLR_PAGE}"
    ${NSD_OnClick} $BtnMin BtnMinClick
    nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 303u 2u 26u 16u "×"
    Pop $BtnClose
    SendMessage $BtnClose ${WM_SETFONT} $CapFont 0
    SetCtlColors $BtnClose "${CLR_DARK}" "${CLR_PAGE}"
    ${NSD_OnClick} $BtnClose FinishCloseClick

    ; 所有控件都建完了，最后把底色压到最底层
    System::Call 'user32::SetWindowPos(p $PageBg, p 1, i 0, i 0, i 0, i 0, i 0x0013)'
    ${NSD_CreateTimer} OnDragTimer 30

    nsDialogs::Show
  FunctionEnd

  ; 完成页的自绘按钮不依赖 MUI 那个被移出窗口的“下一步”。
  ; 点“立即启动”时先给按钮反馈、异步拉起应用，再让安装器窗口淡出；
  ; 应用侧用启动闪屏 + 主窗口淡入接住，避免硬切。
  Function FinishCloseClick
    System::Call 'user32::AnimateWindow(p $HWNDPARENT, i 180, i 0x00090000)'
    RMDir /r "$PLUGINSDIR"
    System::Call 'kernel32::ExitProcess(i 0)'
  FunctionEnd

  Function FinishBtnClick
    SendMessage $FinishBtn ${WM_SETTEXT} 0 "STR:正在启动…"
    System::Call 'user32::InvalidateRect(p $FinishBtn, p 0, i 1)'
    System::Call 'user32::UpdateWindow(p $FinishBtn)'
    Call RunMainBinary
    System::Call 'user32::AnimateWindow(p $HWNDPARENT, i 220, i 0x00090000)'
    RMDir /r "$PLUGINSDIR"
    System::Call 'kernel32::ExitProcess(i 0)'
  FunctionEnd

  ; ---------------- 4. 取消与善后 ----------------
  ; 安装中点击取消（右上角 × / Esc / 关窗）：先二次确认；
  ; 选“否”时在 .onUserAbort 里调用 Abort，撤销这次中止、继续安装。
  Function .onUserAbort
    ${IfNot} ${Silent}
      MessageBox MB_YESNO|MB_ICONQUESTION|MB_DEFBUTTON2 "安装尚未完成，确定要取消吗？" IDYES boloCancelOk
      Abort
      boloCancelOk:
    ${EndIf}
  FunctionEnd

  ; 取消或失败后的善后：清掉本次安装已经写进去的内容，避免留下半装状态。
  Function .onInstFailed
    ; 取消后别再让兜底脚本点“下一步”跳到完成页
    System::Call 'user32::RemoveProp(p $HWNDPARENT, t "BOLUO-INSTALLING")'
    ${If} $newDesktopLink != ""
      Delete "$newDesktopLink"
    ${EndIf}
    Delete "$newStartMenuLink"
    ${If} $BootState == "1"
      Delete "$SMSTARTUP\${PRODUCT_NAME}.lnk"
    ${EndIf}
    ${If} $installMode == "all"
      DeleteRegKey HKLM "${UNINSTALL_REGISTRY_KEY}"
    ${Else}
      DeleteRegKey HKCU "${UNINSTALL_REGISTRY_KEY}"
    ${EndIf}
    !ifdef UNINSTALL_REGISTRY_KEY_2
      ${If} $installMode == "all"
        DeleteRegKey HKLM "${UNINSTALL_REGISTRY_KEY_2}"
      ${Else}
        DeleteRegKey HKCU "${UNINSTALL_REGISTRY_KEY_2}"
      ${EndIf}
    !endif
    ; 只有目录里确实有本次装进去的可执行文件时才整体删除，避免误删用户自选目录里的其他文件
    ${If} ${FileExists} "$INSTDIR\${APP_EXECUTABLE_FILENAME}"
      ; 先把工作目录挪出去，否则当前目录删不干净
      SetOutPath "$TEMP"
      RMDir /r "$INSTDIR"
    ${EndIf}
    System::Call 'shell32::SHChangeNotify(i 0x8000000, i 0, i 0, i 0)'
  FunctionEnd


!endif

