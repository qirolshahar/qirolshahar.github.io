; The small program people download: it fetches the game from the "godot-latest" release, showing how much is done, goes on from
; where it was when the line breaks, unpacks it, puts the game on the desktop and in the start menu, and brings it up to date when run again.
; Built by .github/workflows/godot-setup.yml (Inno Setup 6). Windows 10 and 11 bring curl.exe and tar.exe with them.
#define Url "https://github.com/qirolshahar/qirolshahar.github.io/releases/download/godot-latest/QirolShahar-Godot-Windows.zip"

[Setup]
AppId={{6C0B7B2E-5E1C-4C55-9C0B-51A0B2D6A164}
AppName=Qirol Shahar
AppVersion=1.0
AppVerName=Qirol Shahar
AppPublisher=Qirol Shahar
DefaultDirName={localappdata}\Programs\QirolShahar
DefaultGroupName=Qirol Shahar
DisableProgramGroupPage=yes
DisableReadyPage=yes
DirExistsWarning=no
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputBaseFilename=QirolShahar-Setup
OutputDir=out
SetupIconFile=qirolshahar.ico
UninstallDisplayIcon={app}\QirolShahar.exe
UninstallDisplayName=Qirol Shahar
WizardStyle=modern
WizardSizePercent=110
ExtraDiskSpaceRequired=4700000000
CloseApplications=yes
Compression=lzma2

[Messages]
SetupAppTitle=Qirol Shahar
SetupWindowTitle=Qirol Shahar - o'rnatish
ButtonNext=&Davom etish
ButtonBack=&Orqaga
ButtonInstall=&O'rnatish
ButtonCancel=Bekor qilish
ButtonYes=&Ha
ButtonNo=&Yo'q
ButtonFinish=&Tayyor
ButtonBrowse=&Tanlash...
ButtonWizardBrowse=&Tanlash...
WizardSelectDir=O'yin qayerga o'rnatilsin?
SelectDirDesc=O'yin shu papkaga tushadi.
SelectDirLabel3=Qirol Shahar mana shu papkaga o'rnatiladi.
SelectDirBrowseLabel=Shunday qolsa ham bo'ladi: "Davom etish"ni bosing. Boshqa disk kerak bo'lsa "Tanlash"ni bosing.
DiskSpaceMBLabel=Kamida [mb] MB bo'sh joy kerak.
DiskSpaceWarningTitle=Diskda joy yetmaydi
DiskSpaceWarning=Kamida %1 KB bo'sh joy kerak, tanlangan diskda esa %2 KB bor.%n%nShunday ham davom etilsinmi?
DiskSpaceGBLabel=Kamida [gb] GB bo'sh joy kerak.
WizardReady=O'rnatishga tayyor
ReadyLabel1=Qirol Shahar o'rnatiladi yoki yangilanadi.
ReadyLabel2a="O'rnatish"ni bosing, qolganini dastur o'zi qiladi.
ReadyLabel2b="O'rnatish"ni bosing, qolganini dastur o'zi qiladi.
WizardPreparing=O'yin yuklanmoqda
PreparingDesc=Kompyuterga yuklab o'rnatilyapti.
WizardInstalling=O'rnatilmoqda
InstallingLabel=Qirol Shahar o'rnatilyapti, biroz kuting.
FinishedHeadingLabel=Qirol Shahar o'rnatildi
FinishedLabelNoIcons=O'yin tayyor.
FinishedLabel=O'yin tayyor. Ish stolidagi "Qirol Shahar" belgisini bosing.
ClickFinish=Oynani yopish uchun "Tayyor"ni bosing.
ExitSetupTitle=To'xtatilsinmi?
ExitSetupMessage=O'yin hali to'liq o'rnatilmadi. To'xtatsangiz, keyin shu faylni yana ochsangiz qolgan joyidan davom etadi.%n%nTo'xtatilsinmi?
StatusCreateIcons=Belgilar qo'yilyapti...
StatusRunProgram=Tugayapti...
ConfirmUninstall=%1 kompyuterdan butunlay o'chirilsinmi?
UninstalledAll=%1 o'chirildi.

[Files]
Source: "qirolshahar.ico"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autodesktop}\Qirol Shahar"; Filename: "{app}\QirolShahar.exe"; WorkingDir: "{app}"; IconFilename: "{app}\qirolshahar.ico"
Name: "{autoprograms}\Qirol Shahar"; Filename: "{app}\QirolShahar.exe"; WorkingDir: "{app}"; IconFilename: "{app}\qirolshahar.ico"

[Run]
Filename: "{app}\QirolShahar.exe"; Description: "O'yinni hozir ochish"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: files; Name: "{app}\QirolShahar.exe"
Type: files; Name: "{app}\libwebrtc_native*.dll"
Type: files; Name: "{app}\yuklanyapti.*"
Type: files; Name: "{app}\versiya.txt"
Type: filesandordirs; Name: "{app}\reklama"
Type: dirifempty; Name: "{app}"

[Code]
var
  Page: TOutputProgressWizardPage;
  Stopped: Boolean;

procedure StopClick(Sender: TObject);
begin
  if MsgBox('O''yin hali to''liq yuklanmadi. To''xtatsangiz, keyin shu faylni yana ochsangiz qolgan joyidan davom etadi.' + #13#10#13#10 + 'To''xtatilsinmi?', mbConfirmation, MB_YESNO) = IDYES then
    Stopped := True;
end;

function Ask(var Size: Int64; var Mark: String): Boolean;
var
  H: Variant;
begin
  Result := False;
  try
    H := CreateOleObject('WinHttp.WinHttpRequest.5.1');
    H.SetTimeouts(20000, 20000, 30000, 30000);
    H.Open('HEAD', '{#Url}', False);
    H.Send('');
    if H.Status = 200 then
    begin
      Size := StrToInt64Def(H.GetResponseHeader('Content-Length'), 0);
      Mark := H.GetResponseHeader('ETag');
      Result := Size > 1000000;
    end;
  except
    Log('Asking the release: ' + GetExceptionMessage);
  end;
end;

function Megs(N: Int64): String;
begin
  Result := IntToStr(N div 1048576);
end;

{ the size of a file that is just being written: the folder's own list is behind by minutes }
function OpenIt(F: String; Access, Share, Sec, How, Flags, Like: LongWord): LongWord;
external 'CreateFileW@kernel32.dll stdcall';
function SizeOfIt(H: LongWord; var N: Int64): Boolean;
external 'GetFileSizeEx@kernel32.dll stdcall';
function CloseIt(H: LongWord): Boolean;
external 'CloseHandle@kernel32.dll stdcall';

function Bytes(const F: String): Int64;
var
  H: LongWord;
begin
  Result := 0;
  H := OpenIt(F, 0, 7, 0, 3, 128, 0);
  if H <> $FFFFFFFF then
  begin
    if not SizeOfIt(H, Result) then
      Result := 0;
    CloseIt(H);
  end;
end;

{ runs a program in the background; Flag appears when it has ended }
function Start(const Line, Flag: String): Boolean;
var
  R: Integer;
begin
  DeleteFile(Flag);
  Result := Exec(ExpandConstant('{cmd}'), '/S /C "' + Line + ' & echo 1 > "' + Flag + '""', ExpandConstant('{tmp}'), SW_HIDE, ewNoWait, R);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Size, Got, Last, Was, Free, Total: Int64;
  Mark, Zip, Flag, Dir, Text: String;
  Known, Note: AnsiString;
  Tries, Shown: Integer;
  Speed: Double;
  Ok: Boolean;
  Before: TNotifyEvent;
begin
  Result := '';
  Dir := ExpandConstant('{app}');
  ForceDirectories(Dir);
  Zip := Dir + '\yuklanyapti.zip';
  Flag := ExpandConstant('{tmp}\tugadi.txt');
  Page := CreateOutputProgressPage('O''yin yuklanmoqda', 'Oynani yopmang. Internet uzilsa, qolgan joyidan davom etadi.');
  Page.Show;
  Stopped := False;
  Before := WizardForm.CancelButton.OnClick;
  WizardForm.CancelButton.OnClick := @StopClick;
  WizardForm.CancelButton.Visible := True;
  WizardForm.CancelButton.Enabled := True;
  try
    Page.SetText('Internetga ulanilyapti...', '');
    Page.SetProgress(0, 1000);
    Tries := 0;
    while not Ask(Size, Mark) do
    begin
      Tries := Tries + 1;
      if Tries >= 5 then
      begin
        Result := 'Internetga ulanib bo''lmadi. Internetni tekshirib, shu faylni yana oching.';
        Exit;
      end;
      Sleep(2000);
    end;
    { the newest game is already here }
    Known := '';
    Ok := LoadStringFromFile(Dir + '\versiya.txt', Known);
    if Ok and (String(Known) = Mark) and FileExists(Dir + '\QirolShahar.exe') then
      Exit;
    { what was left of another version is of no use }
    Note := '';
    Ok := LoadStringFromFile(Dir + '\yuklanyapti.txt', Note);
    { a download that was broken off goes on by itself for two minutes at most: two must not write to one file }
    Tries := 0;
    while FileExists(Zip) and (Tries < 130) and not RenameFile(Zip, Zip + '.eski') do
    begin
      Page.SetText('Avvalgi yuklash tugashi kutilyapti...', '');
      Page.SetProgress(0, 1000);
      Sleep(1000);
      Tries := Tries + 1;
    end;
    if FileExists(Zip + '.eski') then
      RenameFile(Zip + '.eski', Zip);
    if not Ok or (String(Note) <> Mark) then
      DeleteFile(Zip);
    SaveStringToFile(Dir + '\yuklanyapti.txt', Mark, False);
    if GetSpaceOnDisk64(Dir, Free, Total) and (Free < Size * 2 - Bytes(Zip) - Bytes(Dir + '\QirolShahar.exe') + 200000000) then
    begin
      Result := 'Diskda joy yetmaydi: kamida ' + Megs(Size * 2 + 200000000) + ' MB bo''sh joy kerak. Boshqa diskni tanlang yoki joy bo''shating.';
      Exit;
    end;
    Tries := 0;
    Last := Bytes(Zip);
    Speed := 0;
    while Bytes(Zip) < Size do
    begin
      Was := Bytes(Zip);
      Start('"' + ExpandConstant('{sys}\curl.exe') + '" -L -s -S --connect-timeout 20 --speed-limit 1000 --speed-time 40 --max-time 120 -C - -o "' + Zip + '" "{#Url}"', Flag);
      Shown := 0;
      while not FileExists(Flag) do
      begin
        Sleep(250);
        Shown := Shown + 1;
        Got := Bytes(Zip);
        if Shown mod 4 = 0 then
        begin
          if Speed = 0 then Speed := Got - Last else Speed := Speed * 0.9 + (Got - Last) * 0.1;
          Last := Got;
        end;
        Text := Megs(Got) + ' / ' + Megs(Size) + ' MB';
        if Speed > 20000 then
          Text := Text + '     taxminan ' + IntToStr(Trunc((Size - Got) / Speed / 60) + 1) + ' daqiqa qoldi';
        Page.SetText('O''yin yuklanyapti:  ' + IntToStr((Got * 100) div Size) + '%', Text);
        Page.SetProgress((Got * 900) div Size, 1000);
        if Stopped then
        begin
          Result := 'To''xtatildi. Yuklangan joyi saqlandi: shu faylni yana ochsangiz, davom etadi.';
          Exit;
        end;
      end;
      Got := Bytes(Zip);
      if Got > Size then
      begin
        DeleteFile(Zip);
        Got := 0;
      end;
      if Got > Was + 100000 then Tries := 0 else Tries := Tries + 1;
      if (Got < Size) and (Tries >= 12) then
      begin
        Result := 'Internet uzilib qoldi. Yuklangan joyi saqlandi: shu faylni yana ochsangiz, davom etadi.';
        Exit;
      end;
      if (Got < Size) and (Tries > 0) then
      begin
        Page.SetText('Internet uzildi, yana ulanilyapti...', Megs(Got) + ' / ' + Megs(Size) + ' MB');
        Sleep(3000);
      end;
    end;
    { unpack it }
    WizardForm.CancelButton.Enabled := False;
    DeleteFile(Dir + '\versiya.txt');
    DeleteFile(Dir + '\QirolShahar.exe');
    if FileExists(Dir + '\QirolShahar.exe') then
    begin
      Result := 'O''yin ochiq turibdi. Uni yopib, shu faylni yana oching.';
      Exit;
    end;
    Start('"' + ExpandConstant('{sys}\tar.exe') + '" -xf "' + Zip + '" -C "' + Dir + '"', Flag);
    while not FileExists(Flag) do
    begin
      Sleep(250);
      Got := (Bytes(Dir + '\QirolShahar.exe') * 2) div 3;      { unpacked it is about half as big again }
      if Got > Size then Got := Size;
      Page.SetText('O''yin ochilyapti:  ' + IntToStr((Got * 100) div Size) + '%', 'Oxirgi qadam.');
      Page.SetProgress(900 + (Got * 100) div Size, 1000);
    end;
    if Bytes(Dir + '\QirolShahar.exe') < 100000000 then
    begin
      DeleteFile(Zip);
      Result := 'Yuklangan fayl buzilgan ekan. Shu faylni yana oching, qaytadan yuklanadi.';
      Exit;
    end;
    DeleteFile(Zip);
    DeleteFile(Dir + '\yuklanyapti.txt');
    SaveStringToFile(Dir + '\versiya.txt', Mark, False);
  finally
    WizardForm.CancelButton.OnClick := Before;
    Page.Hide;
  end;
end;
