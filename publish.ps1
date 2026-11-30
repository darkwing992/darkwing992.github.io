# Publishes this folder to your GitHub repository (a website on GitHub Pages).
# Used by "Publish Games Page.bat". It remembers the repository in publish-target.txt.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Host "Git is not installed. Get it from https://git-scm.com/download/win and run this again." -ForegroundColor Red
  exit 1
}

$repo = $null
if (Test-Path 'publish-target.txt') { $repo = (Get-Content 'publish-target.txt' -Raw).Trim() }
if (-not $repo) {
  Write-Host "Make an empty repository on github.com first (no README), then paste its address here."
  $url = Read-Host "Repository address (like https://github.com/yourname/games)"
  $m = [regex]::Match($url, 'github\.com[/:]([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+?)(\.git)?/?$')
  if (-not $m.Success) { Write-Host "That does not look like a GitHub repository address." -ForegroundColor Red; exit 1 }
  $repo = $m.Groups[1].Value + '/' + $m.Groups[2].Value
  [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'publish-target.txt'), $repo)
}
Write-Host "Publishing to https://github.com/$repo"

if (-not (Test-Path '.git')) {
  git init -q
  git checkout -q -b main
  git remote add origin "https://github.com/$repo.git"
}
if (-not (git config user.name)) { git config user.name ($repo.Split('/')[0]) }
if (-not (git config user.email)) { git config user.email (($repo.Split('/')[0]) + '@users.noreply.github.com') }

git add -A
git commit -q -m "Games page update $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
if ($LASTEXITCODE -ne 0) { Write-Host "Nothing new to publish." }
git push -u origin main
if ($LASTEXITCODE -ne 0) { Write-Host "Push failed. Check the repository address and that you signed in to GitHub." -ForegroundColor Red; exit 1 }
$owner = $repo.Split('/')[0].ToLower(); $name = $repo.Split('/')[1]
# a repository named <you>.github.io is your main site (no folder in the address)
$site = if ($name.ToLower() -eq "$owner.github.io") { "https://$owner.github.io/" } else { "https://$owner.github.io/$name/" }
if (Test-Path 'CNAME') { $site = "https://$((Get-Content 'CNAME' -Raw).Trim())/" }
Write-Host ""
Write-Host "Done! Your website (after GitHub Pages is switched on):" -ForegroundColor Green
Write-Host "  $site" -ForegroundColor Green
