<#
.SYNOPSIS
    進階軟體資產盤點：包含 Win32/Store App，並嘗試計算 SHA256 Hash 與擷取安裝路徑。
    
.DESCRIPTION
    除了基本的 Registry 掃描，此腳本增加了檔案路徑解析邏輯，
    針對 Win32 App 嘗試從 DisplayIcon 提取主程式並計算 Hash，
    以便後續對接 VirusTotal 或威脅情資庫。

#>

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$ErrorActionPreference = "SilentlyContinue"

Write-Host "[INFO] 正在初始化高階資產掃描 (含 Hash 計算)..." -ForegroundColor Cyan

$SoftwareList = [System.Collections.Generic.List[PSObject]]::new()

# 輔助函式：計算檔案 Hash
function Get-FileHashSafe {
    param([string]$FilePath)
    if ([string]::IsNullOrWhiteSpace($FilePath)) { return $null }
    
    # 清理路徑 (移除引號、參數，例如 "C:\App.exe" /run -> C:\App.exe)
    if ($FilePath -match '^(?:"([^"]+)"|([^ ]+))(.*)$') {
        $CleanPath = if ($Matches[1]) { $Matches[1] } else { $Matches[2] }
    } else {
        $CleanPath = $FilePath
    }

    if (Test-Path $CleanPath -PathType Leaf) {
        try {
            return (Get-FileHash -Path $CleanPath -Algorithm SHA256).Hash
        } catch {
            return "AccessDenied/Locked"
        }
    }
    return $null # 找不到檔案
}

# ==========================================
# PART 1: Win32 應用程式 (Registry + Hash)
# ==========================================
Write-Host "[INFO] 正在掃描 Win32 App 並計算 Hash (這可能需要一點時間)..." -ForegroundColor Green

$RegistryPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

foreach ($Path in $RegistryPaths) {
    $Keys = Get-ItemProperty $Path
    foreach ($Key in $Keys) {
        if ($Key.DisplayName -and (-not $Key.SystemComponent)) {
            
            # --- Hash 計算邏輯 ---
            # 優先找 DisplayIcon (通常指向 .exe)，其次找 InstallLocation
            $ExePath = $null
            $FileHash = $null
            
            if ($Key.DisplayIcon) {
                # DisplayIcon 通常格式為 "C:\Path\file.exe,0"，需要去除 ,0
                $ExePath = ($Key.DisplayIcon -split ",")[0]
            } elseif ($Key.InstallLocation) {
                # 如果只有資料夾，這裡不做全資料夾掃描(太慢)，僅記錄路徑
                $ExePath = $Key.InstallLocation 
            }

            # 只有當路徑看起來像是檔案時才算 Hash
            if ($ExePath -and ($ExePath.EndsWith(".exe") -or $ExePath.EndsWith(".dll"))) {
                $FileHash = Get-FileHashSafe -FilePath $ExePath
            }
            # --------------------

            $obj = [PSCustomObject]@{
                Type            = "Win32"
                Name            = $Key.DisplayName
                Version         = if ($Key.DisplayVersion) { $Key.DisplayVersion } else { "Unknown" }
                Publisher       = if ($Key.Publisher) { $Key.Publisher } else { "Unknown" }
                InstallLocation = if ($ExePath) { $ExePath } else { "Unknown" }
                SHA256          = if ($FileHash) { $FileHash } else { "Not_Calculated" }
                UninstallString = $Key.UninstallString # 有助於識別 Package ID
            }
            $SoftwareList.Add($obj)
        }
    }
}

# ==========================================
# PART 2: Windows Store App (Appx)
# ==========================================
Write-Host "[INFO] 正在掃描 Windows Store App..." -ForegroundColor Green
# Store App 的執行檔通常被鎖定在 WindowsApps 資料夾，權限極嚴，
# 一般不建議計算 Hash (會Access Denied)，除非有 System 權限。
# 這裡主要提供 PackageFullName 作為唯一識別碼。

$StoreApps = Get-AppxPackage -AllUsers
foreach ($App in $StoreApps) {
    if ($App.IsFramework -eq $false -and $App.NonRemovable -eq $false) {
        $obj = [PSCustomObject]@{
            Type            = "StoreApp"
            Name            = $App.Name
            Version         = $App.Version
            Publisher       = $App.PublisherId
            InstallLocation = $App.InstallLocation
            SHA256          = "Protected_System_File" # Store App 難以直接 Hash
            UninstallString = $App.PackageFullName    # 用 PackageName 作為唯一識別
        }
        $SoftwareList.Add($obj)
    }
}

# ==========================================
# PART 3: 輸出結果
# ==========================================
$JsonOutput = $SoftwareList | ConvertTo-Json -Depth 2
return $JsonOutput
