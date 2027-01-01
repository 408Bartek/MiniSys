@echo off
for %%F in ("%~dp0*") do (
    if /I not "%%~nxF"=="%~nx0" (
        echo %%~nxF	%%~zF bytes
    )
)
pause
