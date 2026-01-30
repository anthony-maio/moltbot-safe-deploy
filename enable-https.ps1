# Convenience wrapper
powershell -ExecutionPolicy Bypass -File "$(Split-Path -Parent $MyInvocation.MyCommand.Path)\install.ps1" -Https
