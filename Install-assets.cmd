@echo off
cd /d "%~dp0"
echo The public legacy asset pack has been withheld pending license review.
echo Use your authorized local asset files; see README.md.
echo Install separately acquired Modern Interiors with:
echo python tools\install_local_modern_interiors.py C:\path\to\licensed-pack.zip
exit /b 1
