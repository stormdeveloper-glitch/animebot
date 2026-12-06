; AnimeUZ — saytdan yuklab olinadigan o'rnatuvchi (Microsoft Store'dan tashqari).
; Yig'ish: ISCC /DAppVersion=1.0.5 installer.iss  (avval: flutter build windows --release)
; Foydalanuvchi papkasiga o'rnatiladi — administrator huquqi (UAC) so'ralmaydi.

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
; AppId o'zgartirilmasin: yangilanishlar eski o'rnatishni shu ID orqali topadi
AppId={{E7DB4545-5D06-4F46-ABD5-184967004AB9}
AppName=AnimeUZ
AppVersion={#AppVersion}
AppPublisher=StormDeveloper
AppPublisherURL=https://animes.uz
AppSupportURL=https://animes.uz
DefaultDirName={localappdata}\Programs\AnimeUZ
DefaultGroupName=AnimeUZ
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=build\installer
OutputBaseFilename=AnimeUZ-Setup
SetupIconFile=windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\AnimeUZ.exe
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=force

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
; *.msix bu yerga kirmaydi — u Store uchun alohida paket
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Excludes: "*.msix"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\AnimeUZ"; Filename: "{app}\AnimeUZ.exe"
Name: "{autodesktop}\AnimeUZ"; Filename: "{app}\AnimeUZ.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\AnimeUZ.exe"; Description: "{cm:LaunchProgram,AnimeUZ}"; Flags: nowait postinstall skipifsilent

[Code]
// Ochiq (yoki trayda qolgan) AnimeUZ fayllarni band qiladi: "MoveFile failed; code 5". O'rnatishdan oldin yopiladi.
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM AnimeUZ.exe', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Sleep(800);
  Result := '';
end;
