; Compiled from a verified portable package by tools/package_windows_release.py.
Unicode true
Name "Vox ${APPVERSION}"
OutFile "Vox-${APPVERSION}-setup.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\Vox"
!include "MUI2.nsh"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Section "Vox"
  SetOutPath "$INSTDIR"
  ClearErrors
  !include "install.nsh"
  IfErrors failed
  IfFileExists "$INSTDIR\Vox.exe" +2
  Goto failed
  WriteUninstaller "$INSTDIR\uninstall.exe"
  IfErrors failed
  CreateShortcut "$SMPROGRAMS\Vox.lnk" "$INSTDIR\Vox.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Vox" "DisplayName" "Vox"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Vox" "DisplayVersion" "${APPVERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Vox" "UninstallString" '"$INSTDIR\uninstall.exe"'
  Goto done
  failed:
    SetErrorLevel 1
    Abort "Unable to install Vox."
  done:
SectionEnd

Section "Uninstall"
  !include "uninstall.nsh"
  Delete "$SMPROGRAMS\Vox.lnk"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Vox"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
