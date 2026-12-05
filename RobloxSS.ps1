<#
 RobloxSS.ps1 (고속판) - 로블록스 스크린셰어용 PC 검사
 관리자 PowerShell:
   & ([scriptblock]::Create((irm "https://raw.githubusercontent.com/<아이디>/<레포>/main/RobloxSS.ps1")))
 옵션: -Days 14  -Full(Program Files/Windows까지 전수, 느림)  -Usn  -SkipBrowser  -HashUrl <URL>  -MaxDeep 4000
 속도 원리: robocopy 병렬 수집 → 메타데이터로 의심 후보만 선별 → 후보만 runspace 병렬 심층분석
#>
param(
    [string]$HashList = "",
    [string]$HashUrl  = "",
    [string]$Game     = "RobloxPlayerBeta",
    [int]$Days        = 30,
    [int]$Threads     = [Math]::Min(16, [Environment]::ProcessorCount * 2),
    [int]$MaxDeep     = 4000,
    [string]$OutDir   = "$([Environment]::GetFolderPath('Desktop'))\RobloxSS_$(Get-Date -Format yyyyMMdd_HHmmss)",
    [switch]$Full, [switch]$Usn, [switch]$SkipBrowser, [switch]$NoOpen
)
$ErrorActionPreference = 'SilentlyContinue'
$T0 = Get-Date
function Stamp($m) { Write-Host ("[{0:mm\:ss}] {1}" -f ((Get-Date) - $T0), $m) -ForegroundColor Cyan }
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrator')
if (-not $isAdmin) { Write-Host "[!] 관리자 권한이 아니면 프리패치/로그/휴지통/BAM 검사가 누락됩니다." -ForegroundColor Yellow }
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
if ($Full) { $MaxDeep = 1000000 }

# ═══════════ 패턴 (보강하며 사용) ═══════════
# 파일명용(넓음) / 폴더·프로세스·로그·기록용(고유 이름만)
$ExecStrong = 'xeno|solara|synapse|krnl|fluxus|jjsploit|jj_?sploit|seliware|sirhurt|sir_?hurt|potassium|velocity|volcano|isaeva|madium|madius|serotonin|bytebreaker|byte_?breaker|zynova|nexomia|dx9ware|opiumware|macsploit|arceus|vega_?x|script_?ware|nezur|ronix|yub_?x|wearedevs|rbxexec|robloxexec|roblox_?exploit|roexec|proxima|zorara|matrix_?hub|executor|exploit|aimbot|wallhack|triggerbot|spoofer|hwid_?spoof|kdmapper|manual_?map|dll_?injector|extreme_?injector|cheat_?engine|unknowncheats|\bcheat'
$ExecDistinct = 'xeno|solara|synapse|krnl|fluxus|jjsploit|seliware|sirhurt|potassium|velocity|volcano|isaeva|madium|madius|serotonin|bytebreaker|zynova|nexomia|dx9ware|opiumware|macsploit|arceus|vega_?x|script_?ware|nezur|ronix|yub_?x|wearedevs|executor|exploit|unknowncheats|cheat_?engine|kdmapper|hwid_?spoof|aimbot|wallhack|triggerbot'
$ExecExact  = '^(wave|volt|real|luna|delta|essential|pluto|supq|yauri|rosemary|photon|axis|lynx|lumen|lucid|athena|swift|comet|celery|cosmic|hydrogen|codex|electron|oxygen|awp|matcha|vortex|nexo|yub|vega)([ _\-\.]?(v?\d[\d\.]*[a-z]?|exec|executor|exploit|loader|installer|setup|bootstrapper|launcher|ui|x|z|beta|bin|injector))?$'
$WeakNames  = 'hack|injector|loader|bypass|unlock|bhop|macro|crack|keygen|spoof|inject|bootstrapper|decompiler'
$SusPath    = '\\(Temp|Downloads|Desktop|Documents|Music|Videos|Pictures)\\|\\AppData\\|\\ProgramData\\|\\Users\\Public\\|\\\$Recycle\.Bin\\|\\Windows\\Temp\\|\\Windows\\Tasks\\|\\PerfLogs\\'
$HotDirs    = '\\(Temp|Downloads|Desktop|Documents)\\|\\Users\\Public\\|\\\$Recycle\.Bin\\|\\Windows\\(Temp|Tasks)\\|\\PerfLogs\\'
$NoiseDirs  = '\\AppData\\Local\\(Microsoft|Google|Packages|Mozilla|NVIDIA|Programs\\Microsoft VS Code|Programs\\Python|pip|npm-cache|Temp\\(chocolatey|pip|npm|NVIDIA))\\|\\AppData\\Roaming\\(Microsoft|Mozilla|Code|npm)\\|\\ProgramData\\(Microsoft|Package Cache|Packages|NVIDIA|Intel|Epic|Razer)\\'
$SkipDirs   = '\\WinSxS\\|\\Windows\\assembly\\|\\Windows\\Installer\\|\\Windows\\servicing\\|\\Windows\\SoftwareDistribution\\|\\Windows\\Microsoft\.NET\\'
$Keywords   = 'identifyexecutor|getexecutorname|hookmetamethod|hookfunction|getrawmetatable|firetouchinterest|fireclickdetector|loadstring\(game:HttpGet|getgenv|checkcaller|newcclosure|syn\.request|aimbot|wallhack|triggerbot|silent aim|skinchanger|kdmapper|manualmap|cheat engine|unknowncheats|hwid spoof|vmprotect|themida|\.vmp0|\.themida|luau_load|rbx_?inject'
$Packers    = '^(\.vmp\d|\.themida|\.winlice|UPX\d|\.aspack|\.adata|\.enigma\d|\.petite|\.mpress\d|\.nsp\d|\.boom|\.svkp|\.perplex|\.yp|\.packed|\.ndata)$'
$CheatHosts = 'unknowncheats|mpgh|elitepvpers|guidedhacking|skycheats|wearedevs|v3rmillion|rbxscript|rscripts|robloxscripts|executor|exploit|injector|spoof|discord(app)?\.com/attachments|mediafire|anonfiles|gofile|mega\.nz'
$SysNames   = 'svchost|csrss|lsass|winlogon|services|smss|explorer|taskhost(w)?|dwm|conhost|wininit|spoolsv|rundll32|dllhost|runtimebroker|searchindexer|audiodg|ctfmon'
$VulnDrivers= 'iqvw64e|capcom|gdrv|dbutil_2_3|rtcore64|rtcore32|asio(3)?|asrdrv|winring0|cpuz|speedfan|physmem|ene\.sys|nvoclock|msio64|atillk64|bs_flash|mhyprot|zam64|kprocesshacker|throttlestop|wnbios|amifldrv|ntiolib|phymem|eneio|glckio|inpoutx64|kdmapper'
$LuaApis    = 'loadstring\s*\(\s*game:HttpGet|getgenv|hookfunction|hookmetamethod|getrawmetatable|setreadonly|firetouchinterest|fireclickdetector|fireproximityprompt|identifyexecutor|getexecutorname|checkcaller|newcclosure|setclipboard|syn\.|Drawing\.new|getconnections|firesignal|getnilinstances|getgc\s*\(|queue_on_teleport|writefile|isfile|getcustomasset'
$BrowserPat = 'xeno\.?(now|exec|gg)|solara|synapse ?x|krnl|fluxus|jjsploit|seliware|sirhurt|potassium|wearedevs|rbxscript|unknowncheats|roblox.?(executor|exploit)|cheat.?engine|aimbot|wallhack|hwid.?spoof|kdmapper|isaeva|madium|volcano.?(exec|roblox)|bytebreaker'

# 해시 목록 (코드엔 해시 없음, 외부 목록으로만)
$hashSet = New-Object 'System.Collections.Generic.HashSet[string]'
$lines = $null
if ($HashList -and (Test-Path $HashList)) { $lines = Get-Content $HashList }
elseif ($PSScriptRoot -and (Test-Path "$PSScriptRoot\cheat_hashes.txt")) { $lines = Get-Content "$PSScriptRoot\cheat_hashes.txt" }
elseif ($HashUrl -and $HashUrl -notmatch '<') { try { $lines = ([string](Invoke-RestMethod $HashUrl -UseBasicParsing)) -split "`n" } catch { Write-Host "[!] 해시 목록 다운로드 실패" -ForegroundColor Yellow } }
if ($lines) { $lines | ForEach-Object { $l = ($_ -split '#')[0].Trim(); if ($l) { [void]$hashSet.Add((($l -split '[,\s;]')[0]).ToUpper()) } }
    Write-Host "[+] 알려진 치트 해시 $($hashSet.Count)개 로드" -ForegroundColor Green }
else { Write-Host "[i] 해시 목록 없음 - 해시 비교 생략" -ForegroundColor DarkYellow }

$cfg = @{ Hashes=$hashSet; Strong=$ExecStrong; Distinct=$ExecDistinct; Exact=$ExecExact; Weak=$WeakNames; SusPath=$SusPath; Keywords=$Keywords
          Packers=$Packers; CheatHosts=$CheatHosts; SysNames=$SysNames; Days=$Days }

# 빠른 엔트로피 (C#)
try { Add-Type -TypeDefinition @"
using System;
public static class FastX {
  public static double Entropy(byte[] b, int len) {
    long[] c = new long[256];
    for (int i = 0; i < len; i++) c[b[i]]++;
    double e = 0;
    for (int i = 0; i < 256; i++) { if (c[i] > 0) { double p = (double)c[i] / len; e -= p * Math.Log(p, 2); } }
    return e;
  }
}
"@ } catch {}

# ═══════════ 파일 1개 심층 분석 (후보에만 실행) ═══════════
$Analyze = {
    param([string]$path, $cfg)
    $score = 0; $r = New-Object System.Collections.Generic.List[string]
    try { $fi = New-Object IO.FileInfo $path } catch { return }
    if (-not $fi.Exists) { return }
    $name = $fi.Name; $now = Get-Date
    $susLoc = $path -match $cfg.SusPath
    $inRoblox = $path -match '\\Roblox\\Versions\\'

    $bytes = $null; $sha = $null
    try {
        $fs = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
        try {
            if ($fi.Length -le 16MB) {
                $bytes = New-Object byte[] ([int]$fi.Length); [void]$fs.Read($bytes, 0, $bytes.Length)
                $sha = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)).Replace('-','')
            } else { $sha = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($fs)).Replace('-','') }
        } finally { $fs.Dispose() }
    } catch { $r.Add('읽기 불가(잠김/권한)') }
    if ($sha -and $cfg.Hashes.Contains($sha)) { $score += 100; $r.Add('★알려진 치트 해시 일치') }

    $sig = Get-AuthenticodeSignature -LiteralPath $path
    $status = "$($sig.Status)"; $signer = ''
    if ($sig.SignerCertificate) { $signer = ($sig.SignerCertificate.Subject -replace '^.*?CN="?([^,"]+).*$','$1') }
    $signedOk = ($status -eq 'Valid')
    if ($status -eq 'NotSigned') { $score += 5; $r.Add('서명 없음'); if ($susLoc) { $score += 25; $r.Add('서명 없음 + 비정상 위치') } }
    elseif (-not $signedOk) { $score += 30; $r.Add("서명 무효($status)") }
    if ($inRoblox -and -not $signedOk) { $score += 25; $r.Add('Roblox 설치 폴더 내 비서명/변조 파일') }
    if ($inRoblox -and $signedOk -and $signer -notmatch 'Roblox|Microsoft|Google|NVIDIA|Intel|AMD') { $score += 20; $r.Add("Roblox 폴더 내 외부 서명자($signer)") }

    if ($susLoc) { $score += 8; $r.Add('임시/AppData/다운로드 등 비정상 위치') }
    if ($fi.Attributes -band ([IO.FileAttributes]::Hidden -bor [IO.FileAttributes]::System)) { if ($path -notmatch '\\Windows\\') { $score += 15; $r.Add('숨김/시스템 속성') } }
    if ($path -match '\\\$Recycle\.Bin\\') { $score += 10; $r.Add('휴지통 내 실행파일') }
    if ($path -match '\\(auto[ _\-]?exec(ute)?|workspace)\\') { $score += 20; $r.Add('익스큐터 폴더 구조(autoexec/workspace) 내부') }

    $base = [IO.Path]::GetFileNameWithoutExtension($name)
    if ($base -match $cfg.Strong) { $score += 50; $r.Add('익스큐터/치트 이름 패턴(강)') }
    elseif ($base -match $cfg.Exact) { $score += 30; $r.Add('익스큐터 이름과 일치') }
    elseif ($base -match $cfg.Weak) { $score += 12; $r.Add('의심 이름 패턴(약)') }
    if ($base -cmatch '^[A-Za-z0-9]{8,24}$' -and $base -cmatch '[a-z]' -and $base -cmatch '[A-Z]' -and $base -match '\d') { $score += 10; $r.Add('랜덤 문자열 이름') }
    if ($base -match "^($($cfg.SysNames))$" -and $path -notmatch '\\Windows\\(System32|SysWOW64|WinSxS)\\|\\Windows\\explorer\.exe$') { $score += 40; $r.Add('시스템 프로세스 이름 위장') }

    if (-not $signedOk) {
        if ($fi.LastWriteTime -gt $now.AddDays(-$cfg.Days)) { $score += 10; $r.Add("최근 $($cfg.Days)일 내 수정") }
        elseif ($fi.CreationTime -gt $now.AddDays(-$cfg.Days)) { $score += 10; $r.Add("최근 $($cfg.Days)일 내 생성") }
    }
    if ($fi.LastWriteTime -gt $now.AddDays(1)) { $score += 20; $r.Add('수정시각이 미래(시간 조작)') }

    $compile = $null
    if ($bytes -and $bytes.Length -gt 0x100) {
        if ($bytes[0] -ne 0x4D -or $bytes[1] -ne 0x5A) { $score += 30; $r.Add('확장자 위장(PE 아님)') }
        else {
            $pe = [BitConverter]::ToInt32($bytes, 0x3C)
            if ($pe -gt 0 -and ($pe + 24) -lt $bytes.Length -and $bytes[$pe] -eq 0x50 -and $bytes[$pe+1] -eq 0x45) {
                $ts = [BitConverter]::ToUInt32($bytes, $pe + 8)
                if ($ts -gt 0) { try { $compile = [DateTimeOffset]::FromUnixTimeSeconds($ts).LocalDateTime } catch {} }
                if ($compile -and $compile -gt $fi.LastWriteTime.AddDays(1)) { $score += 15; $r.Add('컴파일 시각 > 수정 시각(조작/결정적 빌드)') }
                $n = [BitConverter]::ToUInt16($bytes, $pe + 6); $opt = [BitConverter]::ToUInt16($bytes, $pe + 20); $so = $pe + 24 + $opt
                for ($i = 0; $i -lt $n; $i++) {
                    $o = $so + $i * 40; if ($o + 8 -gt $bytes.Length) { break }
                    $sn = [Text.Encoding]::ASCII.GetString($bytes, $o, 8).TrimEnd([char]0)
                    if ($sn -match $cfg.Packers) { $score += 25; $r.Add("패커/프로텍터 섹션($sn)"); break }
                }
            }
        }
    }

    if ($bytes -and -not $signedOk -and $bytes.Length -gt 4096) {
        $ent = 0; try { $ent = [FastX]::Entropy($bytes, $bytes.Length) } catch {}
        if ($ent -gt 7.4) { $score += 15; $r.Add("고엔트로피 $([Math]::Round($ent,2))") }
        $txt = [Text.Encoding]::GetEncoding(28591).GetString($bytes).Replace([string][char]0, '')
        $m = [regex]::Matches($txt, $cfg.Keywords, 'IgnoreCase')
        if ($m.Count -gt 0) { $kw = ($m | ForEach-Object { $_.Value.ToLower() } | Select-Object -Unique | Select-Object -First 5) -join ','; $score += 40; $r.Add("치트/로블록스 관련 문자열($kw)") }
        if ($txt -match 'WriteProcessMemory' -and $txt -match 'CreateRemoteThread' -and $txt -match 'LoadLibrary') { $score += 12; $r.Add('프로세스 인젝션 API 조합') }
        if ($txt -match 'RobloxPlayerBeta' -and $txt -match 'OpenProcess|NtOpenProcess|VirtualAllocEx|NtWriteVirtualMemory') { $score += 25; $r.Add('RobloxPlayerBeta 대상 프로세스 접근 API') }
        if ($txt -match 'NtLoadDriver|MmCopyVirtualMemory|\\DosDevices\\') { $score += 10; $r.Add('커널/드라이버 API') }
    }

    $zone = ''
    try {
        $z = Get-Content -LiteralPath $path -Stream Zone.Identifier -ErrorAction Stop
        $zone = (($z | Where-Object { $_ -match '^(HostUrl|ReferrerUrl)=' }) -join ' ') -replace '(HostUrl|ReferrerUrl)=',''
        if ($zone -match $cfg.CheatHosts -or $zone -match $cfg.Distinct) { $score += 30; $r.Add('치트/익스큐터 관련 사이트에서 다운로드') }
    } catch {}

    if ($score -le 0) { return }
    $lvl = if ($score -ge 100) { 'CRITICAL' } elseif ($score -ge 50) { 'HIGH' } elseif ($score -ge 25) { 'MEDIUM' } else { 'LOW' }
    [pscustomobject]@{ Score=$score; Level=$lvl; Path=$path; SHA256=$sha; Signature=$status; Signer=$signer; SizeKB=[int]($fi.Length/1KB)
        Created=$fi.CreationTime; Modified=$fi.LastWriteTime; Compiled=$compile; Download=$zone; Reasons=($r -join ' | ') }
}

# ═══════════ 1. 병렬 파일 수집 (robocopy) ═══════════
Stamp "1/4 파일 수집 (robocopy 병렬)"
$tmp = Join-Path $env:TEMP "rss_$PID"; New-Item -ItemType Directory $tmp -Force | Out-Null
$drives = [IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -in 'Fixed','Removable' }
$bigSkip = @('Windows','Program Files','Program Files (x86)','$Recycle.Bin','System Volume Information','Recovery','Config.Msi','PerfLogs','Documents and Settings')
$tasks = New-Object System.Collections.Generic.List[object]   # @{Src; Rec; XD}
$xdCommon = @('WinSxS','node_modules','.git','WindowsApps','Installer')
foreach ($d in $drives) {
    $root = $d.RootDirectory.FullName
    $tasks.Add(@{ Src=$root; Rec=$false; XD=@() })
    foreach ($dir in Get-ChildItem $root -Directory -Force) {
        if (-not $Full -and $bigSkip -contains $dir.Name) { continue }
        if ($dir.Name -in 'System Volume Information','$Recycle.Bin','Recovery','Config.Msi') { continue }
        if ($dir.Name -eq 'Users') {
            foreach ($u in Get-ChildItem $dir.FullName -Directory -Force) {
                $tasks.Add(@{ Src=$u.FullName; Rec=$true; XD=($xdCommon + 'AppData') })
                foreach ($sub in 'Local','Roaming','LocalLow') { $p = Join-Path $u.FullName "AppData\$sub"; if (Test-Path $p) { $tasks.Add(@{ Src=$p; Rec=$true; XD=$xdCommon }) } }
            }
        } else { $tasks.Add(@{ Src=$dir.FullName; Rec=$true; XD=$xdCommon }) }
    }
    foreach ($p in 'Windows\Temp','Windows\Tasks','PerfLogs') { $pp = Join-Path $root $p; if (Test-Path $pp) { $tasks.Add(@{ Src=$pp; Rec=$true; XD=@() }) } }
}
$procs = @(); $i = 0
foreach ($t in $tasks) {
    $i++; $log = Join-Path $tmp "$i.log"
    $a = @("`"$($t.Src.TrimEnd('\'))\.`"", 'NULL', '*.exe','*.dll','*.lua','*.luau','/L','/NJH','/NJS','/NDL','/NC','/NS','/NP','/FP','/TS','/XJ','/R:0','/W:0',"/UNILOG:`"$log`"")
    if ($t.Rec) { $a += '/S' }
    if ($t.XD.Count) { $a += '/XD'; $a += ($t.XD | ForEach-Object { "`"$_`"" }) }
    $procs += Start-Process robocopy -ArgumentList $a -WindowStyle Hidden -PassThru
    while (@($procs | Where-Object { -not $_.HasExited }).Count -ge ([Math]::Max(4, $Threads))) { Start-Sleep -Milliseconds 100 }
}
$procs | ForEach-Object { if (-not $_.HasExited) { [void]$_.WaitForExit(240000) } }
$procs | Where-Object { -not $_.HasExited } | ForEach-Object { Stop-Process -Id $_.Id -Force }
Stamp "수집 프로세스 $($tasks.Count)개 완료, 파싱 중"

# 파싱 + 후보 선별
$rxLine  = [regex]::new('^\s*(?:(\d{4}/\d{2}/\d{2} \d{2}:\d{2}:\d{2})\s+)?([A-Za-z]:\\.+?)\s*$')
$o = [Text.RegularExpressions.RegexOptions]'IgnoreCase,Compiled'
$rxName   = [regex]::new("(?:$ExecStrong|$WeakNames)", $o)
$rxExact  = [regex]::new($ExecExact, $o)
$rxHot    = [regex]::new($HotDirs, $o)
$rxNoise  = [regex]::new($NoiseDirs, $o)
$rxRoblox = [regex]::new('\\Roblox\\Versions\\', $o)
$rxApp    = [regex]::new('\\AppData\\|\\ProgramData\\', $o)
$rxFolder = [regex]::new("\\(?:auto[ _\-]?exec(?:ute)?|(?:$ExecDistinct)[^\\]*)\\", $o)
$rxSkip   = [regex]::new($SkipDirs, $o)
$cutStr = (Get-Date).AddDays(-$Days).ToString('yyyy/MM/dd HH:mm:ss')
$cand = New-Object System.Collections.Generic.List[object]
$luaFiles = New-Object System.Collections.Generic.List[string]
$folderHits = New-Object 'System.Collections.Generic.HashSet[string]'
$total = 0
foreach ($lg in Get-ChildItem $tmp -Filter *.log) {
    foreach ($ln in [IO.File]::ReadLines($lg.FullName, [Text.Encoding]::Unicode)) {
        $m = $rxLine.Match($ln); if (-not $m.Success) { continue }
        $path = $m.Groups[2].Value
        if ($path.EndsWith('.lua', 'OrdinalIgnoreCase') -or $path.EndsWith('.luau', 'OrdinalIgnoreCase')) { if ($luaFiles.Count -lt 3000 -and $path -notmatch '\\steamapps\\|\\Roblox\\Versions\\') { $luaFiles.Add($path) }; continue }
        $total++
        if (-not $Full -and $rxSkip.IsMatch($path)) { continue }
        $recent = ($m.Groups[1].Success -and [string]::CompareOrdinal($m.Groups[1].Value, $cutStr) -gt 0)
        $fm = $rxFolder.Match($path); if ($fm.Success) { [void]$folderHits.Add($path.Substring(0, $fm.Index + $fm.Length - 1)) }
        $leaf = [IO.Path]::GetFileNameWithoutExtension($path)
        $isExe = $path.EndsWith('.exe', 'OrdinalIgnoreCase')
        $pri = 99
        if ($rxName.IsMatch($leaf) -or $rxExact.IsMatch($leaf)) { $pri = 1 }
        elseif ($fm.Success) { $pri = 1 }
        elseif ($rxRoblox.IsMatch($path)) { $pri = 2 }
        elseif ($rxHot.IsMatch($path)) { $pri = 2 }
        elseif ($rxApp.IsMatch($path)) {
            if ($rxNoise.IsMatch($path)) { if ($recent -and $isExe) { $pri = 5 } }
            elseif ($recent) { $pri = 3 } elseif ($isExe) { $pri = 6 }
        }
        elseif ($recent) { $pri = 4 }
        elseif ($Full) { $pri = 8 }
        if ($pri -lt 99) { $cand.Add([pscustomobject]@{ P = $pri; R = [int]$recent; Path = $path }) }
    }
}
Remove-Item $tmp -Recurse -Force
$sel = @($cand | Sort-Object P, @{e={$_.R};Descending=$true} | Select-Object -First $MaxDeep | ForEach-Object { $_.Path })
Stamp "전체 exe/dll $total개 중 후보 $($cand.Count)개 → 심층분석 $($sel.Count)개 · lua $($luaFiles.Count)개"

# ═══════════ 2. 후보 병렬 심층분석 (runspace pool) ═══════════
Stamp "2/4 심층분석 (스레드 $Threads)"
$pool = [runspacefactory]::CreateRunspacePool(1, $Threads); $pool.Open()
$text = '$ErrorActionPreference="SilentlyContinue"; ' + $Analyze.ToString()
$jobs = New-Object System.Collections.Generic.List[object]; $bs = 15
for ($k = 0; $k -lt $sel.Count; $k += $bs) {
    $batch = $sel[$k..([Math]::Min($k + $bs, $sel.Count) - 1)]
    $ps = [powershell]::Create(); $ps.RunspacePool = $pool
    [void]$ps.AddScript('param($b,$t,$c) $a=[scriptblock]::Create($t); foreach($f in $b){ & $a $f $c }').AddArgument($batch).AddArgument($text).AddArgument($cfg)
    $jobs.Add([pscustomobject]@{ PS = $ps; H = $ps.BeginInvoke() })
}
$results = New-Object System.Collections.Generic.List[object]; $done = 0
foreach ($j in $jobs) {
    $res = $j.PS.EndInvoke($j.H); foreach ($x in $res) { if ($x) { $results.Add($x) } }
    $j.PS.Dispose(); $done++
    if ($done % 10 -eq 0) { Write-Progress -Activity '심층분석' -Status "$done / $($jobs.Count)" -PercentComplete ($done * 100 / [Math]::Max(1,$jobs.Count)) }
}
$pool.Close(); Write-Progress -Activity '심층분석' -Completed
$results = @($results | Sort-Object Score -Descending)
Stamp "분석 완료 - 의심 파일 $($results.Count)개"

# ═══════════ 3. 로블록스 · 시스템 흔적 ═══════════
Stamp "3/4 로블록스 · 시스템 흔적"
$sys = New-Object System.Collections.Generic.List[object]
function Add-Sys($cat, $detail, $sev = 'INFO') { $sys.Add([pscustomobject]@{ Severity=$sev; Category=$cat; Detail=$detail }) }
function Read-Shared($p, $max = 80MB) { try { $fs = [IO.File]::Open($p,'Open','Read','ReadWrite'); try { $n = [int][Math]::Min($fs.Length, $max); $b = New-Object byte[] $n; [void]$fs.Read($b,0,$n); return $b } finally { $fs.Dispose() } } catch { return $null } }

# 3-1 익스큐터 폴더 (수집 중 발견 + 주요 위치 얕은 탐색)
foreach ($fh in $folderHits) { Add-Sys '익스큐터/autoexec 폴더 (내부에 exe/dll/lua 존재)' $fh 'HIGH' }
$rootsShallow = @($env:LOCALAPPDATA, $env:APPDATA, $env:ProgramData, "$env:USERPROFILE\Desktop", "$env:USERPROFILE\Downloads", "$env:USERPROFILE\Documents", "$env:SystemDrive\") | Where-Object { $_ -and (Test-Path $_) }
foreach ($rt in $rootsShallow) {
    foreach ($d1 in Get-ChildItem $rt -Directory -Force) {
        foreach ($dd in @($d1) + @(Get-ChildItem $d1.FullName -Directory -Force)) {
            if ($dd.Name -match '^(auto[ _\-]?exec(ute)?)$' -or $dd.Name -match $ExecDistinct) { Add-Sys '익스큐터/치트 이름 폴더' $dd.FullName 'HIGH' }
        }
    }
}

# 3-2 Lua 스크립트 내용
foreach ($lf in $luaFiles) {
    try { $fi = New-Object IO.FileInfo $lf; if ($fi.Length -gt 2MB -or $fi.Length -eq 0) { continue }
        $t = [IO.File]::ReadAllText($lf); $mm = [regex]::Matches($t, $LuaApis, 'IgnoreCase') | ForEach-Object { $_.Value.ToLower() } | Select-Object -Unique
        if (@($mm).Count -ge 2) { Add-Sys '익스큐터용 Lua 스크립트' ("{0}  API: {1}  수정 {2}" -f $lf, ((@($mm) | Select-Object -First 6) -join ','), $fi.LastWriteTime) 'HIGH' }
        elseif ($lf -match '\\(autoexec|autoexecute|workspace)\\') { Add-Sys 'autoexec/workspace 내 Lua' "$lf  수정 $($fi.LastWriteTime)" 'MEDIUM' }
    } catch {}
}

# 3-3 로블록스 설치/로그
$rbx = "$env:LOCALAPPDATA\Roblox"
if (Test-Path $rbx) {
    Get-ChildItem "$rbx\Versions" -Directory | ForEach-Object {
        $exe = Join-Path $_.FullName 'RobloxPlayerBeta.exe'
        if (Test-Path $exe) { $s = Get-AuthenticodeSignature -LiteralPath $exe
            if ($s.Status -ne 'Valid' -or $s.SignerCertificate.Subject -notmatch 'Roblox') { Add-Sys 'RobloxPlayerBeta 서명 비정상' "$exe [$($s.Status)]" 'HIGH' } }
        $cs = Join-Path $_.FullName 'ClientSettings\ClientAppSettings.json'
        if (Test-Path $cs) { $fj = ((Get-Content $cs -Raw) -replace '\s+',' '); if ($fj.Length -gt 200) { $fj = $fj.Substring(0,200) }; Add-Sys 'FFlag 설정 파일(ClientAppSettings.json)' "$cs  $fj" 'MEDIUM' }
    }
    Get-ChildItem "$rbx\logs" -Filter *.log | Sort-Object LastWriteTime -Descending | Select-Object -First 30 | ForEach-Object {
        $t = Get-Content $_.FullName -Raw
        $mm = [regex]::Matches($t, $ExecDistinct, 'IgnoreCase') | ForEach-Object { $_.Value.ToLower() } | Select-Object -Unique
        if (@($mm).Count) { Add-Sys '로블록스 로그에 익스큐터 이름' "$($_.Name) : $((@($mm)|Select-Object -First 5) -join ',')" 'MEDIUM' }
    }
}
if (Test-Path "$env:LOCALAPPDATA\Bloxstrap") { Add-Sys '참고: Bloxstrap 설치됨' '(허용 도구지만 FFlag 변경 여부 확인)' 'INFO' }

# 3-4 프로세스 / 로블록스 모듈
Get-Process | ForEach-Object {
    $n = $_.ProcessName; $t = $_.MainWindowTitle
    if ($n -match $ExecDistinct -or $n -match $ExecExact -or $t -match $ExecDistinct) { Add-Sys '실행중 의심 프로세스' "$n PID $($_.Id) '$t' $($_.Path)" 'HIGH' }
    elseif ($_.Path -and $_.Path -match $HotDirs) { $s = Get-AuthenticodeSignature -LiteralPath $_.Path
        if ($s.Status -ne 'Valid') { Add-Sys '실행중 비서명 프로세스(비정상 위치)' "$n PID $($_.Id) $($_.Path)" 'MEDIUM' } }
}
$gp = Get-Process -Name $Game
if (-not $gp) { Add-Sys '게임 모듈 검사' "'$Game' 실행중 아님 - 로블록스를 켠 상태로 검사하면 주입 모듈까지 확인" 'INFO' }
foreach ($p in $gp) {
    $mods = $null; try { $mods = $p.Modules } catch {}
    if (-not $mods) { Add-Sys '게임 모듈 검사' "PID $($p.Id) 모듈 조회 불가(Hyperion 보호/권한)" 'INFO'; continue }
    foreach ($m in $mods) {
        if ($m.FileName -match '\\Windows\\(System32|SysWOW64|WinSxS)\\') { continue }
        $s = Get-AuthenticodeSignature -LiteralPath $m.FileName
        if ($s.Status -ne 'Valid' -and $m.FileName -notmatch '\\Roblox\\Versions\\') { Add-Sys '로블록스에 로드된 비서명 모듈' "$($m.FileName) [$($s.Status)]" 'HIGH' }
        elseif ($m.FileName -match $SusPath) { Add-Sys '로블록스에 로드된 비정상 위치 모듈' $m.FileName 'HIGH' }
    }
}

# 3-5 최근 항목 / 다운로드 / 휴지통
Get-ChildItem "$env:APPDATA\Microsoft\Windows\Recent" -Filter *.lnk | ForEach-Object {
    $b = $_.BaseName -replace '\.(exe|dll|lua|luau|zip|rar|7z|txt)$',''
    if ($b -match $ExecDistinct -or $b -match $ExecExact) { Add-Sys '최근 항목(LNK)에 익스큐터 이름' "$($_.Name)  $($_.LastWriteTime)" 'HIGH' } }
Get-ChildItem "$env:USERPROFILE\Downloads" -Force | Where-Object { $_.BaseName -match $ExecDistinct -or $_.BaseName -match $ExecExact } | ForEach-Object { Add-Sys '다운로드 폴더 항목' "$($_.FullName)  $($_.LastWriteTime)" 'HIGH' }
foreach ($d in ($drives | Where-Object { $_.DriveType -eq 'Fixed' })) {
    Get-ChildItem "$($d.Name)`$Recycle.Bin" -Force -Recurse -Filter '$I*' | ForEach-Object {
        $b = Read-Shared $_.FullName 4096; if (-not $b -or $b.Length -lt 30) { return }
        $ver = [BitConverter]::ToInt64($b,0)
        $orig = if ($ver -eq 2) { $l = [BitConverter]::ToInt32($b,24); [Text.Encoding]::Unicode.GetString($b,28,[Math]::Min($l*2,$b.Length-28)) } else { [Text.Encoding]::Unicode.GetString($b,24,$b.Length-24) }
        $orig = $orig.TrimEnd([char]0); $leaf = Split-Path $orig -Leaf
        if ($leaf -match $ExecDistinct -or $leaf -match $ExecExact -or ($leaf -match '\.(exe|dll)$' -and $orig -match $SusPath)) {
            $sv = if ($leaf -match $ExecDistinct -or $leaf -match $ExecExact) { 'HIGH' } else { 'LOW' }
            Add-Sys '휴지통에서 삭제된 항목' "$orig  삭제 $($_.LastWriteTime)" $sv } }
}

# 3-6 브라우저 기록 (옵션으로 생략 가능)
if (-not $SkipBrowser) {
    $hist = @()
    $hist += Get-ChildItem "$env:LOCALAPPDATA\Google\Chrome\User Data\*\History" | ForEach-Object { @{B='Chrome';P=$_.FullName} }
    $hist += Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Edge\User Data\*\History" | ForEach-Object { @{B='Edge';P=$_.FullName} }
    $hist += Get-ChildItem "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\*\History" | ForEach-Object { @{B='Brave';P=$_.FullName} }
    $hist += Get-ChildItem "$env:APPDATA\Mozilla\Firefox\Profiles\*\places.sqlite" | ForEach-Object { @{B='Firefox';P=$_.FullName} }
    $rxB = [regex]::new($BrowserPat, [Text.RegularExpressions.RegexOptions]'IgnoreCase,Compiled,CultureInvariant')
    foreach ($h in $hist) {
        $b = Read-Shared $h.P 60MB; if (-not $b) { continue }
        $t = [Text.Encoding]::GetEncoding(28591).GetString($b); $seen = @{}
        foreach ($mm in $rxB.Matches($t)) {
            if ($seen.Count -ge 8) { break }
            $s = [Math]::Max(0, $mm.Index - 40); $ctx = $t.Substring($s, [Math]::Min(100, $t.Length - $s)) -replace '[^\x20-\x7e]','.'
            if (-not $seen.ContainsKey($mm.Value.ToLower())) { $seen[$mm.Value.ToLower()] = 1; Add-Sys "브라우저 기록($($h.B))" $ctx 'MEDIUM' }
        }
    }
}

# 3-7 Defender
$mp = Get-MpPreference
foreach ($p in $mp.ExclusionPath) { Add-Sys 'Defender 제외 경로' $p 'HIGH' }
foreach ($p in $mp.ExclusionProcess) { Add-Sys 'Defender 제외 프로세스' $p 'HIGH' }
if ($mp.DisableRealtimeMonitoring) { Add-Sys 'Defender' '실시간 보호 꺼짐' 'HIGH' }
Get-MpThreatDetection | ForEach-Object { Add-Sys 'Defender 탐지 이력' "$($_.InitialDetectionTime)  $($_.Resources -join ';')" 'MEDIUM' }

# 3-8 드라이버 / 서비스
Get-CimInstance Win32_SystemDriver | Where-Object { $_.State -eq 'Running' -and $_.PathName } | ForEach-Object {
    $p = ($_.PathName -replace '^\\\?\?\\','' -replace '^"|"$','' -replace '^\\SystemRoot', $env:SystemRoot)
    if ($p -match $VulnDrivers) { Add-Sys '악용 알려진 드라이버' "$($_.Name) $p" 'HIGH' }
    elseif ($p -match $SusPath) { Add-Sys '사용자 폴더의 드라이버' $p 'HIGH' }
    elseif ($p -notmatch '\\Windows\\System32\\drivers\\|\\Windows\\system32\\') { $s = Get-AuthenticodeSignature -LiteralPath $p; if ($s -and $s.Status -ne 'Valid') { Add-Sys '서명 비정상 드라이버' "$($_.Name) $p [$($s.Status)]" 'HIGH' } }
}
Get-WinEvent -FilterHashtable @{LogName='System'; Id=7045; StartTime=(Get-Date).AddDays(-$Days)} -MaxEvents 200 | ForEach-Object {
    $x = [xml]$_.ToXml(); $d = @{}; $x.Event.EventData.Data | ForEach-Object { $d[$_.Name] = $_.'#text' }
    $sev = if ($d.ImagePath -match $SusPath -or $d.ImagePath -match '\.sys') { 'MEDIUM' } else { 'INFO' }
    Add-Sys '새로 설치된 서비스' "$($_.TimeCreated) $($d.ServiceName) -> $($d.ImagePath)" $sev }

# 3-9 흔적 지우기
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=1102} -MaxEvents 5 | ForEach-Object { Add-Sys '보안 로그 삭제됨(1102)' "$($_.TimeCreated)" 'HIGH' }
Get-WinEvent -FilterHashtable @{LogName='System'; Id=104}  -MaxEvents 5 | ForEach-Object { Add-Sys '시스템 로그 삭제됨(104)' "$($_.TimeCreated)" 'HIGH' }
Get-WinEvent -FilterHashtable @{LogName='System'; Id=3079} -MaxEvents 5 | ForEach-Object { Add-Sys 'USN 저널 삭제(3079)' "$($_.TimeCreated)" 'HIGH' }
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4616; StartTime=(Get-Date).AddDays(-$Days)} -MaxEvents 20 | ForEach-Object { Add-Sys '시스템 시간 변경(4616)' "$($_.TimeCreated)" 'MEDIUM' }
$pf = "$env:SystemRoot\Prefetch"
if (Test-Path $pf) {
    $pfs = Get-ChildItem $pf -Filter *.pf
    if (-not $pfs) { Add-Sys '프리패치' '비어있음/비활성 (삭제 의심)' 'MEDIUM' }
    foreach ($f in $pfs) { $n = ($f.Name -replace '-[0-9A-F]{8}\.pf$','' -replace '\.(EXE|DLL)$','')
        if ($n -match $ExecDistinct -or $n -match $ExecExact) { Add-Sys '프리패치 익스큐터 실행기록' "$($f.Name)  최종실행 $($f.LastWriteTime)" 'HIGH' } }
}

# 3-10 BAM / MUICache / UserAssist
Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\bam\State\UserSettings' | ForEach-Object {
    foreach ($v in (Get-Item $_.PSPath).GetValueNames()) { if ($v -match '\\Device\\') {
        $bn = (Split-Path $v -Leaf) -replace '\.(exe|dll)$',''
        if ($bn -match $ExecDistinct -or $bn -match $ExecExact) { Add-Sys 'BAM 익스큐터 실행기록' $v 'HIGH' } } } }
$mui = 'HKCU:\SOFTWARE\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache'
if (Test-Path $mui) { (Get-Item $mui).GetValueNames() | Where-Object { (Split-Path $_ -Leaf) -match $ExecDistinct } | ForEach-Object { Add-Sys 'MUICache 익스큐터' $_ 'HIGH' } }
# UserAssist는 ROT13 - 이름도 ROT13으로 변환해서 비교 (빠름)
function Rot13($s) { $sb = New-Object Text.StringBuilder; foreach ($c in $s.ToCharArray()) { if ($c -ge 'a' -and $c -le 'z') { [void]$sb.Append([char]((([int]$c - 97 + 13) % 26) + 97)) } elseif ($c -ge 'A' -and $c -le 'Z') { [void]$sb.Append([char]((([int]$c - 65 + 13) % 26) + 65)) } else { [void]$sb.Append($c) } }; $sb.ToString() }
Get-ChildItem 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\UserAssist' -Recurse | ForEach-Object {
    foreach ($v in (Get-Item $_.PSPath).GetValueNames()) { if ($v.Length -lt 400) { $dec = Rot13 $v; if ((Split-Path $dec -Leaf) -match $ExecDistinct) { Add-Sys 'UserAssist 익스큐터' $dec 'HIGH' } } } }
foreach ($rk in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run','HKLM:\Software\Microsoft\Windows\CurrentVersion\Run') {
    $k = Get-Item $rk; foreach ($v in $k.GetValueNames()) { $val = "$($k.GetValue($v))"
        if ($val -match $SusPath -and $val -match 'java|powershell|wscript|cscript|mshta|cmd') { Add-Sys '시작프로그램 의심(스크립트/자바)' "$v = $val" 'MEDIUM' } } }

# 3-11 USN (옵션)
if ($Usn) {
    Stamp "USN 저널 조회 (-Usn 사용 시 오래 걸림)"
    foreach ($d in ($drives | Where-Object { $_.DriveType -eq 'Fixed' })) {
        fsutil usn readjournal $d.Name.TrimEnd('\') csv 2>$null | Select-String -Pattern 'FILE_DELETE|RENAME_OLD_NAME' | ForEach-Object {
            $ln = $_.Line; $fnm = (($ln -split ',')[1]) -replace '"',''
            if ($fnm -match $ExecDistinct -or ($fnm -replace '\.(exe|dll|lua|luau)$','') -match $ExecExact) { Add-Sys 'USN 삭제/이름변경' "$($d.Name) $ln" 'HIGH' } } }
}

# ═══════════ 4. 결과 ═══════════
Stamp "4/4 결과 저장"
$results | Export-Csv (Join-Path $OutDir 'suspicious_files.csv') -NoTypeInformation -Encoding UTF8
$sys | Sort-Object @{e={switch($_.Severity){'HIGH'{0}'MEDIUM'{1}'LOW'{2}default{3}}}} | Export-Csv (Join-Path $OutDir 'system_findings.csv') -NoTypeInformation -Encoding UTF8
$crit = @($results | Where-Object Level -eq 'CRITICAL'); $high = @($results | Where-Object Level -eq 'HIGH'); $med = @($results | Where-Object Level -eq 'MEDIUM')
$sh = @($sys | Where-Object Severity -eq 'HIGH')
$verdict = if ($crit.Count -or $sh.Count -ge 3 -or $high.Count -ge 3) { '의심 높음 - 아래 항목 직접 확인 필요' } elseif ($high.Count -or $sh.Count -or $med.Count) { '의심 항목 있음 - 확인 필요' } else { '뚜렷한 흔적 없음 (커널급 은닉/외부 장비는 이 스크립트로 못 잡음)' }

$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine("RobloxSS 결과 $(Get-Date)  PC: $env:COMPUTERNAME  사용자: $env:USERNAME  소요 $([int]((Get-Date)-$T0).TotalSeconds)초")
[void]$sb.AppendLine("판정: $verdict")
[void]$sb.AppendLine("파일 CRITICAL $($crit.Count) / HIGH $($high.Count) / MEDIUM $($med.Count) · 시스템 흔적 HIGH $($sh.Count)")
[void]$sb.AppendLine("검사 범위: exe/dll $total개 중 후보 $($sel.Count)개 심층분석" + $(if ($Full) { ' (-Full)' } else { ' (빠른 모드: Program Files/Windows 제외, -Full로 전수)' }))
[void]$sb.AppendLine("`n--- 상위 50 의심 파일 ---")
$results | Select-Object -First 50 | ForEach-Object { [void]$sb.AppendLine(("[{0}] {1} {2}`n     {3} | {4} | 수정 {5}`n     {6}" -f $_.Score,$_.Level,$_.Path,$_.Signature,$_.Signer,$_.Modified,$_.Reasons)) }
[void]$sb.AppendLine("`n--- 시스템 흔적 (HIGH/MEDIUM) ---")
$sys | Where-Object { $_.Severity -in 'HIGH','MEDIUM' } | ForEach-Object { [void]$sb.AppendLine("[$($_.Severity)] $($_.Category): $($_.Detail)") }
$sb.ToString() | Set-Content (Join-Path $OutDir 'report.txt') -Encoding UTF8

Write-Host "`n================ 요약 ================" -ForegroundColor White
Write-Host " 판정: $verdict" -ForegroundColor $(if ($crit.Count -or $sh.Count -ge 3) {'Red'} elseif ($high.Count -or $sh.Count) {'Yellow'} else {'Green'})
Write-Host (" 파일  CRITICAL {0} / HIGH {1} / MEDIUM {2}" -f $crit.Count,$high.Count,$med.Count)
Write-Host (" 흔적  HIGH {0} / MEDIUM {1}" -f $sh.Count, @($sys | Where-Object Severity -eq 'MEDIUM').Count)
Write-Host "`n--- 상위 20개 의심 파일 ---"
$results | Select-Object -First 20 | ForEach-Object {
    $c = switch ($_.Level) { 'CRITICAL' {'Red'} 'HIGH' {'Magenta'} 'MEDIUM' {'Yellow'} default {'Gray'} }
    Write-Host ("[{0,3}] {1,-8} {2}" -f $_.Score,$_.Level,$_.Path) -ForegroundColor $c
    Write-Host ("        {0} | {1} {2}" -f $_.Signature,$_.Signer,$_.Reasons) -ForegroundColor DarkGray }
Write-Host "`n--- 시스템/로블록스 흔적 (HIGH/MEDIUM) ---"
$sys | Where-Object { $_.Severity -in 'HIGH','MEDIUM' } | Select-Object -First 60 | ForEach-Object {
    Write-Host ("[{0}] {1}: {2}" -f $_.Severity,$_.Category,$_.Detail) -ForegroundColor $(if ($_.Severity -eq 'HIGH') {'Magenta'} else {'Yellow'}) }
Stamp "끝. 결과 폴더: $OutDir"
if (-not $NoOpen) { Start-Process explorer.exe $OutDir }
