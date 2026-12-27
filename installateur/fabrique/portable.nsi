; Lanceur du .exe Windows, à la place de celui d'electron-builder : pas de fenêtre grise, une image d'attente
; jusqu'à l'ouverture de la nôtre, et une seule écriture des fichiers (l'original les déplie puis les recopie).
!include "common.nsh"

CRCCheck off
RequestExecutionLevel user
Var attente
Var programme

Function .onInit
  SetSilent silent
  !insertmacro check64BitAndSetRegView
FunctionEnd

Section
  InitPluginsDir
  File /oname=$PLUGINSDIR\attente.bmp "${SPLASH_IMAGE}"
  System::Call 'user32::DisableProcessWindowsGhosting()'
  System::Call 'user32::GetSystemMetrics(i 0) i .r0'
  System::Call 'user32::GetSystemMetrics(i 1) i .r1'
  IntOp $0 $0 - 440
  IntOp $0 $0 / 2
  IntOp $1 $1 - 180
  IntOp $1 $1 / 2
  System::Call 'user32::LoadImage(p 0, t "$PLUGINSDIR\attente.bmp", i 0, i 0, i 0, i 0x10) p .r2'
  ; WS_EX_TOPMOST|WS_EX_TOOLWINDOW, WS_POPUP|WS_VISIBLE|SS_BITMAP
  System::Call 'user32::CreateWindowEx(i 0x88, t "STATIC", t "PGM", i 0x9000000E, i r0, i r1, i 440, i 180, p 0, p 0, p 0, p 0) p .s'
  Pop $attente
  System::Call 'user32::SendMessage(p $attente, i 0x172, p 0, p r2)'
  System::Call 'user32::UpdateWindow(p $attente)'

  StrCpy $INSTDIR "$PLUGINSDIR\app"
  SetOutPath $INSTDIR
  SetCompress off
  File /oname=$PLUGINSDIR\app.7z "${APP_64}"
  Nsis7z::Extract "$PLUGINSDIR\app.7z"
  Delete "$PLUGINSDIR\app.7z"

  System::Call 'Kernel32::SetEnvironmentVariable(t, t)i ("PORTABLE_EXECUTABLE_DIR", "$EXEDIR").r0'
  ${StdUtils.GetAllParameters} $R0 0
  ${StdUtils.ExecShellWaitEx} $0 $programme "$INSTDIR\${APP_EXECUTABLE_FILENAME}" "open" "$R0"
  ${if} $0 == "ok"
    StrCpy $1 0
    ${do} ; l'image reste jusqu'à ce que notre fenêtre soit visible, 20 s au plus
      FindWindow $2 "Chrome_WidgetWin_1" "PGM - Dwarf Fortress"
      ${if} $2 <> 0
        System::Call 'user32::IsWindowVisible(p r2) i .r3'
        ${if} $3 <> 0
          ${break}
        ${endif}
      ${endif}
      System::Call 'kernel32::WaitForSingleObject(p $programme, i 100) i .r3'
      IntOp $1 $1 + 1
      ${if} $1 > 200
        ${break}
      ${endif}
    ${loopUntil} $3 == 0
    System::Call 'user32::DestroyWindow(p $attente)'
    ${StdUtils.WaitForProcEx} $0 $programme
  ${endif}
  SetOutPath $EXEDIR
  RMDir /r $INSTDIR
SectionEnd
