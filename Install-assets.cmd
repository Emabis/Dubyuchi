@echo off
cd /d "%~dp0"
powershell.exe -NoProfile -Command "$ErrorActionPreference='Stop'; $file=[IO.Path]::GetTempFileName(); try { $out=[IO.File]::Create($file); try { Get-ChildItem 'asset-pack/assets.tar.xz.??' | Sort-Object Name | ForEach-Object { $inputFile=$_.OpenRead(); try { $inputFile.CopyTo($out) } finally { $inputFile.Dispose() } } } finally { $out.Dispose() }; if ((Get-FileHash $file -Algorithm SHA256).Hash -ne '631c840bdab7109b744a376ce510cc07f5fd94ac91c813356b2cc82c1fc9b978') { throw 'Incomplete or damaged asset pack. Check all 17 parts.' }; tar.exe -xkf $file; if ($LASTEXITCODE) { throw 'Extraction failed. Check disk space and path length.' } } finally { Remove-Item $file -Force }"
if errorlevel 1 (
  echo Setup failed. See the error above.
  pause
  exit /b 1
)
echo Assets installed. Open project.godot in Godot 4.7.
pause
