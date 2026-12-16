#define MyAppName "IoT Monitor"
#define MyAppVersion "0.9.2-beta"
#define MyAppExeName "IoT Monitor.exe"

[Setup]
AppId={{5086DC73-A5E3-4CCF-A828-9D327FEF27E5}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName=IoT Monitor 0.9.2 Beta
DefaultDirName={localappdata}\Programs\IoT Monitor
DefaultGroupName=IoT Monitor
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
MinVersion=10.0
OutputDir=dist\setup
OutputBaseFilename=IoT_Monitor_Setup_Beta_0.9.2
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\{#MyAppExeName}
SetupIconFile=iot_monitor.ico
SetupLogging=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "syncfirewall"; Description: "Omoguci IoT Monitor na privatnoj mrezi (TCP 1884, 8765; UDP 37021)"; GroupDescription: "Dodatne opcije:"
Name: "desktopicon"; Description: "Napravi precicu na radnoj povrsini"; GroupDescription: "Dodatne opcije:"
#ifexist "dist\IoT Monitor\drivers\CP210x\driver_ready.flag"
Name: "cp210xdriver"; Description: "Instaliraj Silicon Labs CP210x USB drajver (potrebne su administratorske dozvole)"; GroupDescription: "Dodatne opcije:"
#endif

[Files]
Source: "allow_sync_firewall.cmd"; DestDir: "{app}"; Flags: ignoreversion
Source: "dist\IoT Monitor\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
#ifexist "dist\IoT Monitor\drivers\CP210x\driver_ready.flag"
Source: "install_cp210x.cmd"; DestDir: "{app}\drivers\CP210x"; Flags: ignoreversion
#endif

[Icons]
Name: "{autoprograms}\IoT Monitor"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\iot_monitor.ico"
Name: "{autodesktop}\IoT Monitor"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\iot_monitor.ico"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Pokreni IoT Monitor"; Flags: nowait postinstall skipifsilent

[Code]
procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  DriverScript: String;
  CommandLine: String;
  DriverLog: String;
begin
#ifexist "dist\IoT Monitor\drivers\CP210x\driver_ready.flag"
  if (CurStep = ssPostInstall) and WizardIsTaskSelected('cp210xdriver') then
  begin
    // ShellExec('runas', '{sysnative}\\pnputil.exe', ...) na 64-bit Windowsu
    // ponekad vraca gresku 3 jer se Sysnative ne razresava u ShellExecuteEx.
    // Zato elevacija cilja pouzdan {cmd}, a CMD bira pravi 64-bit pnputil.
    DriverScript := ExpandConstant('{app}\drivers\CP210x\install_cp210x.cmd');
    DriverLog := ExpandConstant('{app}\drivers\CP210x\cp210x_install.log');

    if not FileExists(DriverScript) or
       not FileExists(ExpandConstant('{app}\drivers\CP210x\driver_ready.flag')) then
    begin
      MsgBox('CP210x drajver nije pronadjen u instalaciji.' + #13#10 +
             'IoT Monitor je uspesno instaliran.', mbError, MB_OK);
      Exit;
    end;

    // Standardni nacin citiranja Windows batch putanje sa razmacima.
    CommandLine := '/D /S /C ""' + DriverScript + '""';
    Log('CP210x: UAC pokrece {cmd} ' + CommandLine);

    if ShellExec('runas', ExpandConstant('{cmd}'), CommandLine,
                 ExpandConstant('{app}'), SW_SHOW,
                 ewWaitUntilTerminated, ResultCode) then
    begin
      Log('CP210x: skripta zavrsila kodom: ' + IntToStr(ResultCode));
      if ResultCode = 0 then
        MsgBox('CP210x USB drajver je dodat u Windows.' + #13#10 +
               'Povezite ESP32 i proverite da li se pojavljuje COM port.',
               mbInformation, MB_OK)
      else if ResultCode = 3010 then
        MsgBox('CP210x drajver je obradjen, Windows trazi restart.' + #13#10 +
               'Detalji: ' + DriverLog, mbInformation, MB_OK)
      else
        MsgBox('CP210x drajver nije uspesno instaliran. Izlazni kod: ' +
               IntToStr(ResultCode) + #13#10 +
               'Detalji: ' + DriverLog + #13#10 +
               'IoT Monitor je ipak instaliran.', mbError, MB_OK);
    end
    else
    begin
      Log('CP210x: nije pokrenut; Windows greska ' +
          IntToStr(ResultCode) + ': ' + SysErrorMessage(ResultCode));
      if ResultCode = 1223 then
        MsgBox('Instalacija CP210x drajvera je otkazana u UAC prozoru.' + #13#10 +
               'IoT Monitor je ipak instaliran.', mbInformation, MB_OK)
      else
        MsgBox('CP210x drajver nije pokrenut. Windows greska ' +
               IntToStr(ResultCode) + ': ' + SysErrorMessage(ResultCode) + #13#10 +
               'IoT Monitor je ipak instaliran.', mbError, MB_OK);
    end;
  end;
#endif
  if (CurStep = ssPostInstall) and WizardIsTaskSelected('syncfirewall') then
  begin
    CommandLine := '/D /S /C ""' + ExpandConstant('{app}\allow_sync_firewall.cmd') + '""';
    if ShellExec('runas', ExpandConstant('{cmd}'), CommandLine,
                 ExpandConstant('{app}'), SW_SHOW, ewWaitUntilTerminated, ResultCode) then
    begin
      if ResultCode <> 0 then
        MsgBox('Firewall pravila nisu dodata (kod ' + IntToStr(ResultCode) + ').' + #13#10 +
               'Proveri Windows Private Network i administrator dozvole.', mbInformation, MB_OK);
    end
    else
      MsgBox('Firewall pravila nisu dodata. Moguce je da je UAC zahtev odbijen.' + #13#10 +
             'IoT Monitor je ipak instaliran.', mbInformation, MB_OK);
  end;
end;
