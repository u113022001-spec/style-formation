param(
    [string]$Only = "",
    [int]$Scale = 2,
    [switch]$SkipPng
)

$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$NotesDir    = Join-Path $ProjectRoot "notes"
$HtmlDir     = Join-Path $ProjectRoot "html"
$PngDir      = Join-Path $ProjectRoot "png"
$TemplateDir = Join-Path $ProjectRoot "templates"
$CacheDir    = Join-Path $ProjectRoot ".cache\browser-profile"

$Utf8NoBom = New-Object System.Text.UTF8Encoding $false

foreach ($dir in @($NotesDir, $HtmlDir, $PngDir, $CacheDir)) {
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }
}

$CardTemplate = [System.IO.File]::ReadAllText((Join-Path $TemplateDir "card.html"), [System.Text.Encoding]::UTF8)

$BrandLogoSvg = @'
<svg class="brand-mark" viewBox="0 0 42 42" fill="none" xmlns="http://www.w3.org/2000/svg" aria-hidden="true">
  <rect x="1.5" y="1.5" width="39" height="39" rx="9" stroke="currentColor" stroke-width="1.6" stroke-opacity="0.7"/>
  <path d="M13 29C13 18.5 19.5 12.5 29 12.5C29 22 22.5 29 13 29Z" stroke="#D4AC6A" stroke-width="1.8" stroke-linejoin="round"/>
  <path d="M13 29L24 18" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/>
</svg>
'@

function Escape-Html([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return "" }
    return [System.Net.WebUtility]::HtmlEncode($Text)
}

function Format-InlineMd([string]$Text) {
    $escaped = Escape-Html $Text
    $escaped = [regex]::Replace($escaped, '\*\*(.+?)\*\*', '<strong>$1</strong>')
    $escaped = [regex]::Replace($escaped, '\*(.+?)\*', '<em>$1</em>')
    $escaped = [regex]::Replace($escaped, '`(.+?)`', '<code>$1</code>')
    return $escaped
}

function Parse-FrontmatterAndSlides([string]$RawText) {
    $normalized = $RawText -replace "`r`n", "`n"
    $meta = @{
        title        = "未命名圖卡"
        subtitle     = ""
        tag          = "LAB // CARD"
        layout       = "notice"
        theme        = ""
        badge        = ""
        highlight    = ""
        price        = ""
        image        = ""
        footer_left  = "TEA RESEARCH LAB · 每日 10:30 – 21:30"
        footer_right = "@tea.research.lab"
    }

    $body = $normalized
    if ($normalized -match '^---\n([\s\S]*?)\n---\n?([\s\S]*)$') {
        $yamlBlock = $Matches[1]
        $body = $Matches[2]
        foreach ($line in ($yamlBlock -split "`n")) {
            if ($line -match '^\s*([a-zA-Z0-9_]+)\s*:\s*(.*)$') {
                $k = $Matches[1].Trim()
                $v = $Matches[2].Trim()
                if (($v.StartsWith('"') -and $v.EndsWith('"')) -or ($v.StartsWith("'") -and $v.EndsWith("'"))) {
                    $v = $v.Substring(1, $v.Length - 2)
                }
                $meta[$k] = $v
            }
        }
    }

    if ([string]::IsNullOrWhiteSpace($meta.theme)) {
        if ($meta.layout -eq "menu") { $meta.theme = "light" } else { $meta.theme = "dark" }
    }

    $slides = @()
    $rawSlides = $body -split "`n---`n"
    foreach ($s in $rawSlides) {
        if (-not [string]::IsNullOrWhiteSpace($s)) {
            $slides += $s.Trim()
        }
    }
    if ($slides.Count -eq 0) {
        $slides = @("")
    }

    return @{
        Meta   = $meta
        Slides = $slides
    }
}

function Render-GenericMd([string[]]$Lines) {
    $sb = New-Object System.Text.StringBuilder
    $inList = $false
    foreach ($line in $Lines) {
        $t = $line.Trim()
        if ($t -eq "") {
            if ($inList) {
                [void]$sb.AppendLine("</ul>")
                $inList = $false
            }
            continue
        }
        if ($t -match '^-\s+(.+)$') {
            if (-not $inList) {
                [void]$sb.AppendLine("<ul>")
                $inList = $true
            }
            [void]$sb.AppendLine("<li>$(Format-InlineMd $Matches[1])</li>")
        } else {
            if ($inList) {
                [void]$sb.AppendLine("</ul>")
                $inList = $false
            }
            [void]$sb.AppendLine("<p>$(Format-InlineMd $t)</p>")
        }
    }
    if ($inList) {
        [void]$sb.AppendLine("</ul>")
    }
    return $sb.ToString()
}

function Split-SectionsByH3([string]$SlideText) {
    $leadLines = New-Object System.Collections.Generic.List[string]
    $sections = New-Object System.Collections.Generic.List[hashtable]
    $current = $null

    foreach ($line in ($SlideText -split "`n")) {
        if ($line -match '^\s*###\s+(.+)$') {
            if ($null -ne $current) {
                $sections.Add($current)
            }
            $current = @{
                Title = $Matches[1].Trim()
                Lines = (New-Object System.Collections.Generic.List[string])
            }
        } else {
            if ($null -eq $current) {
                $leadLines.Add($line)
            } else {
                $current.Lines.Add($line)
            }
        }
    }
    if ($null -ne $current) {
        $sections.Add($current)
    }

    return @{
        Lead     = $leadLines.ToArray()
        Sections = $sections
    }
}

function Build-SlideBodyHtml([hashtable]$Meta, [string]$SlideText) {
    $layout = $Meta.layout.ToLower()
    $badgeHtml = ""
    if (-not [string]::IsNullOrWhiteSpace($Meta.badge)) {
        $badgeHtml = "<div class=`"eyebrow-pill`">$(Escape-Html $Meta.badge)</div>"
    }

    switch ($layout) {
        "notice" {
            $parsed = Split-SectionsByH3 $SlideText
            $heroText = if (-not [string]::IsNullOrWhiteSpace($Meta.highlight)) { $Meta.highlight } else { $Meta.title }
            $subText = $Meta.subtitle
            $leadClean = ($parsed.Lead | Where-Object { $_.Trim() -ne "" })
            if ([string]::IsNullOrWhiteSpace($subText) -and $leadClean.Count -gt 0) {
                $subText = ($leadClean -join " ")
            }

            $gridSb = New-Object System.Text.StringBuilder
            $secCount = $parsed.Sections.Count
            for ($i = 0; $i -lt $secCount; $i++) {
                $sec = $parsed.Sections[$i]
                $isFull = (($secCount % 2 -eq 1) -and ($i -eq $secCount - 1))
                $fullClass = if ($isFull) { " panel-cell-full" } else { "" }
                $idxLabel = ($i + 1).ToString("00")
                $inner = Render-GenericMd $sec.Lines.ToArray()
                [void]$gridSb.AppendLine("<div class=`"panel-cell$fullClass`"><div class=`"panel-cell-head`"><span class=`"panel-index`">$idxLabel</span><span class=`"panel-label`">$(Escape-Html $sec.Title)</span></div><div class=`"panel-content`">$inner</div></div>")
            }

            return @"
<div class="notice-poster-top">
  $badgeHtml
  <div class="notice-headline-wrap">
    <div class="notice-highlight">$(Format-InlineMd $heroText)</div>
    $(if (-not [string]::IsNullOrWhiteSpace($subText)) { "<div class=`"notice-lead-bar`"><span class=`"notice-lead-accent`"></span><p class=`"subtitle`">$(Format-InlineMd $subText)</p></div>" })
  </div>
</div>
<div class="editorial-divider">
  <span class="editorial-divider-line"></span>
  <span class="editorial-divider-mark">INFORMATION</span>
  <span class="editorial-divider-line"></span>
</div>
<div class="editorial-panel">
  <div class="editorial-panel-grid">
    $($gridSb.ToString())
  </div>
</div>
"@
        }

        "launch" {
            $imgHtml = ""
            if (-not [string]::IsNullOrWhiteSpace($Meta.image)) {
                $floatBadge = if (-not [string]::IsNullOrWhiteSpace($Meta.badge)) {
                    "<div class=`"launch-badge-float`">$(Escape-Html $Meta.badge)</div>"
                } else { "" }
                $priceTag = if (-not [string]::IsNullOrWhiteSpace($Meta.price)) {
                    "<div class=`"launch-price-tag`"><span class=`"launch-price-cap`">SINGLE CUP</span><span class=`"launch-price-num`">$(Escape-Html $Meta.price)</span></div>"
                } else { "" }
                $imgHtml = "<div class=`"launch-hero-card`"><img src=`"$(Escape-Html $Meta.image)`" alt=`"$(Escape-Html $Meta.title)`" />$floatBadge$priceTag</div>"
            } elseif (-not [string]::IsNullOrWhiteSpace($Meta.badge)) {
                $imgHtml = $badgeHtml
            }

            $specs = New-Object System.Collections.Generic.List[hashtable]
            $descLines = New-Object System.Collections.Generic.List[string]
            foreach ($line in ($SlideText -split "`n")) {
                $t = $line.Trim()
                if ($t -match '^-\s+([^：:]+)[：:]\s*(.+)$') {
                    $specs.Add(@{ Label = $Matches[1].Trim(); Value = $Matches[2].Trim() })
                } elseif ($t -ne "") {
                    $descLines.Add($t)
                }
            }

            $specsHtml = ""
            if ($specs.Count -gt 0) {
                $specSb = New-Object System.Text.StringBuilder
                foreach ($sp in $specs) {
                    [void]$specSb.AppendLine("<div class=`"spec-cell`"><div class=`"spec-label`">$(Escape-Html $sp.Label)</div><div class=`"spec-value`">$(Format-InlineMd $sp.Value)</div></div>")
                }
                $specsHtml = "<div class=`"launch-specs-strip`">$($specSb.ToString())</div>"
            }

            $descHtml = ""
            if ($descLines.Count -gt 0) {
                $descHtml = "<div class=`"launch-desc`">$(Format-InlineMd ($descLines -join ' '))</div>"
            }

            return @"
$imgHtml
<div class="launch-title-block">
  <div>
    <h1 class="serif-title-lg">$(Escape-Html $Meta.title)</h1>
    $(if (-not [string]::IsNullOrWhiteSpace($Meta.subtitle)) { "<div class=`"launch-en-sub`">$(Escape-Html $Meta.subtitle)</div>" })
  </div>
</div>
$specsHtml
$descHtml
"@
        }

        "menu" {
            $secSb = New-Object System.Text.StringBuilder
            $currentTitle = ""
            $currentItems = New-Object System.Collections.Generic.List[string]
            $footnotes = New-Object System.Collections.Generic.List[string]

            $flushSection = {
                if ($currentTitle -ne "" -or $currentItems.Count -gt 0) {
                    [void]$secSb.AppendLine("<div class=`"menu-section`">")
                    if ($currentTitle -ne "") {
                        [void]$secSb.AppendLine("<div class=`"menu-section-title`"><span class=`"menu-section-name`">$(Escape-Html $currentTitle)</span><span class=`"menu-section-tag`">PRICE</span></div>")
                    }
                    [void]$secSb.AppendLine("<div class=`"menu-list`">$($currentItems -join "`n")</div>")
                    [void]$secSb.AppendLine("</div>")
                }
            }

            foreach ($line in ($SlideText -split "`n")) {
                $t = $line.Trim()
                if ($t -eq "") { continue }
                if ($t -match '^##\s+(.+)$') {
                    & $flushSection
                    $currentTitle = $Matches[1].Trim()
                    $currentItems = New-Object System.Collections.Generic.List[string]
                } elseif ($t -match '^>\s*(.+)$') {
                    $footnotes.Add($Matches[1].Trim())
                } elseif ($t -match '^-\s+(.+)$') {
                    $parts = $Matches[1] -split '\|'
                    $rawName = $parts[0].Trim()
                    $isPick = $false
                    if ($rawName -match '^\[LAB PICK\]\s*(.+)$' -or $rawName -match '^★\s*(.+)$') {
                        $rawName = $Matches[1].Trim()
                        $isPick = $true
                    }
                    $note  = if ($parts.Count -ge 2) { $parts[1].Trim() } else { "" }
                    $price = if ($parts.Count -ge 3) { $parts[2].Trim() } else { "" }

                    $pickBadge = if ($isPick) { "<span class=`"menu-pick`">招牌推薦</span>" } else { "" }
                    $noteSpan  = if ($note -ne "") { "<span class=`"menu-item-note`">$(Escape-Html $note)</span>" } else { "" }
                    $rowHtml = "<div class=`"menu-row`"><div class=`"menu-item-main`"><span class=`"menu-item-name`">$(Escape-Html $rawName)</span>$pickBadge$noteSpan</div><div class=`"menu-item-price`">$(Escape-Html $price)</div></div>"
                    $currentItems.Add($rowHtml)
                }
            }
            & $flushSection

            $footHtml = ""
            if ($footnotes.Count -gt 0) {
                $footHtml = "<div class=`"menu-footnote`">$(Format-InlineMd ($footnotes -join ' · '))</div>"
            }

            return @"
<div class="menu-hero-banner">
  <div>
    $(if (-not [string]::IsNullOrWhiteSpace($Meta.badge)) { "<div class=`"eyebrow-plain`">$(Escape-Html $Meta.badge)</div>" })
    <h1 class="serif-title-lg">$(Escape-Html $Meta.title)</h1>
  </div>
  $(if (-not [string]::IsNullOrWhiteSpace($Meta.subtitle)) { "<p class=`"menu-hero-sub`">$(Escape-Html $Meta.subtitle)</p>" })
</div>
<div class="menu-sections">
  $($secSb.ToString())
</div>
$footHtml
"@
        }

        "promo" {
            $parsed = Split-SectionsByH3 $SlideText
            $offerTitle = if (-not [string]::IsNullOrWhiteSpace($Meta.highlight)) { $Meta.highlight } else { $Meta.title }
            $leadClean = ($parsed.Lead | Where-Object { $_.Trim() -ne "" })
            $subOffer = if (-not [string]::IsNullOrWhiteSpace($Meta.subtitle)) { $Meta.subtitle } else { ($leadClean -join " ") }

            $imgHtml = ""
            if (-not [string]::IsNullOrWhiteSpace($Meta.image)) {
                $imgHtml = "<div class=`"promo-image-wrap`"><img src=`"$(Escape-Html $Meta.image)`" alt=`"$(Escape-Html $Meta.title)`" /></div>"
            }

            $ruleSb = New-Object System.Text.StringBuilder
            $secCount = $parsed.Sections.Count
            for ($i = 0; $i -lt $secCount; $i++) {
                $sec = $parsed.Sections[$i]
                $isFull = (($secCount % 2 -eq 1) -and ($i -eq $secCount - 1))
                $fullClass = if ($isFull) { " panel-cell-full" } else { "" }
                $idxLabel = ($i + 1).ToString("00")
                $inner = Render-GenericMd $sec.Lines.ToArray()
                [void]$ruleSb.AppendLine("<div class=`"panel-cell$fullClass`"><div class=`"panel-cell-head`"><span class=`"panel-index`">$idxLabel</span><span class=`"panel-label`">$(Escape-Html $sec.Title)</span></div><div class=`"panel-content`">$inner</div></div>")
            }

            return @"
<div class="promo-editorial-head">
  $badgeHtml
  <div class="promo-big-offer">$(Format-InlineMd $offerTitle)</div>
  $(if (-not [string]::IsNullOrWhiteSpace($subOffer)) { "<div class=`"notice-lead-bar`"><span class=`"notice-lead-accent`"></span><p class=`"promo-sub-offer`">$(Format-InlineMd $subOffer)</p></div>" })
</div>
$imgHtml
<div class="editorial-panel">
  <div class="editorial-panel-grid">
    $($ruleSb.ToString())
  </div>
</div>
"@
        }

        default {
            $inner = Render-GenericMd ($SlideText -split "`n")
            return @"
<div>
  $badgeHtml
  <h1 class="serif-title-xl">$(Escape-Html $Meta.title)</h1>
  $(if (-not [string]::IsNullOrWhiteSpace($Meta.subtitle)) { "<p class=`"subtitle`" style=`"margin-top:16px;`">$(Escape-Html $Meta.subtitle)</p>" })
</div>
<div class="editorial-panel md-content" style="margin-top:24px; padding:32px 36px;">
  $inner
</div>
"@
        }
    }
}

function Find-HeadlessBrowser {
    $candidates = @(
        "C:\Program Files\Google\Chrome\Application\chrome.exe",
        "C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
        "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        "C:\Program Files\Microsoft\Edge\Application\msedge.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    return $null
}

$BrowserPath = $null
if (-not $SkipPng) {
    $BrowserPath = Find-HeadlessBrowser
    if (-not $BrowserPath) {
        Write-Warning "找不到 Chrome 或 Edge，將只生成 HTML，略過 PNG 輸出。"
        $SkipPng = $true
    } else {
        Write-Host "使用截圖引擎: $BrowserPath (Scale=${Scale}x)" -ForegroundColor Cyan
    }
}

$mdFiles = Get-ChildItem -Path $NotesDir -Filter "*.md" | Sort-Object Name
if ($Only -ne "") {
    $mdFiles = $mdFiles | Where-Object { $_.BaseName -like "*$Only*" }
}

if ($mdFiles.Count -eq 0) {
    Write-Warning "notes/ 資料夾內沒有符合的 .md 檔案。"
    exit 0
}

$indexCards = New-Object System.Collections.Generic.List[hashtable]

foreach ($file in $mdFiles) {
    $raw = [System.IO.File]::ReadAllText($file.FullName, [System.Text.Encoding]::UTF8)
    $parsed = Parse-FrontmatterAndSlides $raw
    $meta = $parsed.Meta
    $slides = $parsed.Slides
    $totalSlides = $slides.Count

    $slidesHtml = New-Object System.Text.StringBuilder
    for ($idx = 0; $idx -lt $totalSlides; $idx++) {
        $slideNum = $idx + 1
        $tagDisplay = $meta.tag
        if ($totalSlides -gt 1) {
            $tagDisplay = "$($meta.tag) · $slideNum/$totalSlides"
        }
        $bodyHtml = Build-SlideBodyHtml $meta $slides[$idx]
        $themeClass = "theme-$($meta.theme)"
        $layoutClass = "layout-$($meta.layout)"

        [void]$slidesHtml.AppendLine(@"
  <article class="card-canvas $themeClass $layoutClass" data-slide="$slideNum">
    <div class="overflow-alert">內容超出畫布高度，請精簡文字</div>
    <header class="card-header">
      <div class="brand-lockup">
        $BrandLogoSvg
        <div class="brand-text">
          <span class="brand-zh">茶葉研究所</span>
          <span class="brand-en">TEA RESEARCH LAB</span>
        </div>
      </div>
      <div class="header-tag">$(Escape-Html $tagDisplay)</div>
    </header>
    <main class="card-body">
      $bodyHtml
    </main>
    <footer class="card-footer">
      <span>$(Escape-Html $meta.footer_left)</span>
      <span class="footer-right">$(Escape-Html $meta.footer_right)</span>
    </footer>
  </article>
"@)
    }

    $htmlOut = $CardTemplate.Replace("{{PAGE_TITLE}}", (Escape-Html $meta.title)).Replace("{{SLIDES_HTML}}", $slidesHtml.ToString())
    $htmlFilePath = Join-Path $HtmlDir "$($file.BaseName).html"
    [System.IO.File]::WriteAllText($htmlFilePath, $htmlOut, $Utf8NoBom)
    Write-Host "[HTML] 已生成 -> html/$($file.BaseName).html ($totalSlides 頁)" -ForegroundColor Green

    $pngFilesForNote = @()
    if (-not $SkipPng) {
        $fileUri = ([System.Uri]$htmlFilePath).AbsoluteUri
        for ($idx = 0; $idx -lt $totalSlides; $idx++) {
            $slideNum = $idx + 1
            $pngName = if ($totalSlides -eq 1) { "$($file.BaseName).png" } else { "$($file.BaseName)-$($slideNum.ToString('00')).png" }
            $pngOutPath = Join-Path $PngDir $pngName
            $targetUri = "${fileUri}?slide=${slideNum}"

            $args = @(
                "--headless=new",
                "--no-sandbox",
                "--disable-gpu",
                "--hide-scrollbars",
                "--allow-file-access-from-files",
                "--force-device-scale-factor=$Scale",
                "--window-size=1080,1350",
                "--virtual-time-budget=1200",
                "--user-data-dir=$CacheDir",
                "--screenshot=$pngOutPath",
                $targetUri
            )
            $proc = Start-Process -FilePath $BrowserPath -ArgumentList $args -Wait -PassThru -NoNewWindow
            if ($proc.ExitCode -eq 0 -and (Test-Path $pngOutPath)) {
                $pngFilesForNote += $pngName
                Write-Host "  [PNG] 已輸出 -> png/$pngName" -ForegroundColor Cyan
            } else {
                Write-Warning "  [PNG] 輸出失敗：$pngName (ExitCode: $($proc.ExitCode))"
            }
        }
    }

    $indexCards.Add(@{
        BaseName = $file.BaseName
        Title    = $meta.title
        Layout   = $meta.layout
        Theme    = $meta.theme
        Tag      = $meta.tag
        Slides   = $totalSlides
        Pngs     = $pngFilesForNote
    })
}

# Generate html/index.html overview gallery
$galleryItems = New-Object System.Text.StringBuilder
foreach ($c in $indexCards) {
    $thumbHtml = if ($c.Pngs.Count -gt 0) {
        "<img src=`"../png/$($c.Pngs[0])`" alt=`"$(Escape-Html $c.Title)`" />"
    } else {
        "<div class=`"no-img`">HTML Preview Only</div>"
    }
    [void]$galleryItems.AppendLine(@"
    <a class="gallery-card" href="$($c.BaseName).html">
      <div class="gallery-thumb">$thumbHtml</div>
      <div class="gallery-meta">
        <span class="gallery-tag">$(Escape-Html $c.Tag) · $($c.Layout.ToUpper())</span>
        <h2>$(Escape-Html $c.Title)</h2>
        <p>$($c.BaseName).md ($($c.Slides) 頁)</p>
      </div>
    </a>
"@)
}

$indexHtml = @"
<!DOCTYPE html>
<html lang="zh-Hant">
<head>
  <meta charset="UTF-8" />
  <title>圖卡總覽 | 茶葉研究所 TEA RESEARCH LAB</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      background: #081526;
      color: #F5F7FA;
      font-family: 'Noto Sans TC', 'Microsoft JhengHei', sans-serif;
      padding: 48px 40px 80px;
    }
    .wrap { max-width: 1280px; margin: 0 auto; }
    header {
      display: flex;
      justify-content: space-between;
      align-items: flex-end;
      border-bottom: 1px solid rgba(255,255,255,0.16);
      padding-bottom: 24px;
      margin-bottom: 40px;
    }
    header h1 { font-size: 28px; letter-spacing: 0.14em; }
    header p { color: rgba(255,255,255,0.6); font-size: 14px; letter-spacing: 0.1em; }
    .grid {
      display: grid;
      grid-template-columns: repeat(auto-fill, minmax(280px, 1fr));
      gap: 28px;
    }
    .gallery-card {
      text-decoration: none;
      color: inherit;
      background: #0D213A;
      border: 1px solid rgba(255,255,255,0.14);
      transition: transform 0.2s ease, border-color 0.2s ease;
      display: flex;
      flex-direction: column;
    }
    .gallery-card:hover { transform: translateY(-4px); border-color: #C29B59; }
    .gallery-thumb {
      aspect-ratio: 4 / 5;
      background: #060E1A;
      overflow: hidden;
      border-bottom: 1px solid rgba(255,255,255,0.12);
    }
    .gallery-thumb img { width: 100%; height: 100%; object-fit: cover; display: block; }
    .no-img { height: 100%; display: flex; align-items: center; justify-content: center; color: #7E8FA3; }
    .gallery-meta { padding: 18px 20px; }
    .gallery-tag { font-size: 11px; letter-spacing: 0.16em; color: #C29B59; font-weight: 700; }
    .gallery-meta h2 { font-size: 18px; margin: 8px 0 4px; }
    .gallery-meta p { font-size: 13px; color: rgba(255,255,255,0.55); }
  </style>
</head>
<body>
  <div class="wrap">
    <header>
      <div>
        <h1>茶葉研究所｜圖卡產出總覽</h1>
      </div>
      <p>TEA RESEARCH LAB · CARD ARCHIVE</p>
    </header>
    <section class="grid">
      $($galleryItems.ToString())
    </section>
  </div>
</body>
</html>
"@
[System.IO.File]::WriteAllText((Join-Path $HtmlDir "index.html"), $indexHtml, $Utf8NoBom)
Write-Host "[INDEX] 已更新 -> html/index.html" -ForegroundColor Yellow
