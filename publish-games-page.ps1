# Builds and publishes your games page: one page with a Play button for each of your games
# (Skyfall Royale and BlockCraft). Run it with "Publish Games Page.bat". Safe to run again - it remembers your answers.
$ErrorActionPreference = 'Continue'
Set-Location $PSScriptRoot
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Step($n, $t) { Write-Host ""; Write-Host "[$n/5] $t" -ForegroundColor Cyan }
function Ok($t) { Write-Host "      $t" -ForegroundColor Green }
function Info($t) { Write-Host "      $t" }
function Warn($t) { Write-Host "      $t" -ForegroundColor Yellow }
function Quit($t) { Write-Host ""; Write-Host $t -ForegroundColor Red; Read-Host "Press Enter to close" | Out-Null; exit 1 }
function Wait-User($t) { Write-Host ""; Read-Host "      $t  (press Enter when done)" | Out-Null }
function Ask($q, $default) {
  $prompt = "      $q"; if ($default) { $prompt += " [Enter = $default]" }
  $a = Read-Host $prompt; if (-not $a) { $a = $default }; return ("" + $a).Trim()
}
function Test-Url($u, $expect) { try { $r = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 15; return ($r.StatusCode -eq 200 -and $r.Content -match $expect) } catch { return $false } }
function Wait-Url($u, $expect, $minutes) {
  $deadline = (Get-Date).AddMinutes($minutes)
  while (-not (Test-Url $u $expect) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 10; Write-Host "." -NoNewline }
  Write-Host ""; return (Test-Url $u $expect)
}
# GitHub's public API, to see whether a repository exists yet (no login needed)
$API = @{ 'User-Agent' = 'games-page-setup' }
function Get-Repo($full) { try { return Invoke-RestMethod -Uri "https://api.github.com/repos/$full" -Headers $API -TimeoutSec 15 } catch { return $null } }
function Test-RepoEmpty($full) { try { return (@(Invoke-RestMethod -Uri "https://api.github.com/repos/$full/branches" -Headers $API -TimeoutSec 15).Count -eq 0) } catch { return $true } }
function Pages-Url($full) { $o = $full.Split('/')[0].ToLower(); $n = $full.Split('/')[1]; if ($n.ToLower() -eq "$o.github.io") { "https://$o.github.io/" } else { "https://$o.github.io/$n/" } }

$SAVE = Join-Path $PSScriptRoot 'games-page.json'
$saved = $null; if (Test-Path $SAVE) { try { $saved = Get-Content $SAVE -Raw | ConvertFrom-Json } catch {} }
function Saved($k, $fallback) { if ($saved -and $saved.$k) { return $saved.$k } return $fallback }

Write-Host ""
Write-Host "  GAMES PAGE" -ForegroundColor Yellow
Write-Host "  Makes one web page with a Play button for each of your games, and puts it online."

# ---------------------------------------------------------------- 1. the games
Step 1 "Finding your games"
$SKY = Join-Path (Split-Path $PSScriptRoot -Parent) 'skyfall-royale'
$owner = $null; $skyUrl = $null
if (Test-Path (Join-Path $SKY 'publish-target.txt')) {
  $skyRepo = (Get-Content (Join-Path $SKY 'publish-target.txt') -Raw).Trim()
  $owner = $skyRepo.Split('/')[0].ToLower()
  $skyUrl = Pages-Url $skyRepo
  if (Test-Path (Join-Path $SKY 'CNAME')) {
    # use https once GitHub has made the padlock certificate; until then http (GitHub upgrades it to https later)
    $skyHost = (Get-Content (Join-Path $SKY 'CNAME') -Raw).Trim()
    $skyUrl = if (Test-Url "https://$skyHost/" 'Skyfall') { "https://$skyHost/" } else { "http://$skyHost/" }
  }
}
if (-not $owner) { $owner = (Ask "Your GitHub username" (Saved 'owner' '')).ToLower() }
if ($owner -notmatch '^[a-z0-9-]+$') { Quit "Please run it again and type your GitHub username." }
if (-not $skyUrl) { $skyUrl = Ask "Skyfall Royale's web address" (Saved 'skyUrl' "https://$owner.github.io/skyfall-royale/") }
if (Test-Url $skyUrl 'Skyfall') { Ok "Skyfall Royale: $skyUrl" }
else { Warn "Skyfall Royale ($skyUrl) isn't loading yet - its Play button will work once the game is online ('Set Up Online.bat' in the game folder)." }

$bcRepo = Ask "BlockCraft's GitHub repository" (Saved 'bcRepo' "$owner/blockcraft")
if ($bcRepo -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') { Quit "That should look like yourname/blockcraft." }
$bcUrl = Pages-Url $bcRepo
# GitHub serves all of your sites on the same address as the games page, so link BlockCraft as /blockcraft/ -
# that keeps working whatever domain the games page is on, without relying on GitHub's forwarding
$bcLink = if ($bcRepo.Split('/')[0].ToLower() -eq $owner) { "/$($bcRepo.Split('/')[1])/" } else { $bcUrl }
if (Test-Url $bcUrl 'BlockCraft') { Ok "BlockCraft: $bcUrl" }
else {
  Warn "BlockCraft isn't on the web yet. Switch on GitHub Pages for it (one time):"
  Info "On the GitHub page that just opened, under 'Build and deployment' pick 'Deploy from a branch',"
  Info "branch 'main', folder '/ (root)', then click Save."
  Start-Process "https://github.com/$bcRepo/settings/pages"
  Wait-User "Turn on Pages for BlockCraft"
  Info "Waiting for BlockCraft to go live (usually 1-2 minutes)..."
  if (Wait-Url $bcUrl 'BlockCraft' 6) { Ok "BlockCraft is online: $bcUrl" }
  else { Warn "BlockCraft isn't up yet - its Play button will work as soon as GitHub finishes." }
}

# ---------------------------------------------------------------- 2. write the page
Step 2 "Making the games page"
$title = Ask "Name for your games page" (Saved 'title' 'My Games')
$site = [ordered]@{ title = $title; subtitle = 'Pick a game and press Play' }
$games = @(
  [ordered]@{ name = 'Skyfall Royale'; art = 'skyfall'; tag = 'Battle royale - online with friends'
    desc = 'Jump off the Skybarge, loot crates, build cover and be the last one standing. Play online with friends or against bots.'; url = $skyUrl },
  [ordered]@{ name = 'BlockCraft'; art = 'blockcraft'; tag = 'Sandbox - build & explore'
    desc = 'Mine, build and craft in a world made of blocks. Play survival or creative - your worlds are saved in your browser.'; url = $bcLink }
)
$js = "// Written by ""Publish Games Page.bat"" - run it again to update the addresses.`r`n" +
      "window.SITE = " + (ConvertTo-Json -InputObject $site -Compress) + ";`r`n" +
      "window.GAMES = " + (ConvertTo-Json -InputObject $games -Compress -Depth 3) + ";`r`n"
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'games.js'), $js, (New-Object Text.UTF8Encoding($false)))
@{ owner = $owner; bcRepo = $bcRepo; title = $title; skyUrl = $skyUrl } | ConvertTo-Json | Set-Content -Encoding utf8 $SAVE
Ok "Games page ready with Skyfall Royale and BlockCraft."

# ---------------------------------------------------------------- 3. put it online
Step 3 "Putting the games page online (GitHub Pages)"
if (Test-Path 'publish-target.txt') { $target = (Get-Content 'publish-target.txt' -Raw).Trim() }
else {
  $userSite = "$owner/$owner.github.io"   # your main GitHub site: https://<you>.github.io/
  if (-not (Get-Repo $userSite)) {
    Info "Your games page will live at https://$owner.github.io/ - GitHub needs an empty repository for that."
    Info "The page that just opened is filled in for you - just click 'Create repository'."
    Start-Process "https://github.com/new?name=$owner.github.io&visibility=public&description=My%20games"
    Wait-User "Create the repository"
    $target = $userSite
  } elseif (Test-RepoEmpty $userSite) { $target = $userSite }
  else {
    Warn "You already have a website at https://$owner.github.io/ - it won't be touched."
    Info "The games page gets its own repository called 'games' instead (https://$owner.github.io/games/)."
    if (-not (Get-Repo "$owner/games")) {
      Start-Process "https://github.com/new?name=games&visibility=public&description=My%20games"
      Wait-User "Create the repository called 'games'"
    }
    $target = "$owner/games"
  }
  [IO.File]::WriteAllText((Join-Path $PSScriptRoot 'publish-target.txt'), $target)
}
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'publish.ps1')
if ($LASTEXITCODE -ne 0) { Quit "Publishing to GitHub failed (see above). Run this again." }
$pageUrl = Pages-Url $target
if (Test-Path 'CNAME') { $pageUrl = "https://$((Get-Content 'CNAME' -Raw).Trim())/" }
Info "Waiting for the games page to go live..."
if (-not (Wait-Url $pageUrl 'games-page' 3)) {
  Warn "Switch on GitHub Pages for the games page (one time):"
  Info "On the GitHub page that just opened pick 'Deploy from a branch', branch 'main', folder '/ (root)', then Save."
  Start-Process "https://github.com/$target/settings/pages"
  Wait-User "Turn on Pages"
  if (Wait-Url $pageUrl 'games-page' 6) { Ok "Games page is online: $pageUrl" }
  else { Warn "It isn't up yet - GitHub can take a few minutes. Try $pageUrl soon." }
} else { Ok "Games page is online: $pageUrl" }

# ---------------------------------------------------------------- 4. your own domain (optional)
Step 4 "Your own domain (optional)"
$wantDomain = Ask "Put the games page on your Squarespace domain too, like games.yourdomain.com? (y/n)" $(if (Test-Path 'CNAME') { 'y' } else { 'n' })
if ($wantDomain -match '^y') {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'connect-domain.ps1') -Site $PSScriptRoot -Expect 'games-page' -DefaultSub 'games' -What 'games page'
  if (Test-Path 'CNAME') { $pageUrl = "https://$((Get-Content 'CNAME' -Raw).Trim())/" }
} else { Info "Skipped - you can run this again any time to add it." }

# ---------------------------------------------------------------- 5. a Games button on a Squarespace website (optional)
Step 5 "A 'Games' button on your Squarespace website (optional)"
$wantLink = Ask "Do you have a Squarespace website that should get a 'Games' button? (y/n)" 'n'
if ($wantLink -match '^y') {
  Set-Clipboard -Value $pageUrl
  Info "Squarespace doesn't let programs edit your website, so this part is by hand (about 1 minute):"
  Info "  1. In the Squarespace page that just opened, open your website and go to Pages."
  Info "  2. Click + next to 'Main Navigation' and choose Link."
  Info "  3. Link title: Games    URL: paste with Ctrl+V ($pageUrl)    then Save."
  Start-Process "https://account.squarespace.com/"
  Wait-User "Add the Games link"
} else { Info "Skipped." }

Write-Host ""
Write-Host "  ALL SET! Your games page: $pageUrl" -ForegroundColor Green
Write-Host "  Run 'Publish Games Page.bat' again any time to update it."
Start-Process $pageUrl
Read-Host "Press Enter to close" | Out-Null
