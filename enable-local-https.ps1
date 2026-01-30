# Enable HTTPS on localhost only (no LAN exposure).
# Useful when you need WebCrypto/secure context but don't want network access.
powershell -ExecutionPolicy Bypass -File "$(Split-Path -Parent $MyInvocation.MyCommand.Path)\install.ps1" -LocalHttps
