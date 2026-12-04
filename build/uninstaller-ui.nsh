; 宝螺 · 卸载器自绘界面（与安装器同一套视觉）
; 只在 BUILD_UNINSTALLER 这一遍通过 customHeader 引入。

!define UN_CANVAS_H 198

!define UN_CLR_WHITE        0xFFFFFF
!define UN_CLR_DARK         0x1D1D1F
!define UN_CLR_GRAY         0x6B6B6B
!define UN_CLR_CAPTION      0x00FF7A00
!define UN_CLR_PAGE         0xF7F8FA
!define UN_CLR_BLUE         0x007AFF
!define UN_CLR_TRACK        0xE7EAF0
; SetCtlColors 用 0xRRGGBB（与卸载器其余颜色一致）
!define UN_CLR_DANGER       0xC8352B  ; 卸载按钮红底
!define UN_CLR_BTN_BORDER   0xDCDFE3  ; 取消按钮描边灰

Var boloDeleteAppData
Var boloAppDataCheckbox
Var UnMainDialog
Var UnMainBg
Var UnHeroIcon
Var UnHeroIconH
Var UnHeroWord
Var UnUninstallBtn
Var UnCancelLink
Var UnCancelFrame
Var UnPageDialog
Var UnBtnMin
Var UnBtnClose
Var UnBodyFont
Var UnMidFont
Var UnBigFont
Var UnBrandFont
Var UnCapFont
Var UnScaleX
Var UnScaleY
Var UnDragging
Var UnDragLastX
Var UnDragLastY
Var UnDragWinX
Var UnDragWinY

Function un.UnFixWindowStyle
  System::Call 'user32::GetWindowLong(p $HWNDPARENT, i -16) i .r0'
  IntOp $0 $0 & 0xFF3BFFFF
  System::Call 'user32::SetWindowLong(p $HWNDPARENT, i -16, i r0)'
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

Function un.UnTintCaption
  System::Call '*(&i4 ${UN_CLR_CAPTION}) p .r4'
  System::Call 'dwmapi::DwmSetWindowAttribute(p $HWNDPARENT, i 35, p r4, i 4)'
  System::Free $r4
  System::Call 'user32::SetWindowPos(p $HWNDPARENT, p0, i0, i0, i0, i0, i 0x0027)'
FunctionEnd

Function un.UnOnGuiInitCustom
  Call un.UnFixWindowStyle
  SendMessage $HWNDPARENT ${WM_SETTEXT} 0 "STR:"
  Call un.UnTintCaption
FunctionEnd

Function un.UnCreateUiFonts
  CreateFont $UnBodyFont "Microsoft YaHei UI" "-11" "400"
  CreateFont $UnBrandFont "Microsoft YaHei UI" "-12" "700"
  CreateFont $UnMidFont "Microsoft YaHei UI" "-13" "700"
  CreateFont $UnBigFont "Microsoft YaHei UI" "-20" "700"
  CreateFont $UnCapFont "Microsoft YaHei UI" "-13" "400"
FunctionEnd

Function un.UnUX
  IntOp $1 $0 * $UnScaleX
  IntOp $1 $1 / 1000
FunctionEnd

Function un.UnUY
  IntOp $1 $0 * $UnScaleY
  IntOp $1 $1 / 1000
FunctionEnd

Function un.UnApplyConfirmCanvas
  System::Alloc 16
  Pop $0
  System::Call 'user32::GetWindowRect(p $UnMainDialog, p $0)'
  System::Call '*$0(i .r1, i .r2, i .r3, i .r4)'
  System::Free $0
  IntOp $1 $3 - $1
  IntOp $2 $4 - $2
  IntOp $UnScaleX $1 * 1000
  IntOp $UnScaleX $UnScaleX / 331
  IntOp $UnScaleY $2 * 1000
  IntOp $UnScaleY $UnScaleY / 193
  IntOp $2 $UnScaleY * ${UN_CANVAS_H}
  IntOp $2 $2 / 1000
  IntOp $1 $UnScaleX * 331
  IntOp $1 $1 / 1000
  System::Call 'user32::SetWindowPos(p $HWNDPARENT, p0, i0, i0, i $1, i $2, i 0x0006)'
  System::Call 'user32::SetWindowPos(p $UnMainDialog, p0, i0, i0, i $1, i $2, i 0x0006)'
FunctionEnd

Function un.UnApplyMuiCanvas
  System::Alloc 16
  Pop $0
  System::Call 'user32::GetClientRect(p $HWNDPARENT, p $0)'
  System::Call '*$0(i .r1, i .r2, i .r3, i .r4)'
  System::Free $0
  IntOp $UnScaleX $3 - $1
  IntOp $UnScaleX $UnScaleX * 1000
  IntOp $UnScaleX $UnScaleX / 331
  StrCpy $UnScaleY $UnScaleX
  IntOp $1 $UnScaleX * 331
  IntOp $1 $1 / 1000
  IntOp $2 $UnScaleY * ${UN_CANVAS_H}
  IntOp $2 $2 / 1000
  System::Call 'user32::SetWindowPos(p $HWNDPARENT, p0, i0, i0, i $1, i $2, i 0x0006)'
  System::Call 'user32::SetWindowPos(p $UnPageDialog, p0, i0, i0, i $1, i $2, i 0x0006)'
FunctionEnd

Function un.UnCleanChrome
  ShowWindow $mui.Button.Next ${SW_HIDE}
  ShowWindow $mui.Button.Back ${SW_HIDE}
  ShowWindow $mui.Button.Cancel ${SW_HIDE}
  ShowWindow $mui.Branding.Background ${SW_HIDE}
  ShowWindow $mui.Branding.Text ${SW_HIDE}
  ShowWindow $mui.Line.Standard ${SW_HIDE}
  System::Call 'user32::SetWindowPos(p $mui.Branding.Text, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.Branding.Background, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.Line.Standard, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.Button.Next, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.Button.Back, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.Button.Cancel, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  SendMessage $HWNDPARENT ${WM_SETTEXT} 0 "STR:"
  Call un.UnTintCaption
  Call un.UnFixWindowStyle
  Call un.UnHideHeaderStrip
FunctionEnd

Function un.UnHideHeaderStrip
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
  un_header_loop:
    IntCmp $0 0 un_header_done
    System::Call 'user32::GetClassName(p r0, t .r1, i 32)'
    StrCmp $1 "#32770" un_header_next 0
    System::Call 'user32::GetWindowRect(p r0, p r3)'
    System::Call '*$3(i .r1, i .r1)'
    IntOp $1 $1 - $5
    IntCmp $1 120 un_header_hide un_header_hide un_header_next
  un_header_hide:
    System::Call 'user32::SetWindowPos(p r0, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  un_header_next:
    System::Call 'user32::GetWindow(p r0, i 2) p .r0'
    Goto un_header_loop
  un_header_done:
    System::Free $2
    System::Free $3
    Pop $5
    Pop $4
    Pop $3
    Pop $2
    Pop $1
    Pop $0
FunctionEnd

Function un.UnLoadIcon
  Exch $0
  Push $1
  Push $2
  StrCpy $2 $0
  System::Call 'user32::LoadImage(p 0, t "$PLUGINSDIR\app.ico", i 1, i r2, i r2, i 0x10) p .r0'
  Pop $2
  Pop $1
  Exch $0
FunctionEnd

Function un.UnBtnMinClick
  System::Call 'user32::ShowWindow(p $HWNDPARENT, i 6)'
FunctionEnd

Function un.UnBtnCloseClick
  SendMessage $HWNDPARENT 0x0010 0 0
FunctionEnd

Function un.UnOnDragTimer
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
    StrCpy $UnDragging 0
    Goto un_drag_done
  ${EndIf}
  System::Alloc 16
  Pop $0
  System::Call 'user32::GetWindowRect(p $HWNDPARENT, p r0)'
  System::Call '*$0(i .r4, i .r5, i .r6, i .r7)'
  System::Free $0
  IntOp $8 $1 - $4
  IntOp $9 $2 - $5
  ${If} $UnDragging = 1
    IntOp $0 $1 - $UnDragLastX
    IntOp $6 $2 - $UnDragLastY
    ${If} $0 != 0
    ${OrIf} $6 != 0
      IntOp $4 $UnDragWinX + $0
      IntOp $5 $UnDragWinY + $6
      System::Call 'user32::SetWindowPos(p $HWNDPARENT, p 0, i $4, i $5, i 0, i 0, i 0x0015)'
      StrCpy $UnDragWinX $4
      StrCpy $UnDragWinY $5
      StrCpy $UnDragLastX $1
      StrCpy $UnDragLastY $2
    ${EndIf}
    Goto un_drag_done
  ${EndIf}
  ; 热区只覆盖图标+标题+说明区（<86u），避免点到勾选框时误拖窗口
  IntOp $0 $UnScaleY * 86
  IntOp $0 $0 / 1000
  ${If} $9 < 0
  ${OrIf} $9 > $0
    Goto un_drag_done
  ${EndIf}
  IntOp $0 $UnScaleX * 270
  IntOp $0 $0 / 1000
  IntOp $6 $UnScaleY * 20
  IntOp $6 $6 / 1000
  ${If} $8 > $0
  ${AndIf} $9 < $6
    Goto un_drag_done
  ${EndIf}
  StrCpy $UnDragging 1
  StrCpy $UnDragWinX $4
  StrCpy $UnDragWinY $5
  StrCpy $UnDragLastX $1
  StrCpy $UnDragLastY $2
  un_drag_done:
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

; ---------------- 卸载确认页 ----------------
Function un.UnConfirmPage
  ${If} ${Silent}
    Abort
  ${EndIf}
  nsDialogs::Create 1044
  Pop $UnMainDialog
  ${If} $UnMainDialog == error
    Abort
  ${EndIf}
  nsDialogs::SetRTL $(^RTL)
  Call un.UnCleanChrome
  Call un.UnApplyConfirmCanvas
  InitPluginsDir
  !ifdef MUI_ICON
    File "/oname=$PLUGINSDIR\app.ico" "${MUI_ICON}"
  !endif
  Call un.UnCreateUiFonts

  ${NSD_CreateLabel} 0u 0u 331u ${UN_CANVAS_H}u ""
  Pop $UnMainBg
  SetCtlColors $UnMainBg "${UN_CLR_WHITE}" "${UN_CLR_WHITE}"

  ; 图标：左侧，与文字块横排（产品图标 app.ico，来自 MUI_ICON = build/icon.ico）
  ${NSD_CreateIcon} 28u 34u 48u 48u ""
  Pop $UnHeroIcon
  StrCpy $0 48
  Call un.UnUX
  Push $1
  Call un.UnLoadIcon
  Pop $UnHeroIconH
  SendMessage $UnHeroIcon 0x0170 $UnHeroIconH 0
  SetCtlColors $UnHeroIcon "" "${UN_CLR_WHITE}"

  ; 标题：图标右侧，默认 STATIC 即左对齐
  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTERIMAGE}" 0 88u 36u 210u 26u "卸载宝螺"
  Pop $UnHeroWord
  SendMessage $UnHeroWord ${WM_SETFONT} $UnBigFont 0
  SetCtlColors $UnHeroWord "${UN_CLR_DARK}" "${UN_CLR_WHITE}"

  ; 说明：左对齐，默认保留数据；是否清除由下面勾选框决定
  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTERIMAGE}" 0 88u 68u 230u 16u "应用数据将保留，可随时重新安装。"
  Pop $0
  SendMessage $0 ${WM_SETFONT} $UnBodyFont 0
  SetCtlColors $0 "${UN_CLR_GRAY}" "${UN_CLR_WHITE}"

  ; 勾选框：默认不勾，与“数据将保留”一致
  ${NSD_CreateCheckbox} 88u 88u 160u 16u "清除应用数据"
  Pop $boloAppDataCheckbox
  SendMessage $boloAppDataCheckbox ${WM_SETFONT} $UnBodyFont 0
  SetCtlColors $boloAppDataCheckbox "${UN_CLR_DARK}" "${UN_CLR_WHITE}"

  ; 取消按钮（左）：外圈描边 + 内层白底，与卸载按钮等大
  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}" 0 115u 150u 88u 30u ""
  Pop $UnCancelFrame
  SetCtlColors $UnCancelFrame "${UN_CLR_BTN_BORDER}" "${UN_CLR_BTN_BORDER}"
  StrCpy $0 88
  Call un.UnUX
  StrCpy $R6 $1
  StrCpy $0 30
  Call un.UnUY
  StrCpy $R7 $1
  IntOp $R8 $R7 / 5
  System::Call 'gdi32::CreateRoundRectRgn(i 0, i 0, i $R6, i $R7, i $R8, i $R8) p .r8'
  System::Call 'user32::SetWindowRgn(p $UnCancelFrame, p $8, i 1)'

  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 116u 151u 86u 28u "取消"
  Pop $UnCancelLink
  SendMessage $UnCancelLink ${WM_SETFONT} $UnMidFont 0
  SetCtlColors $UnCancelLink "${UN_CLR_GRAY}" "${UN_CLR_WHITE}"
  ${NSD_OnClick} $UnCancelLink un.UnCancelClick
  StrCpy $0 86
  Call un.UnUX
  StrCpy $R6 $1
  StrCpy $0 28
  Call un.UnUY
  StrCpy $R7 $1
  IntOp $R8 $R7 / 5
  System::Call 'gdi32::CreateRoundRectRgn(i 0, i 0, i $R6, i $R7, i $R8, i $R8) p .r8'
  System::Call 'user32::SetWindowRgn(p $UnCancelLink, p $8, i 1)'

  ; 卸载按钮（右）：红底白字，与取消按钮等大
  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 215u 150u 88u 30u "卸载"
  Pop $UnUninstallBtn
  SendMessage $UnUninstallBtn ${WM_SETFONT} $UnMidFont 0
  SetCtlColors $UnUninstallBtn "${UN_CLR_WHITE}" "${UN_CLR_DANGER}"
  ${NSD_OnClick} $UnUninstallBtn un.UnConfirmBtnClick
  StrCpy $0 88
  Call un.UnUX
  StrCpy $R6 $1
  StrCpy $0 30
  Call un.UnUY
  StrCpy $R7 $1
  IntOp $R8 $R7 / 5
  System::Call 'gdi32::CreateRoundRectRgn(i 0, i 0, i $R6, i $R7, i $R8, i $R8) p .r8'
  System::Call 'user32::SetWindowRgn(p $UnUninstallBtn, p $8, i 1)'

  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 279u 2u 24u 16u "−"
  Pop $UnBtnMin
  SendMessage $UnBtnMin ${WM_SETFONT} $UnCapFont 0
  SetCtlColors $UnBtnMin "${UN_CLR_DARK}" "${UN_CLR_WHITE}"
  ${NSD_OnClick} $UnBtnMin un.UnBtnMinClick
  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 303u 2u 26u 16u "×"
  Pop $UnBtnClose
  SendMessage $UnBtnClose ${WM_SETFONT} $UnCapFont 0
  SetCtlColors $UnBtnClose "${UN_CLR_DARK}" "${UN_CLR_WHITE}"
  ${NSD_OnClick} $UnBtnClose un.UnBtnCloseClick

  System::Call 'user32::SetWindowPos(p $UnMainBg, p 1, i 0, i 0, i 0, i 0, i 0x0013)'
  ${NSD_CreateTimer} un.UnOnDragTimer 30
  nsDialogs::Show
  System::Call 'user32::DestroyIcon(p rUnHeroIconH)'
FunctionEnd

Function un.UnConfirmLeave
  ${NSD_KillTimer} un.UnOnDragTimer
  SendMessage $boloAppDataCheckbox ${BM_GETCHECK} 0 0 $boloDeleteAppData
FunctionEnd

Function un.UnConfirmBtnClick
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${BM_CLICK} 0 0
FunctionEnd

Function un.UnCancelClick
  SendMessage $HWNDPARENT 0x0010 0 0
FunctionEnd
; ---------------- 卸载进度/完成页的公共绘制 ----------------
!macro UN_PAGE_STATIC STYLE TEXT
  System::Call 'user32::CreateWindowEx(i 0, t "Static", t "${TEXT}", i ${STYLE}, i 0, i 0, i 0, i 0, p $UnPageDialog, p 0, p 0, p 0) p .R1'
!macroend

!macro UN_PLACE HDL X Y W H
  StrCpy $3 ${X}
  IntOp $3 $3 * $UnScaleX
  IntOp $3 $3 / 1000
  StrCpy $4 ${Y}
  IntOp $4 $4 * $UnScaleY
  IntOp $4 $4 / 1000
  StrCpy $6 ${W}
  IntOp $6 $6 * $UnScaleX
  IntOp $6 $6 / 1000
  StrCpy $7 ${H}
  IntOp $7 $7 * $UnScaleY
  IntOp $7 $7 / 1000
  System::Call 'user32::SetWindowPos(p ${HDL}, p0, i $3, i $4, i $6, i $7, i 0x0014)'
!macroend

Function un.UnInstFilesShow
  Call un.UnCleanChrome
  StrCpy $UnPageDialog $mui.InstFilesPage
  ${If} $UnPageDialog == ""
    FindWindow $UnPageDialog "#32770" "" $HWNDPARENT
  ${EndIf}
  System::Call 'user32::SetWindowPos(p $mui.InstFilesPage.ProgressBar, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.InstFilesPage.Text, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.InstFilesPage.Log, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.InstFilesPage.ShowLogButton, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  Call un.UnApplyMuiCanvas
  Call un.UnCreateUiFonts

  !insertmacro UN_PAGE_STATIC 0x50000000 ""
  StrCpy $UnMainBg $R1
  SetCtlColors $UnMainBg "${UN_CLR_PAGE}" "${UN_CLR_PAGE}"
  !insertmacro UN_PLACE $UnMainBg 0 0 331 ${UN_CANVAS_H}
  System::Call 'user32::SetWindowPos(p $UnMainBg, p 1, i 0, i 0, i 0, i 0, i 0x0013)'

  !insertmacro UN_PAGE_STATIC 0x50000000 "宝螺"
  !insertmacro UN_PLACE $R1 35 12 120 14
  SendMessage $R1 ${WM_SETFONT} $UnBrandFont 0
  SetCtlColors $R1 "${UN_CLR_DARK}" "${UN_CLR_PAGE}"

  StrCpy $0 56
  Call un.UnUX
  Push $1
  Call un.UnLoadIcon
  Pop $R2
  !insertmacro UN_PAGE_STATIC 0x50000003 ""
  SendMessage $R1 0x0170 $R2 0
  !insertmacro UN_PLACE $R1 141 26 56 56
  SetCtlColors $R1 "${UN_CLR_PAGE}" "${UN_CLR_PAGE}"

  !insertmacro UN_PAGE_STATIC 0x50000201 "正在卸载宝螺"
  !insertmacro UN_PLACE $R1 0 92 331 30
  SendMessage $R1 ${WM_SETFONT} $UnBigFont 0
  SetCtlColors $R1 "${UN_CLR_DARK}" "${UN_CLR_PAGE}"

  !insertmacro UN_PAGE_STATIC 0x50000201 "正在删除程序文件，请稍候"
  !insertmacro UN_PLACE $R1 0 126 331 16
  SendMessage $R1 ${WM_SETFONT} $UnBodyFont 0
  SetCtlColors $R1 "${UN_CLR_GRAY}" "${UN_CLR_PAGE}"

  !insertmacro UN_PAGE_STATIC 0x50000000 ""
  !insertmacro UN_PLACE $R1 10 160 311 3
  SetCtlColors $R1 "${UN_CLR_TRACK}" "${UN_CLR_TRACK}"
  StrCpy $R4 $R1
  !insertmacro UN_PAGE_STATIC 0x50000000 ""
  !insertmacro UN_PLACE $R1 10 160 311 3
  SetCtlColors $R1 "${UN_CLR_BLUE}" "${UN_CLR_BLUE}"

  !insertmacro UN_PAGE_STATIC 0x50000000 "正在卸载，请稍候…"
  !insertmacro UN_PLACE $R1 10 170 311 16
  SendMessage $R1 ${WM_SETFONT} $UnBodyFont 0
  SetCtlColors $R1 "${UN_CLR_GRAY}" "${UN_CLR_PAGE}"
FunctionEnd

Function un.UnInstFilesLeave
FunctionEnd

; 完成页的关闭按钮回调：模拟点击外层真正的“关闭”按钮（ID 1 = IDOK）结束卸载器
Function un.UnFinishCloseClick
  GetDlgItem $0 $HWNDPARENT 1
  SendMessage $0 ${BM_CLICK} 0 0
FunctionEnd

Function un.UnFinishShow
  Call un.UnCleanChrome
  StrCpy $UnPageDialog $mui.FinishPage
  ${If} $UnPageDialog == ""
    FindWindow $UnPageDialog "#32770" "" $HWNDPARENT
  ${EndIf}
  System::Call 'user32::SetWindowPos(p $mui.FinishPage.Image, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.FinishPage.Title, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  System::Call 'user32::SetWindowPos(p $mui.FinishPage.Text, p0, i -3000, i -3000, i0, i0, i 0x0005)'
  Call un.UnApplyMuiCanvas
  Call un.UnCreateUiFonts

  !insertmacro UN_PAGE_STATIC 0x50000000 ""
  StrCpy $UnMainBg $R1
  SetCtlColors $UnMainBg "${UN_CLR_PAGE}" "${UN_CLR_PAGE}"
  !insertmacro UN_PLACE $UnMainBg 0 0 331 ${UN_CANVAS_H}
  System::Call 'user32::SetWindowPos(p $UnMainBg, p 1, i 0, i 0, i 0, i 0, i 0x0013)'

  !insertmacro UN_PAGE_STATIC 0x50000000 "宝螺"
  !insertmacro UN_PLACE $R1 35 12 120 14
  SendMessage $R1 ${WM_SETFONT} $UnBrandFont 0
  SetCtlColors $R1 "${UN_CLR_DARK}" "${UN_CLR_PAGE}"

  StrCpy $0 56
  Call un.UnUX
  Push $1
  Call un.UnLoadIcon
  Pop $R2
  !insertmacro UN_PAGE_STATIC 0x50000003 ""
  SendMessage $R1 0x0170 $R2 0
  !insertmacro UN_PLACE $R1 141 26 56 56
  SetCtlColors $R1 "${UN_CLR_PAGE}" "${UN_CLR_PAGE}"

  !insertmacro UN_PAGE_STATIC 0x50000201 "卸载完成"
  !insertmacro UN_PLACE $R1 0 92 331 30
  SendMessage $R1 ${WM_SETFONT} $UnBigFont 0
  SetCtlColors $R1 "${UN_CLR_DARK}" "${UN_CLR_PAGE}"

  !insertmacro UN_PAGE_STATIC 0x50000201 "宝螺已从本机移除"
  !insertmacro UN_PLACE $R1 0 126 331 16
  SendMessage $R1 ${WM_SETFONT} $UnBodyFont 0
  SetCtlColors $R1 "${UN_CLR_GRAY}" "${UN_CLR_PAGE}"

  ; 关闭按钮：必须用 nsDialogs::CreateControl 创建。原生 CreateWindowEx 建的控件
  ; 没有 NSCONTROL 属性，nsDialogs 的 DialogProc 会直接丢弃它的 STN_CLICKED，
  ; 也不会把 WM_COMMAND 转发给外层窗口，所以之前“ID 1 = IDOK”的写法点了没反应。
  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 0 0 0 0 "关闭"
  Pop $R1
  SendMessage $R1 ${WM_SETFONT} $UnMidFont 0
  SetCtlColors $R1 "${UN_CLR_WHITE}" "${UN_CLR_DARK}"
  ${NSD_OnClick} $R1 un.UnFinishCloseClick
  !insertmacro UN_PLACE $R1 110 154 111 24
  StrCpy $R6 $R1
  StrCpy $0 111
  Call un.UnUX
  StrCpy $R7 $1
  StrCpy $0 24
  Call un.UnUY
  StrCpy $R8 $1
  IntOp $R9 $R8 / 2
  System::Call 'gdi32::CreateRoundRectRgn(i 0, i 0, i $R7, i $R8, i $R9, i $R9) p .r6'
  System::Call 'user32::SetWindowRgn(p $R6, p $6, i 1)'

  ; 右上角关闭：同样必须由 nsDialogs 创建才能收到点击回调
  nsDialogs::CreateControl STATIC "${WS_CHILD}|${WS_VISIBLE}|${SS_CENTER}|${SS_CENTERIMAGE}|${SS_NOTIFY}" 0 0 0 0 0 "×"
  Pop $R1
  SendMessage $R1 ${WM_SETFONT} $UnCapFont 0
  SetCtlColors $R1 "${UN_CLR_DARK}" "${UN_CLR_PAGE}"
  ${NSD_OnClick} $R1 un.UnFinishCloseClick
  !insertmacro UN_PLACE $R1 303 2 26 16
FunctionEnd
