@echo off
setlocal
set "app=%~1"
if defined app goto run
for %%D in ("%LOCALAPPDATA%\Programs" "%ProgramFiles%" "%LOCALAPPDATA%") do (
  for %%P in ("T3 Code (Beta)" "T3 Code" "t3code") do (
    for %%N in ("T3 Code (Beta).exe" "T3 Code.exe" "t3code.exe") do (
      if exist "%%~D\%%~P\%%~N" (
        set "app=%%~D\%%~P\%%~N"
        goto run
      )
    )
  )
)
echo Could not locate T3 Code. Drag the T3 Code desktop executable onto Windows.cmd.
pause
exit /b 1

:run
set "ELECTRON_RUN_AS_NODE=1"
"%app%" "%~dp0data\setup.cjs"
set "result=%errorlevel%"
pause
exit /b %result%
