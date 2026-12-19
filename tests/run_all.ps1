param(
	[string]$Suite = "all",
	[string]$GodotExe = "C:\DevTools\Godot_v4.8.0-stable\Godot_v4.8-stable_win64_console.exe",
	[switch]$VerboseOutput,
	[switch]$SkipImport
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

$ProjectRoot = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $GodotExe)) {
	Write-Host "[FAIL] Godot executable not found: $GodotExe" -ForegroundColor Red
	exit 1
}

$AllSuites = @(
	"scout",
	"checkpoint",
	"targeting",
	"menagerie",
	"gate_view",
	"feedback_view",
	"perf_bench",
	"balance_sim",
	"combat_sim",
	"settings_i18n_test"
)

$SelectedSuites = @()
if ($Suite -eq "all" -or [string]::IsNullOrWhiteSpace($Suite)) {
	$SelectedSuites = $AllSuites
} else {
	foreach ($part in ($Suite -split ",")) {
		$name = $part.Trim().ToLowerInvariant()
		if ([string]::IsNullOrWhiteSpace($name)) { continue }
		if ($AllSuites -notcontains $name) {
			Write-Host "[FAIL] Unknown suite '$name'. Valid suites: $($AllSuites -join ', '), all" -ForegroundColor Red
			exit 1
		}
		$SelectedSuites += $name
	}
}

$TempBase = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath())
$RunTmpRoot = [System.IO.Path]::GetFullPath((Join-Path $TempBase ("gc_td_tests_" + [guid]::NewGuid().ToString("N"))))
[System.IO.Directory]::CreateDirectory($RunTmpRoot) | Out-Null

$OrigEnv = @{
	APPDATA = $env:APPDATA
	LOCALAPPDATA = $env:LOCALAPPDATA
	XDG_DATA_HOME = $env:XDG_DATA_HOME
	XDG_CONFIG_HOME = $env:XDG_CONFIG_HOME
	XDG_CACHE_HOME = $env:XDG_CACHE_HOME
	GREEN_CIRCLE_SCOUT_TEST = $env:GREEN_CIRCLE_SCOUT_TEST
	GREEN_BOSS_TEST = $env:GREEN_BOSS_TEST
}

function Restore-TestEnv {
	foreach ($k in $OrigEnv.Keys) {
		$val = $OrigEnv[$k]
		if ($null -eq $val) {
			[System.Environment]::SetEnvironmentVariable($k, $null, "Process")
		} else {
			[System.Environment]::SetEnvironmentVariable($k, $val, "Process")
		}
	}
}

function Set-IsolatedProfile {
	param(
		[string]$ProfileDir,
		[hashtable]$ExtraEnv
	)
	Restore-TestEnv
	$appDir = Join-Path $ProfileDir "appdata"
	$localDir = Join-Path $ProfileDir "local"
	$dataDir = Join-Path $ProfileDir "data"
	$cfgDir = Join-Path $ProfileDir "config"
	$cacheDir = Join-Path $ProfileDir "cache"
	foreach ($d in @($appDir, $localDir, $dataDir, $cfgDir, $cacheDir)) {
		[System.IO.Directory]::CreateDirectory($d) | Out-Null
	}
	$env:APPDATA = $appDir
	$env:LOCALAPPDATA = $localDir
	$env:XDG_DATA_HOME = $dataDir
	$env:XDG_CONFIG_HOME = $cfgDir
	$env:XDG_CACHE_HOME = $cacheDir
	if ($null -ne $ExtraEnv) {
		foreach ($k in $ExtraEnv.Keys) {
			[System.Environment]::SetEnvironmentVariable($k, [string]$ExtraEnv[$k], "Process")
		}
	}
}

function Invoke-GodotStep {
	param(
		[string]$StepName,
		[string[]]$GodotArgs,
		[string]$PassRegex,
		[bool]$CheckLeaks = $true
	)
	$sw = [System.Diagnostics.Stopwatch]::StartNew()
	$prevEAP = $ErrorActionPreference
	$ErrorActionPreference = "Continue"
	$rawOutput = & $GodotExe @GodotArgs 2>&1
	$exitCode = $LASTEXITCODE
	$ErrorActionPreference = $prevEAP
	$sw.Stop()

	$lines = @()
	foreach ($item in $rawOutput) {
		$lines += [string]$item
	}
	$joined = $lines -join "`n"

	$errors = @()
	if ($exitCode -ne 0) {
		$errors += "exit_code=$exitCode"
	}
	if (-not [string]::IsNullOrEmpty($PassRegex)) {
		$matchedPass = $false
		foreach ($ln in $lines) {
			if ($ln -match $PassRegex) {
				$matchedPass = $true
				break
			}
		}
		if (-not $matchedPass) {
			$errors += "missing pass pattern '$PassRegex'"
		}
	}
	foreach ($ln in $lines) {
		if ($ln -match 'SCRIPT ERROR|SHADER ERROR|Parse Error:|^\s*ERROR:') {
			$errors += "engine_error: $ln"
			break
		}
	}
	if ($CheckLeaks) {
		foreach ($ln in $lines) {
			if ($ln -match 'ObjectDB instances|Leaked instance|resources still in use') {
				$errors += "leak: $ln"
				break
			}
		}
	}

	$passed = ($errors.Count -eq 0)
	if ($VerboseOutput -or -not $passed) {
		Write-Host "----- [$StepName] output -----" -ForegroundColor DarkGray
		foreach ($ln in $lines) {
			Write-Host $ln
		}
		Write-Host "------------------------------" -ForegroundColor DarkGray
	}

	return [PSCustomObject]@{
		Name = $StepName
		Passed = $passed
		DurationSec = [Math]::Round($sw.Elapsed.TotalSeconds, 2)
		Reason = if ($passed) { "OK" } else { $errors -join "; " }
		Lines = $lines
	}
}

$Results = @()
$AnyFailed = $false

try {
	Write-Host "=== Green Circle TD Test Runner (Windows PowerShell 5.1) ===" -ForegroundColor Cyan
	Write-Host "Project : $ProjectRoot"
	Write-Host "Godot   : $GodotExe"
	Write-Host "Suites  : $($SelectedSuites -join ', ')"
	Write-Host ""

	if (-not $SkipImport) {
		$impProf = Join-Path $RunTmpRoot "_import"
		Set-IsolatedProfile -ProfileDir $impProf -ExtraEnv @{}
		$import = Invoke-GodotStep -StepName "editor-import" -GodotArgs @("--headless", "--path", $ProjectRoot, "--editor", "--quit") -PassRegex "" -CheckLeaks $false
		if (-not $import.Passed) {
			Write-Host ("[FAIL] editor-import: " + $import.Reason) -ForegroundColor Red
			exit 1
		}
	}

	foreach ($s in $SelectedSuites) {
		$prof = Join-Path $RunTmpRoot $s
		$stepResults = @()
		switch ($s) {
			"scout" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{ GREEN_CIRCLE_SCOUT_TEST = "1" }
				$stepResults += (Invoke-GodotStep -StepName "scout" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "600", "res://tests/scout.tscn") -PassRegex ' 0 failures$' -CheckLeaks $false)
			}
			"checkpoint" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{ GREEN_CIRCLE_SCOUT_TEST = "1" }
				$stepResults += (Invoke-GodotStep -StepName "checkpoint:retreat" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "600", "res://tests/checkpoint.tscn", "--", "retreat") -PassRegex '^checkpoint retreat: 0 failures$' -CheckLeaks $true)
				$stepResults += (Invoke-GodotStep -StepName "checkpoint:resume" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "600", "res://tests/checkpoint.tscn", "--", "resume") -PassRegex '^checkpoint resume: 0 failures$' -CheckLeaks $true)
			}
			"targeting" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{ GREEN_CIRCLE_SCOUT_TEST = "1" }
				$stepResults += (Invoke-GodotStep -StepName "targeting" -GodotArgs @("--headless", "--max-fps", "24", "--path", $ProjectRoot, "--quit-after", "15000", "res://tests/targeting.tscn", "--", "short") -PassRegex '^targeting: 0 failures$' -CheckLeaks $true)
			}
			"menagerie" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{ GREEN_BOSS_TEST = "1" }
				$stepResults += (Invoke-GodotStep -StepName "menagerie" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "1200", "res://tests/menagerie.tscn") -PassRegex '^menagerie: .* 0 failures$' -CheckLeaks $false)
			}
			"gate_view" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{ GREEN_CIRCLE_SCOUT_TEST = "1" }
				$stepResults += (Invoke-GodotStep -StepName "gate_view" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "1500", "res://tests/gate_view.tscn") -PassRegex '^gate-view .* 0 failures$' -CheckLeaks $true)
			}
			"feedback_view" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{ GREEN_CIRCLE_SCOUT_TEST = "1" }
				$stepResults += (Invoke-GodotStep -StepName "feedback_view" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "1200", "res://tests/feedback_view.tscn") -PassRegex '^feedback_view: .* 0 failures$' -CheckLeaks $true)
			}
			"perf_bench" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{}
				$r = Invoke-GodotStep -StepName "perf_bench" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "1200", "res://tests/perf_bench.tscn") -PassRegex '^perf_bench: 0 failures$' -CheckLeaks $true
				$stepResults += $r
				foreach ($ln in $r.Lines) {
					if ($ln -match '^(=== PERF_BENCH_RESULT ===|config:|frame_total_ms:|arena_process_ms:|main_process_ms:|combined_cpu_ms:|draw_and_tree_ms:|hud_refresh_ms:|paused_arena_ms:|counts:|entities:)') {
						Write-Host ("  " + $ln) -ForegroundColor Gray
					}
				}
			}
			"balance_sim" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{}
				$r = Invoke-GodotStep -StepName "balance_sim" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "1200", "res://tests/balance_sim.tscn", "--", "--strict-drift") -PassRegex '^balance_sim: .* 0 failures$' -CheckLeaks $true
				$stepResults += $r
				foreach ($ln in $r.Lines) {
					if ($ln -match '^balance_sim (\[|Ch\d|:)') {
						Write-Host ("  " + $ln) -ForegroundColor Gray
					}
				}
			}
			"combat_sim" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{}
				$r = Invoke-GodotStep -StepName "combat_sim" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "1200", "res://tests/combat_sim.tscn") -PassRegex '^combat_sim: .* 0 failures$' -CheckLeaks $true
				$stepResults += $r
				foreach ($ln in $r.Lines) {
					if ($ln -match '^(COMBAT \||combat_sim:)') {
						Write-Host ("  " + $ln) -ForegroundColor Gray
					}
				}
			}
			"settings_i18n_test" {
				Set-IsolatedProfile -ProfileDir $prof -ExtraEnv @{}
				$stepResults += (Invoke-GodotStep -StepName "settings_i18n_test" -GodotArgs @("--headless", "--path", $ProjectRoot, "--quit-after", "300", "res://tests/settings_i18n_test.tscn") -PassRegex '^settings_i18n_test: .* 0 failures$' -CheckLeaks $true)
			}
		}

		foreach ($res in $stepResults) {
			$Results += $res
			$tag = if ($res.Passed) { "[PASS]" } else { "[FAIL]" }
			$color = if ($res.Passed) { "Green" } else { "Red" }
			Write-Host ("{0} {1,-20} ({2,6:N2}s) {3}" -f $tag, $res.Name, $res.DurationSec, $res.Reason) -ForegroundColor $color
			if (-not $res.Passed) {
				$AnyFailed = $true
			}
		}
	}
}
finally {
	Restore-TestEnv
	if ($RunTmpRoot.StartsWith($TempBase, [System.StringComparison]::OrdinalIgnoreCase) -and [System.IO.Directory]::Exists($RunTmpRoot)) {
		[System.IO.Directory]::Delete($RunTmpRoot, $true)
	}
}

Write-Host ""
Write-Host "=== Summary ===" -ForegroundColor Cyan
$passCount = @($Results | Where-Object { $_.Passed }).Count
$failCount = @($Results | Where-Object { -not $_.Passed }).Count
Write-Host ("Passed: {0} / {1} | Failed: {2}" -f $passCount, $Results.Count, $failCount)

if ($AnyFailed -or $failCount -gt 0) {
	exit 1
}
exit 0
