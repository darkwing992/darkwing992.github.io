@echo off
title Games Page - Publish
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0publish-games-page.ps1"
