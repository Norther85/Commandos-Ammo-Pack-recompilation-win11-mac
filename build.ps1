<#
.SYNOPSIS
  Commandos Ammo Pack - static recompilation, start to finish, on Windows 10/11.

.DESCRIPTION
  Behind Enemy Lines (bel) and Beyond the Call of Duty (btcod), both or either.

  1. Checks what the build needs and says how to get anything missing
     (-InstallMissing gets it with winget and pip).
  2. Finds your games: -GameDir, else what an earlier run used, else an unpacked
     copy in extract\, else the GOG installers in cd\ (unpacked with
     innoextract, never run), else the GOG installs.
  3. Recompiles each game's exe to C and builds its 32-bit host:
     rebase -> catalog -> lift -> build. A stage whose inputs have not changed
     since its last run is skipped (-Force redoes all).
  4. Checks the new programs: each maps its game and binds every import.
  5. Puts shortcuts on the desktop and in the Start menu. -Restore removes them.

  Your GOG installs are not changed. Nothing of the games is downloaded or
  uploaded: the C is made from your copy and stays on this machine.

.EXAMPLE
  .\build.ps1 -CheckOnly
.EXAMPLE
  .\build.ps1                                   # find the games, build, shortcuts
.EXAMPLE
  .\build.ps1 -Game bel                         # one game only
.EXAMPLE
  .\build.ps1 -GameDir "C:\GOG Games\Commandos Behind Enemy Lines"
.EXAMPLE
  .\build.ps1 -Restore                          # remove the shortcuts
#>
[CmdletBinding()]
param(
    [string]$GameDir,             # a folder with one of the games; which one is recognised
    [string[]]$Game,              # bel, btcod, or bel,btcod; default: every one that is found
    [string]$Language = 'en-US',  # what to unpack from the installers: en-US, de-DE, es-ES, fr-FR, it-IT
    [switch]$CheckOnly,           # the requirements, nothing else
    [switch]$InstallMissing,      # winget/pip what is missing
    [switch]$NoInstall,           # build, no shortcuts
    [switch]$Restore,             # remove the shortcuts
    [switch]$Force,               # redo every stage
    [ValidateSet('RelWithDebInfo', 'Release', 'Debug')]
    [string]$BuildType = 'RelWithDebInfo'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Proj = Join-Path $Root 'commandos-recomp'

# One entry a game; the folders are the ones tools\games.py uses. Exe is told by
# its hash: GOG's releases, the ones this is tested with.
$Games = [ordered]@{
    bel   = @{ Name = 'Behind Enemy Lines';      Exe = 'Comandos.exe'; Data = 'WARGAME.DIR'; Host = 'commandos.exe'
               GogId = '1207662193'; Setup = 'setup_commandos_-_behind_enemy_lines_*.exe'
               Sha = '349fab97a81f0e1403adaac410d38a08b0bb92f8399405715e6e0c640a2d0dd7' }
    btcod = @{ Name = 'Beyond the Call of Duty'; Exe = 'coman_mp.exe'; Data = 'WAR_MP.DIR';  Host = 'commandos_mp.exe'
               GogId = '1207662203'; Setup = 'setup_commandos_-_beyond_the_call_of_duty_*.exe'
               Sha = '513df4d9d5e165fd57d295d3c137bacbb00fc344eca472ba4ef627c89b776367' }
}

# ---------------------------------------------------------------- output ----
function Step($t)  { Write-Host ''; Write-Host "== $t" -ForegroundColor Cyan }
function Ok($t)    { Write-Host "  [ ok ] $t" -ForegroundColor Green }
function Warn($t)  { Write-Host "  [warn] $t" -ForegroundColor Yellow }
function Bad($t)   { Write-Host "  [MISS] $t" -ForegroundColor Red }
function Info($t)  { Write-Host "         $t" -ForegroundColor DarkGray }
function Die($t)   { Write-Host ''; Write-Host "error: $t" -ForegroundColor Red; exit 1 }

function Sha256($path) { (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLower() }

# ------------------------------------------------------ the game folders ----
# 'bel' or 'btcod' for a folder that holds a known release, else $null.
function Get-GameId($d) {
    if (-not $d) { return $null }
    foreach ($g in $Games.Keys) {
        $exe = Join-Path $d $Games[$g].Exe
        if ((Test-Path -LiteralPath $exe) -and (Test-Path -LiteralPath (Join-Path $d $Games[$g].Data)) -and
            (Sha256 $exe) -eq $Games[$g].Sha) { return $g }
    }
    return $null
}

function Find-GogGame($id) {
    foreach ($k in @("HKLM:\SOFTWARE\WOW6432Node\GOG.com\Games\$id", "HKLM:\SOFTWARE\GOG.com\Games\$id")) {
        try { $p = (Get-ItemProperty -LiteralPath $k -ErrorAction Stop).path; if ($p -and (Test-Path -LiteralPath $p)) { return $p } } catch {}
    }
    return $null
}

# What each game is built from: @{ bel = @{ Dir = ... } or @{ Installer = ... } }
function Resolve-Games {
    $found = [ordered]@{}
    if ($GameDir) {
        $d = Resolve-Path -LiteralPath $GameDir -ErrorAction SilentlyContinue
        if (-not $d) { Die "$GameDir does not exist" }
        $g = Get-GameId $d.Path
        if (-not $g) { Die "$GameDir is not a release this project knows (GOG's Behind Enemy Lines or Beyond the Call of Duty)" }
        $found[$g] = @{ Dir = $d.Path }
    }
    foreach ($g in $Games.Keys) {
        if ($found.Contains($g) -or ($Game -and $Game -notcontains $g)) { continue }
        $link = Join-Path $Proj "$g\game"
        $unpacked = Join-Path $Root "extract\$g"
        if ((Get-GameId $link) -eq $g)     { $found[$g] = @{ Dir = $link }; continue }
        if ((Get-GameId $unpacked) -eq $g) { $found[$g] = @{ Dir = $unpacked }; continue }
        $inst = @(Get-ChildItem -LiteralPath (Join-Path $Root 'cd') -Filter $Games[$g].Setup -ErrorAction SilentlyContinue)
        if ($inst.Count) { $found[$g] = @{ Installer = $inst[0].FullName }; continue }
        $gog = Find-GogGame $Games[$g].GogId
        if ((Get-GameId $gog) -eq $g) { $found[$g] = @{ Dir = $gog } }
    }
    if ($Game) { foreach ($g in @($found.Keys)) { if ($Game -notcontains $g) { $found.Remove($g) } } }
    return $found
}

# commandos-recomp\<game>\game is a junction to the game's folder: the tools and
# the program find the game there.
function Set-GameLink($g, $dir) {
    $link = Join-Path $Proj "$g\game"
    if ($dir -eq $link) { return }
    $item = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
    if ($item) {
        if (-not ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { Die "$link is a real folder, not a link; move it away first" }
        [IO.Directory]::Delete($link)            # the link only, never what it points to
    }
    New-Item -ItemType Junction -Path $link -Target $dir | Out-Null
}

# ------------------------------------------------------------ the tools ----
$script:Py = $null
$script:VS = $null
$script:Missing = @()

# A native program, its stderr not an error: Windows PowerShell 5.1 turns
# stderr output into a terminating error under -ErrorAction Stop.
function Invoke-Quiet([scriptblock]$cmd) {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & $cmd 2>$null } finally { $ErrorActionPreference = $old }
}

function Find-Python {
    foreach ($c in @(@('py', '-3'), @('python'), @('python3'))) {
        $exe = Get-Command $c[0] -ErrorAction SilentlyContinue
        if (-not $exe) { continue }
        # the Microsoft Store's python.exe stub prints nothing useful
        if ($exe.Source -like '*\WindowsApps\python*') { continue }
        $pre = @($c | Select-Object -Skip 1)
        # no quotes inside: 5.1 drops them on the way to a native program
        $v = Invoke-Quiet { & $exe.Source @pre -c 'import sys;print(sys.version.split()[0])' }
        if ($LASTEXITCODE -eq 0 -and $v) {
            return @{ Exe = $exe.Source; Args = $pre; Version = [version](($v | Select-Object -First 1).Trim() -replace '[^0-9.].*$', '') }
        }
    }
    return $null
}

function Invoke-Py {
    param([Parameter(ValueFromRemainingArguments = $true)] $Rest)
    & $script:Py.Exe @($script:Py.Args + $Rest)
}

function Find-VS {
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path -LiteralPath $vswhere)) { return $null }
    $p = Invoke-Quiet { & $vswhere -latest -products * -version '[16.0,)' `
           -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath }
    if ($p) {
        $ver = Invoke-Quiet { & $vswhere -latest -products * -version '[16.0,)' `
                 -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property catalog_productDisplayVersion }
        return @{ Path = @($p)[0]; Version = @($ver)[0] }
    }
    return $null
}

function Need($what, $fix, $winget) {
    Bad $what
    Info "fix: $fix"
    $script:Missing += @{ What = $what; Winget = $winget }
}

function Test-Requirements($found) {
    Step 'Requirements'
    $script:Missing = @()

    # Windows 10/11, 64-bit
    $os = [Environment]::OSVersion.Version
    $caption = (Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue).Caption
    if ($os.Major -ge 10 -and [Environment]::Is64BitOperatingSystem) { Ok "$caption ($os), 64-bit" }
    else { Need "Windows 10 or 11, 64-bit (found $os)" 'this build runs on 64-bit Windows 10/11 only' $null }

    # disk: 1.5 GB for each game's build, 0.5 GB for each installer to unpack
    $want = 1.5 * [math]::Max(1, $found.Count) + 0.5 * @($found.Values | Where-Object { $_.ContainsKey('Installer') }).Count
    $drive = (Get-Item -LiteralPath $Root).PSDrive
    $free = [math]::Round($drive.Free / 1GB, 1)
    if ($free -ge $want) { Ok "$free GB free on $($drive.Name): ($want GB needed)" }
    else { Need "$want GB free on $($drive.Name): (have $free GB)" 'free some space' $null }

    # Python 3.10+ with pefile and capstone
    $script:Py = Find-Python
    if (-not $script:Py) {
        Need 'Python 3.10+' 'winget install Python.Python.3.12  (then open a new terminal)' 'Python.Python.3.12'
    } elseif ($script:Py.Version -lt [version]'3.10') {
        Need "Python 3.10+ (found $($script:Py.Version))" 'winget install Python.Python.3.12' 'Python.Python.3.12'
    } else {
        Ok "Python $($script:Py.Version) ($($script:Py.Exe))"
        foreach ($mod in @('pefile', 'capstone')) {
            Invoke-Quiet { Invoke-Py -c "import $mod" } | Out-Null
            if ($LASTEXITCODE -eq 0) { Ok "Python module $mod" }
            else { Need "Python module $mod" "$($script:Py.Exe) $($script:Py.Args -join ' ') -m pip install --user pefile capstone" "pip:$mod" }
        }
    }

    # Visual Studio 2019/2022 (or Build Tools) with the C++ x86/x64 tools, CMake, Ninja
    $script:VS = Find-VS
    if (-not $script:VS) {
        Need 'Visual Studio 2022 (or its Build Tools) with "Desktop development with C++"' `
             'winget install Microsoft.VisualStudio.2022.BuildTools --override "--passive --wait --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"' `
             'vs'
    } else {
        Ok "Visual Studio $($script:VS.Version) C++ tools ($($script:VS.Path))"
        $cm = Join-Path $script:VS.Path 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
        $nj = Join-Path $script:VS.Path 'Common7\IDE\CommonExtensions\Microsoft\CMake\Ninja\ninja.exe'
        if ((Test-Path $cm) -or (Get-Command cmake -ErrorAction SilentlyContinue)) { Ok 'CMake' }
        else { Need 'CMake 3.20+' 'add the "C++ CMake tools for Windows" component, or: winget install Kitware.CMake' 'Kitware.CMake' }
        if ((Test-Path $nj) -or (Get-Command ninja -ErrorAction SilentlyContinue)) { Ok 'Ninja' }
        else { Need 'Ninja' 'add the "C++ CMake tools for Windows" component, or: winget install Ninja-build.Ninja' 'Ninja-build.Ninja' }
    }

    # the games, one at least
    $unpack = $false
    foreach ($g in $Games.Keys) {
        $n = $Games[$g].Name
        if (-not $found.Contains($g)) {
            if ($Game -contains $g) { Need $n "put its GOG installer in cd\ (every file of it), or pass -GameDir" $null }
            elseif (-not $Game) { Info "${n}: not found, left out" }
            continue
        }
        $f = $found[$g]
        if ($f.ContainsKey('Dir')) { Ok "$n, GOG 1.1 ($($f.Dir))" }
        else { $unpack = $true; Ok "${n}: GOG installer ($(Split-Path -Leaf $f.Installer)), will be unpacked" }
    }
    if (-not $found.Count -and -not $Game) {
        Need 'a game: nothing in cd\ or extract\, and no known GOG install' `
             'put the GOG installers (setup_commandos_*.exe, with any -1.bin) in cd\, or pass -GameDir "<the game''s folder>"' $null
    }
    if ($unpack) {
        if (Get-Command innoextract -ErrorAction SilentlyContinue) { Ok 'innoextract' }
        else { Need 'innoextract, to unpack the GOG installers' 'winget install dscharrer.innoextract' 'dscharrer.innoextract' }
    }

    Write-Host ''
    if ($script:Missing.Count) {
        Write-Host "  $($script:Missing.Count) requirement(s) missing." -ForegroundColor Red
        return $false
    }
    Write-Host '  everything needed is here.' -ForegroundColor Green
    return $true
}

function Install-Missing {
    Step 'Installing what is missing'
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    foreach ($m in $script:Missing) {
        $id = $m.Winget
        if (-not $id) { Warn "cannot install by itself: $($m.What)"; continue }
        if ($id -like 'pip:*') {
            Info "pip install $($id.Substring(4))"
            Invoke-Py -m pip install --user $id.Substring(4) | Out-Host
        } elseif (-not $winget) {
            Warn "winget is not available; install by hand: $($m.What)"
        } elseif ($id -eq 'vs') {
            Info 'Visual Studio 2022 Build Tools with the C++ workload (several GB, takes a while)'
            winget install --id Microsoft.VisualStudio.2022.BuildTools -e --accept-package-agreements --accept-source-agreements `
                --override '--passive --wait --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended' | Out-Host
        } else {
            Info "winget install $id"
            winget install --id $id -e --accept-package-agreements --accept-source-agreements | Out-Host
        }
    }
    # a fresh PATH for what winget just added
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

# ------------------------------------------------------------ the stages ----
# A stage is skipped when a stamp file holds the same key as now: the hashes
# of its inputs. The keys chain (each stage's key includes the one before),
# so a new game or a new toolkit redoes everything after it.
function Get-TreeKey($paths) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($p in $paths) {
        if (Test-Path -LiteralPath $p -PathType Container) {
            Get-ChildItem -LiteralPath $p -Recurse -File |
                Where-Object { $_.Extension -match '^\.(py|c|h|cmake|json|txt|cmd|rc)$' -and $_.FullName -notmatch '\\__pycache__\\' } |
                Sort-Object FullName | ForEach-Object { [void]$sb.Append($_.Name).Append((Sha256 $_.FullName)) }
        } elseif (Test-Path -LiteralPath $p) {
            [void]$sb.Append((Split-Path -Leaf $p)).Append((Sha256 $p))
        }
    }
    $bytes = [Text.Encoding]::UTF8.GetBytes($sb.ToString())
    $sha = [Security.Cryptography.SHA256]::Create()
    return ([BitConverter]::ToString($sha.ComputeHash($bytes)) -replace '-', '').ToLower()
}

function Invoke-Logged($log, [scriptblock]$cmd) {
    # Python and MSVC write progress to stderr: both streams go to the log,
    # and the exit code is the tool's, not PowerShell's.
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & $cmd *>&1 | ForEach-Object { "$_" } | Out-File -LiteralPath $log -Encoding utf8 }
    finally { $ErrorActionPreference = $old }
}

# A stage for several games at once. Each job is @{ Game; Stamp; Key; Outputs;
# Args }: Args is a Python command line, run in commandos-recomp with
# COMMANDOS_GAME set. The recompiler is single-threaded, so the games run side by side.
function Test-Stage($job) {
    foreach ($o in $job.Outputs) { if (-not (Test-Path -LiteralPath $o)) { return $false } }
    return (-not $Force) -and (Test-Path -LiteralPath $job.Stamp) -and ((Get-Content -Raw -LiteralPath $job.Stamp).Trim() -eq $job.Key)
}

function Complete-Stage($name, $job, $log, $code, $seconds) {
    if ($code -ne 0) {
        Get-Content -LiteralPath $log -Tail 25 -ErrorAction SilentlyContinue | ForEach-Object { Info $_ }
        Die "$name failed (exit $code); the whole log is $log"
    }
    foreach ($o in $job.Outputs) { if (-not (Test-Path -LiteralPath $o)) { Die "$name made no $o; see $log" } }
    Set-Content -LiteralPath $job.Stamp -Value $job.Key -Encoding ASCII
    Ok ("$name : done in {0:n0} s" -f $seconds)
}

function Invoke-PyStage($stage, $jobs) {
    $running = @()
    foreach ($j in $jobs) {
        $name = "$($j.Game) $stage"
        if (Test-Stage $j) { Ok "$name : up to date, skipped"; continue }
        $log = Join-Path $Proj "$($j.Game)\work\logs\$stage.log"
        Info "$name ... (log: $log)"
        Remove-Item -LiteralPath $j.Stamp -ErrorAction SilentlyContinue
        $env:COMMANDOS_GAME = $j.Game
        $p = Start-Process -FilePath $script:Py.Exe -ArgumentList @($script:Py.Args + $j.Args) -WorkingDirectory $Proj `
                -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError "$log.err"
        [void]$p.Handle                       # or 5.1 loses the exit code
        $running += @{ Name = $name; Job = $j; Log = $log; Proc = $p; Clock = [Diagnostics.Stopwatch]::StartNew() }
    }
    $env:COMMANDOS_GAME = $null
    foreach ($r in $running) {
        $r.Proc.WaitForExit()
        Get-Content -LiteralPath "$($r.Log).err" | Add-Content -LiteralPath $r.Log
        Remove-Item -LiteralPath "$($r.Log).err"
    }
    foreach ($r in $running) { Complete-Stage $r.Name $r.Job $r.Log $r.Proc.ExitCode ($r.Proc.ExitTime - $r.Proc.StartTime).TotalSeconds }
}

function Build-All($which) {
    Step 'Recompiling'
    $env:PCRECOMP = Join-Path $Root 'pcrecomp'
    $tools = Join-Path $Proj 'tools'
    $toolkit = Get-TreeKey @((Join-Path $Root 'pcrecomp\tools'))
    $table = Get-TreeKey @((Join-Path $tools 'games.py'))
    $jobs = @{ rebase = @(); catalog = @(); lift = @(); resources = @() }
    $kLift = @{}
    foreach ($g in $which) {
        $work = Join-Path $Proj "$g\work"
        New-Item -ItemType Directory -Force (Join-Path $work 'logs') | Out-Null
        $exe = $Games[$g].Exe
        $kRebase  = (Get-TreeKey @((Join-Path $Proj "$g\game\$exe"), (Join-Path $tools 'rebase.py'))) + $table
        $kRes     = $kRebase + (Get-TreeKey @((Join-Path $tools 'resources.py')))
        $kCatalog = $kRebase + (Get-TreeKey @((Join-Path $tools 'catalog.py'))) + $toolkit
        $kLift[$g] = $kCatalog + (Get-TreeKey @((Join-Path $Proj 'run_lift.py'), (Join-Path $Proj 'extra-entries.json')))
        $jobs.rebase    += @{ Game = $g; Args = @('tools\rebase.py'); Key = $kRebase; Stamp = "$work\rebase.stamp"; Outputs = @("$work\rebased\$exe") }
        $jobs.resources += @{ Game = $g; Args = @('tools\resources.py'); Key = $kRes; Stamp = "$work\resources.stamp"; Outputs = @("$work\game.rc") }
        $jobs.catalog   += @{ Game = $g; Args = @('tools\catalog.py', '--force'); Key = $kCatalog; Stamp = "$work\catalog.stamp"; Outputs = @("$work\$exe.functions.json") }
        $jobs.lift      += @{ Game = $g; Args = @('run_lift.py'); Key = $kLift[$g]; Stamp = "$work\lift.stamp"; Outputs = @((Join-Path $Proj "$g\src\recomp\gen\recomp_dispatch.c")) }
    }
    foreach ($s in 'rebase', 'resources', 'catalog', 'lift') { Invoke-PyStage $s $jobs[$s] }
    foreach ($g in $which) {
        $st = (Get-Content -Raw (Join-Path $Proj "$g\work\lift_stats.json") | ConvertFrom-Json).($Games[$g].Exe)
        Info "$($Games[$g].Name): $($st.lifted) functions, $($st.errors) lift errors"
        if ($st.errors) { Die "$($Games[$g].Name): $($st.errors) functions could not be recompiled" }
    }
    Step 'Building'
    foreach ($g in $which) {                  # one after the other: each uses every core
        $work = Join-Path $Proj "$g\work"
        $j = @{ Game = $g; Stamp = "$work\build.stamp"; Outputs = @((Join-Path $Proj "$g\build\$($Games[$g].Host)"))
                Key = $kLift[$g] + (Get-TreeKey @((Join-Path $Proj 'src\runtime'), (Join-Path $Proj 'server\win'), (Join-Path $Proj 'commandos.cmake'), (Join-Path $Proj "$g\CMakeLists.txt"),
                      (Join-Path $Proj 'build.cmd'), "$work\game.rc", (Join-Path $Root 'pcrecomp\runtime'), (Join-Path $Root 'pcrecomp\cmake'))) + $BuildType }
        if (Test-Stage $j) { Ok "$g build : up to date, skipped"; continue }
        $log = "$work\logs\build.log"
        Info "$g build ... (log: $log)"
        $t = [Diagnostics.Stopwatch]::StartNew()
        $env:BUILD_TYPE = $BuildType
        $env:BUILD_DIR = 'build'
        Invoke-Logged $log { cmd /c "`"$(Join-Path $Proj 'build.cmd')`" $g" }
        Complete-Stage "$g build" $j $log $LASTEXITCODE $t.Elapsed.TotalSeconds
    }
}

function Test-Hosts($which) {
    Step 'Checking the new programs'
    foreach ($g in $which) {
        $exe = Join-Path $Proj "$g\build\$($Games[$g].Host)"
        $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        $out = & $exe --dry-run 2>&1 | ForEach-Object { "$_" }
        $code = $LASTEXITCODE
        $ErrorActionPreference = $old
        if ($code -ne 0 -or -not ($out -match 'imports: 0 unresolved')) {
            $out | ForEach-Object { Info $_ }
            Die "$($Games[$g].Host) did not map and bind the game (see above)"
        }
        Ok "$($Games[$g].Host) maps $($Games[$g].Name) and binds every import"
    }
}

# ------------------------------------------------------- install, restore ----
function Get-ShortcutPaths($g) {
    return @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) |
        Where-Object { $_ } | ForEach-Object { Join-Path $_ "Commandos - $($Games[$g].Name) (recompiled).lnk" }
}

# The network server: one for both games, from whichever was built (the Start menu only).
function Get-ServerShortcutPath { return Join-Path ([Environment]::GetFolderPath('Programs')) 'Commandos - network server.lnk' }

function Install-Shortcuts($which) {
    Step 'Shortcuts'
    $shell = New-Object -ComObject WScript.Shell
    foreach ($g in $which) {
        $exe = Join-Path $Proj "$g\build\$($Games[$g].Host)"
        foreach ($p in Get-ShortcutPaths $g) {
            $s = $shell.CreateShortcut($p)
            $s.TargetPath = $exe
            $s.WorkingDirectory = Split-Path -Parent $exe
            $s.IconLocation = "$exe,0"
            $s.Description = "Commandos: $($Games[$g].Name), recompiled"
            $s.Save()
            Ok $p
        }
    }
    $exe = Join-Path $Proj "$(@($which)[0])\build\commandos-server.exe"
    if (Test-Path -LiteralPath $exe) {
        $s = $shell.CreateShortcut((Get-ServerShortcutPath))
        $s.TargetPath = $exe
        $s.WorkingDirectory = Split-Path -Parent $exe
        $s.Description = 'The network server of both Commandos games; asks for the size of the missions'
        $s.Save()
        Ok (Get-ServerShortcutPath)
    }
    Info 'your GOG installs are not changed; .\build.ps1 -Restore removes the shortcuts'
}

function Remove-Shortcuts {
    Step 'Removing the shortcuts'
    $n = 0
    foreach ($g in $Games.Keys) {
        foreach ($p in Get-ShortcutPaths $g) {
            if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p; Ok "removed $p"; $n++ }
        }
    }
    $p = Get-ServerShortcutPath
    if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p; Ok "removed $p"; $n++ }
    if (-not $n) { Ok 'nothing to remove' }
    Info 'saves are in Documents\Pyro Studios'
}

function Expand-Installer($g, $inst) {
    $out = Join-Path $Root "extract\$g"
    Step "Unpacking $(Split-Path -Leaf $inst) ($Language)"
    New-Item -ItemType Directory -Force $out | Out-Null
    $log = Join-Path $Root "extract\innoextract-$g.log"
    Invoke-Logged $log { innoextract -s --gog --language $Language -d $out $inst }
    if ($LASTEXITCODE -ne 0) { Die "innoextract failed; see $log" }
    if ((Get-GameId $out) -ne $g) { Die "$out is not the release of $($Games[$g].Name) this project knows" }
    Ok "unpacked to $out"
    return $out
}

# ------------------------------------------------------------------ main ----
Write-Host 'Commandos Ammo Pack - static recompilation for Windows' -ForegroundColor White

if ($Restore) { Remove-Shortcuts; exit 0 }
$Game = @($Game | Where-Object { $_ } | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLower() })   # -File passes "bel,btcod" as one word
foreach ($g in $Game) { if (-not $Games.Contains($g)) { Die "-Game: bel or btcod, not $g" } }

$sources = Resolve-Games
$ready = Test-Requirements $sources
if (-not $ready -and $InstallMissing) {
    Install-Missing
    $ready = Test-Requirements $sources
}
if ($CheckOnly) { if ($ready) { exit 0 } else { exit 1 } }
if (-not $ready) { Die 'requirements missing (above). -InstallMissing gets what winget and pip can.' }

if (Get-Process -Name commandos, commandos_mp, commandos-server -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($Proj, 'OrdinalIgnoreCase') }) {
    Die 'a recompiled game or its server is running; quit it first'
}
$build = @($Games.Keys | Where-Object { $sources.Contains($_) })
foreach ($g in $build) {
    $f = $sources[$g]
    $dir = if ($f.ContainsKey('Dir')) { $f.Dir } else { Expand-Installer $g $f.Installer }
    Set-GameLink $g $dir
}
Build-All $build
Test-Hosts $build
if ($NoInstall) { Write-Host ''; Ok 'built (no shortcuts: -NoInstall)' } else { Install-Shortcuts $build }
foreach ($g in $build) { Info "play $($Games[$g].Name): double-click $(Join-Path $Proj "$g\build\$($Games[$g].Host)")" }
