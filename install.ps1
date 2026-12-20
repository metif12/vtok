# Install the latest vtok release on Windows.
# Usage: irm https://raw.githubusercontent.com/metif12/vtok/main/install.ps1 | iex
# VTOK_INSTALL_DIR overrides the install directory.
$ErrorActionPreference = 'Stop'

$dir = if ($env:VTOK_INSTALL_DIR) { $env:VTOK_INSTALL_DIR } else { Join-Path $HOME '.local\bin' }
New-Item -ItemType Directory -Force -Path $dir | Out-Null

$url = 'https://github.com/metif12/vtok/releases/latest/download/vtok-windows.exe'
$dest = Join-Path $dir 'vtok.exe'
$tmp = Join-Path $dir '.vtok-download.exe'

Write-Host "downloading $url"
try {
	Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
	Move-Item -Force $tmp $dest
} finally {
	if (Test-Path $tmp) {
		Remove-Item -Force $tmp -ErrorAction SilentlyContinue
	}
}

Write-Host "installed $dest"
& $dest version

$onPath = ($env:PATH -split ';') | Where-Object { $_ -and ($_.TrimEnd('\') -ieq $dir.TrimEnd('\')) }
if (-not $onPath) {
	Write-Host "Add $dir to PATH to run vtok by name."
}
