; Inno Setup script for the Windows-host mulle-clang payload.
;
; Compile with package-windows-installer, which passes AppVersion, StageDir and
; OutputDir; directly that is
;
;   ISCC.exe mulle-clang-windows-x64.iss /DAppVersion=23.1.7.1 ^
;            /DStageDir=Z:\...\windows-stage /DOutputDir=Z:\...\dist
;
; StageDir defaults to windows-stage next to this file, the payload that
; build-windows-host.sh produces.
;
; Inno follows the x86_64-w64-mingw32 symlinks in the payload, so the sysroot
; ships too: 12,588 files, 1.5 GB installed. Two payload facts are load-bearing
; here: lld reads its flavor from argv[0], so the MSVC name is a second [Files]
; entry rather than a second 70 MB file in the setup, and the bin directory has
; to be on PATH for the tools, not the DLLs (Windows finds those beside the
; executable).

#ifndef AppVersion
  #define AppVersion "23.1.7.1"
#endif
#ifndef StageDir
  #define StageDir SourcePath + "\windows-stage"
#endif
#ifndef OutputDir
  #define OutputDir SourcePath + "\dist"
#endif

[Setup]
AppId={{3E7A1C2B-9D4F-4B1E-8C57-6A2E5D9B4F31}
AppName=mulle-clang
AppVersion={#AppVersion}
AppVerName=mulle-clang {#AppVersion}
AppPublisher=mulle-objc
AppPublisherURL=https://mulle-objc.github.io/
AppSupportURL=https://mulle-objc.github.io/
DefaultDirName={autopf}\mulle-objc\mulle-clang-project\{#AppVersion}
DefaultGroupName=mulle-clang
DisableProgramGroupPage=yes
ArchitecturesInstallIn64BitMode=x64compatible
ArchitecturesAllowed=x64compatible
; ChangesEnvironment=yes plus the [Registry] PATH entry is what makes a new
; shell see {app}\bin without a reboot.
ChangesEnvironment=yes
OutputDir={#OutputDir}
OutputBaseFilename=mulle-clang-{#AppVersion}-windows-x64
Compression=lzma2/fast
SolidCompression=yes
UninstallDisplayIcon={app}\bin\mulle-clang.exe
WizardStyle=modern
PrivilegesRequired=admin

[Files]
; The whole installed prefix: bin, lib\clang, include, lib\cmake.
Source: "{#StageDir}\*"; DestDir: "{app}"; \
  Flags: ignoreversion recursesubdirs createallsubdirs
; lld picks its flavor from argv[0], so the MSVC name is a second entry
; point into the same binary. Build that name here instead of carrying a
; second 70 MB copy in the payload.
Source: "{#StageDir}\bin\ld.lld.exe"; DestDir: "{app}\bin"; \
  DestName: "lld-link.exe"; Flags: ignoreversion

[Registry]
; Lets the built-in "LLVM (clang-cl)" toolset find its compiler through
; $(LLVMInstallDir) without any MSBuild properties.
Root: HKLM; Subkey: "SOFTWARE\LLVM\LLVM"; ValueType: string; \
  ValueName: ""; ValueData: "{app}\"; \
  Flags: uninsdeletevalue uninsdeletekeyifempty
; PATH is append-only and idempotent: NeedsAddPath blocks duplicates on
; reinstall, {olddata} keeps the existing value.
Root: HKLM; \
  Subkey: "SYSTEM\CurrentControlSet\Control\Session Manager\Environment"; \
  ValueType: expandsz; ValueName: "Path"; ValueData: "{olddata};{app}\bin"; \
  Check: NeedsAddPath('{app}\bin')

[Code]
{ Inno removes registry entries it created, but PATH is a value it modified,
  so the segment has to be taken out by hand. uninsdeletevalue would wipe the
  whole PATH and is therefore not an option. }
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Path, Entry: string;
begin
  if CurUninstallStep <> usPostUninstall then
    exit;
  Entry := ExpandConstant('{app}\bin');
  if not RegQueryStringValue(HKEY_LOCAL_MACHINE,
      'SYSTEM\CurrentControlSet\Control\Session Manager\Environment',
      'Path', Path) then
    exit;
  Path := ';' + Path + ';';
  StringChangeEx(Path, ';' + Entry + ';', ';', True);
  Path := Copy(Path, 2, Length(Path) - 2);
  RegWriteExpandStringValue(HKEY_LOCAL_MACHINE,
    'SYSTEM\CurrentControlSet\Control\Session Manager\Environment',
    'Path', Path);
end;

function NeedsAddPath(Param: string): boolean;
var
  OrigPath: string;
begin
  if not RegQueryStringValue(HKEY_LOCAL_MACHINE,
      'SYSTEM\CurrentControlSet\Control\Session Manager\Environment',
      'Path', OrigPath) then
  begin
    Result := True;
    exit;
  end;
  Result := Pos(';' + ExpandConstant(Param) + ';',
                ';' + OrigPath + ';') = 0;
end;
