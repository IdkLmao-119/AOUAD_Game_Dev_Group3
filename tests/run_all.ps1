param(
	[string]$GodotPath = ""
)

if ([string]::IsNullOrWhiteSpace($GodotPath)) {
	$defaultBin = "C:\Users\Andrei\Godot\Godot_v4.6.2-stable_win64_console.exe"
	if (Test-Path $defaultBin) {
		$GodotPath = $defaultBin
	} else {
		$GodotPath = "godot"
	}
}

$suites = @(
	@{ Name = "Unit (Headless)"; Args = @("--headless", "--path", ".", "-s", "res://tests/test_platformer_unit.gd") },
	@{ Name = "Integration (Headless)"; Args = @("--headless", "--path", ".", "-s", "res://tests/test_platformer_integration.gd") },
	@{ Name = "Integration (Windowed)"; Args = @("--path", ".", "-s", "res://tests/test_platformer_integration.gd") },
	@{ Name = "Full QA (Headless)"; Args = @("--headless", "--path", ".", "-s", "res://tests/test_platformer_full.gd") },
	@{ Name = "Full QA (Windowed)"; Args = @("--path", ".", "-s", "res://tests/test_platformer_full.gd") },
	@{ Name = "Live Scene Flow (Windowed)"; Args = @("--path", ".", "-s", "res://tests/test_live_flow.gd") }
)

$anyFailed = $false
foreach ($s in $suites) {
	Write-Host ""
	Write-Host ">>> Running $($s.Name) <<<" -ForegroundColor Cyan
	& $GodotPath @($s.Args)
	if ($LASTEXITCODE -ne 0) {
		Write-Host "FAILED: $($s.Name) (exit $LASTEXITCODE)" -ForegroundColor Red
		$anyFailed = $true
	} else {
		Write-Host "PASSED: $($s.Name)" -ForegroundColor Green
	}
}

if ($anyFailed) {
	exit 1
}
exit 0
