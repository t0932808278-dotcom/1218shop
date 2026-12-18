<#
.SYNOPSIS
掃描語意化商品圖片資料夾，解析檔名規則 {分類代碼}_{商品代號}_{視角或序號}.{副檔名}，
自動轉為 Base64 Data URI 並結合 products.meta.json 生成/更新根目錄 products.js。

.DESCRIPTION
使用方式（於專案根目錄或 scripts 目錄執行）：
  powershell -ExecutionPolicy Bypass -File .\scripts\images-to-base64.ps1

規範：
- 檔名規則：{categoryCode}_{skuCode}_{role}.{ext}
  範例：stand_s01_main.png、stand_s01_exploded.jpg、ola_o01_main.jpg
- 建議單張解析度：800x800 ~ 1000x1000 px
- 建議單張壓縮大小上限：150 - 300 KB 以內（超過 300 KB 將發出提醒）
#>

param(
    [string]$ImageDir = (Join-Path (Split-Path $PSScriptRoot -Parent) "assets\products"),
    [string]$MetaPath = (Join-Path $PSScriptRoot "products.meta.json"),
    [string]$OutputPath = (Join-Path (Split-Path $PSScriptRoot -Parent) "products.js"),
    [int]$WarnSizeKB = 300
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

if (-not (Test-Path $ImageDir)) {
    throw "找不到圖片資料夾：$ImageDir"
}
if (-not (Test-Path $MetaPath)) {
    throw "找不到商品中繼設定檔：$MetaPath"
}

$mimeMap = @{
    ".jpg"  = "image/jpeg"
    ".jpeg" = "image/jpeg"
    ".png"  = "image/png"
    ".webp" = "image/webp"
    ".gif"  = "image/gif"
    ".svg"  = "image/svg+xml"
}

$roleOrder = @{
    "main"       = 0
    "exploded"   = 1
    "detail"     = 2
    "lifestyle"  = 3
    "levitation" = 4
    "folded"     = 5
    "scenes"     = 6
    "float"      = 7
    "studio"     = 8
    "lookbook"   = 9
}

$grouped = @{}
$files = Get-ChildItem -Path $ImageDir -File | Sort-Object Name

foreach ($file in $files) {
    $ext = $file.Extension.ToLowerInvariant()
    if (-not $mimeMap.ContainsKey($ext)) {
        Write-Warning "略過不支援的檔案格式：$($file.Name)"
        continue
    }

    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
    if ($baseName -notmatch "^([a-z0-9]+)_([a-z0-9]+)_([a-z0-9_-]+)$") {
        Write-Warning "檔名未符合 {categoryCode}_{skuCode}_{role}.{ext} 規則，已略過：$($file.Name)"
        continue
    }

    $categoryCode = $matches[1].ToLowerInvariant()
    $skuCode = $matches[2].ToLowerInvariant()
    $role = $matches[3].ToLowerInvariant()
    $key = "${categoryCode}_${skuCode}"

    $sizeKB = [Math]::Round($file.Length / 1024.0, 1)
    if ($sizeKB -gt $WarnSizeKB) {
        Write-Warning "[體積提醒] $($file.Name) 為 ${sizeKB} KB，超過建議上限 ${WarnSizeKB} KB，建議壓縮後再內嵌。"
    }

    $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
    $b64 = [System.Convert]::ToBase64String($bytes)
    $mime = $mimeMap[$ext]
    $dataUri = "data:$mime;base64,$b64"

    $order = if ($roleOrder.ContainsKey($role)) { $roleOrder[$role] } else { 99 }

    $entry = [PSCustomObject]@{
        categoryCode = $categoryCode
        skuCode      = $skuCode
        role         = $role
        fileName     = $file.Name
        sizeKB       = $sizeKB
        sortOrder    = $order
        dataUri      = $dataUri
    }

    if (-not $grouped.ContainsKey($key)) {
        $grouped[$key] = New-Object System.Collections.Generic.List[object]
    }
    $grouped[$key].Add($entry)
}

$metaJson = Get-Content -Path $MetaPath -Raw -Encoding UTF8 | ConvertFrom-Json
$productsOut = New-Object System.Collections.ArrayList

foreach ($item in $metaJson) {
    $cat = $item.imageSource.categoryCode.ToLowerInvariant()
    $sku = $item.imageSource.skuCode.ToLowerInvariant()
    $key = "${cat}_${sku}"

    $imagesList = New-Object System.Collections.ArrayList
    $imageSourcesList = New-Object System.Collections.ArrayList
    $primarySource = $item.imageSource

    if ($grouped.ContainsKey($key)) {
        $sortedEntries = @($grouped[$key] | Sort-Object sortOrder, fileName)
        $first = $sortedEntries[0]
        $primarySource = [PSCustomObject]@{
            categoryCode = $first.categoryCode
            skuCode      = $first.skuCode
            role         = $first.role
            fileName     = $first.fileName
        }

        foreach ($e in $sortedEntries) {
            [void]$imagesList.Add($e.dataUri)
            [void]$imageSourcesList.Add([PSCustomObject]@{
                categoryCode = $e.categoryCode
                skuCode      = $e.skuCode
                role         = $e.role
                fileName     = $e.fileName
            })
        }
        Write-Host "[OK] $key -> 已內嵌 $($imagesList.Count) 張圖片 (主圖：$($primarySource.fileName))" -ForegroundColor Cyan
    } else {
        Write-Warning "[缺圖] $key 在 $ImageDir 找不到對應圖片，images 將維持空陣列。"
    }

    $productObj = [PSCustomObject]@{
        id            = $item.id
        sku           = $item.sku
        name          = $item.name
        category      = $item.category
        price         = $item.price
        originalPrice = $item.originalPrice
        badge         = $item.badge
        variants      = @($item.variants)
        famiUrl       = $item.famiUrl
        imageSource   = $primarySource
        imageSources  = $imageSourcesList.ToArray()
        images        = $imagesList.ToArray()
        shortDesc     = $item.shortDesc
        specs         = $item.specs
    }
    [void]$productsOut.Add($productObj)
}

$jsonString = ConvertTo-Json -InputObject $productsOut.ToArray() -Depth 10
$timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")

$header = @"
/**
 * ============================================================================
 * 商品型錄資料庫 (products.js) - 自動化 Base64 內嵌版
 * 生成時間：$timestamp
 * ============================================================================
 * 【圖片分類與壓縮規範】
 * 1. 檔名語意分類規則：{categoryCode}_{skuCode}_{role}.{ext}
 *    - categoryCode：分類代碼（例如 stand、ola、chg、pwr、desk、lamp）
 *    - skuCode     ：商品代號（例如 s01、o01、c01、p01、d01、l01）
 *    - role        ：視角或序號（main 為封面主圖，其餘如 exploded、detail、lifestyle 等）
 * 2. 建議解析度：800×800 px ～ 1000×1000 px（確保視網膜螢幕清晰且不臃腫）
 * 3. 單張檔案大小上限：建議壓縮後控制在 150–300 KB 以內，避免檔案過大影響載入速度。
 * 4. 更新圖片方式：將命名好的圖片放入 assets/products/ 後，執行：
 *    powershell -ExecutionPolicy Bypass -File .\scripts\images-to-base64.ps1
 *
 * 【全家好賣+ 連結規則（一商品一連結）】
 * - 請將各商品對應的「全家好賣+」賣場完整網址填入 famiUrl 欄位。
 * - 若 famiUrl 為空字串 ("") 或含有占位符號（如 "..."），前台購買按鈕將自動鎖定為
 *   「賣場連結建置中」，避免誤導使用者點擊。
 * ============================================================================
 */

const PRODUCTS = $jsonString;
"@

[System.IO.File]::WriteAllText($OutputPath, $header, (New-Object System.Text.UTF8Encoding($false)))
$outKB = [Math]::Round((Get-Item $OutputPath).Length / 1024.0, 1)
Write-Host "`n完成！已輸出 $OutputPath (總大小：${outKB} KB)" -ForegroundColor Green
