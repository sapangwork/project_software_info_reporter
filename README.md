# Software Info Reporter Tool for Windows

[![PowerShell](https://img.shields.io/badge/Language-PowerShell-blue.svg)](https://microsoft.com/powershell)
[![Platform](https://img.shields.io/badge/Platform-Windows-orange.svg)](https://www.microsoft.com/windows)
[![License](https://img.shields.io/badge/License-MIT-green.svg)]()

這是一個基於 PowerShell 開發的高效能軟體資產盤點工具，專為 **資安檢測人員** 與 **系統管理員** 設計。

本工具旨在解決 Windows 環境下軟體盤點的碎片化問題，透過整合 **Registry 解析** 與 **Appx 模組**，一次性撈出 Win32 應用程式與 Microsoft Store App。除了基礎的版本資訊外，更內建 **智慧型雜湊計算 (Smart Hash Calculation)** 功能，自動解析執行檔路徑並計算 SHA256，產出的標準化 JSON 報告可直接對接 VirusTotal 或威脅情資平台 (TIP) 進行完整性比對。

---

## 🚀 主要功能 (Features)

- **全譜系掃描 (Full Spectrum Scanning)**: 完整覆蓋傳統 **Win32 應用程式** (掃描 HKLM/HKCU Registry) 與現代化 **Windows Store Apps** (Appx Packages)，不遺漏任何潛在資產。
- **高效能架構 (Performance First)**: 嚴格避開效能低下的 `Win32_Product` (WMI) 類別，改採直接讀取 Registry 與 File System，大幅縮短掃描時間並避免觸發 MSI 自我修復。
- **完整性驗證 (Integrity Verification)**: 內建 **SHA256 雜湊計算引擎**。針對 Win32 軟體，自動解析 `DisplayIcon` 或 `InstallLocation` 中的主執行檔，即使路徑包含參數或引號也能精準定位。
- **威脅情資就緒 (Threat Intel Ready)**: 輸出格式經過標準化設計 (包含 Name, Version, Publisher, SHA256)，可直接作為 Python 自動化腳本的輸入，進行 CVE 漏洞比對或惡意軟體掃描。
- **標準化 JSON 輸出**: 將異質來源 (Registry 字串 vs Appx 物件) 的資料正規化，統一輸出為嚴格定義的 JSON 格式，便於與 SIEM 或資產管理平台整合。

---

## 📋 前置需求 (Prerequisites)

1. **作業系統**: Windows 10 / 11 / Server 2016 / 2019 / 2022。
2. **PowerShell**: 建議使用 PowerShell 5.1 或以上版本。
3. **執行權限**: 必須以 **系統管理員 (Administrator)** 身分執行，以讀取 System Registry (HKLM) 與受保護的 WindowsApps 目錄。

---

## ⚙️ 系統設定 (Configuration)

在執行程式前，請確保 PowerShell 執行策略允許執行腳本：

1. 以系統管理員身分開啟 PowerShell。
2. 輸入以下指令以暫時放寬執行權限 (僅對當前視窗有效)：

    ```powershell
    Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process
    ```

---

## 🚀 使用說明 (Usage)

### 1. 部署工具

將腳本下載或複製至目標 Windows 主機：

```plaintext
C:\Temp\project_software_info_reporter\
```

### 2. 啟動程式 (基本掃描)

若僅需查看清單，可直接執行：

```powershell
cd C:\Temp\project_software_info_reporter
.\Get-SoftwareInventory.ps1
```

### 3. 匯出報告 (推薦)

建議將結果儲存為 JSON 檔案，以利後續透過 Python 進行 Hash 比對或資產分析：

```powershell
.\Get-SoftwareInventory.ps1 | Out-File -Encoding utf8 inventory_report.json
```

---

## 📂 輸出檔案結構

```plaintext
project_software_info_reporter/
├── Get-SoftwareInventory.ps1     # 主程式核心 (Core Script)
└── README.md                     # 說明文件
```

### JSON 輸出範例

```json
[
  {
    "Type": "Win32",
    "Name": "Google Chrome",
    "Version": "119.0.6045.160",
    "Publisher": "Google LLC",
    "InstallLocation": "C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe",
    "SHA256": "A1B2C3D4E5F6...",
    "UninstallString": "\"C:\\Program Files\\Google\\Chrome\\Application\\119.0...\\installer.exe\" --uninstall"
  },
  {
    "Type": "StoreApp",
    "Name": "Microsoft.WindowsCalculator",
    "Version": "11.2310.13.0",
    "Publisher": "8wekyb3d8bbwe",
    "InstallLocation": "C:\\Program Files\\WindowsApps\\Microsoft.WindowsCalculator...",
    "SHA256": "Protected_System_File",
    "UninstallString": "Microsoft.WindowsCalculator_11.2310.13.0_x64__8wekyb3d8bbwe"
  }
]
```

---

## 🔍 技術細節與限制 (Technical Details)

- **Hash 計算邏輯**:
  - **Win32 Apps**: 優先讀取 Registry 的 `DisplayIcon` 欄位，若無則嘗試 `InstallLocation`。程式會自動過濾路徑中的參數 (如 `/run`, `-silent`) 與引號，鎖定 `.exe` 或 `.dll` 進行 SHA256 計算。
  - **Store Apps**: 由於 WindowsApps 資料夾受 WRP (Windows Resource Protection) 保護且權限嚴格，工具會標記為 `Protected_System_File` 而不強行計算 Hash，建議改用 `PublisherId` 與 `Version` 進行白名單驗證。

- **檔案鎖定 (File Locking)**:
  若目標軟體正在執行且獨佔了檔案 (Exclusive Lock)，Hash 計算可能會回傳 `AccessDenied` 或 `Not_Calculated`，這是正常現象。

- **安裝日期**:
  - **Win32**: Registry 的日期格式混亂 (yyyyMMdd 或無紀錄)，工具會嘗試解析；若無紀錄則標示為 `Unknown`。
  - **Store Apps**: 以資料夾建立時間推算。

---

## ⚠️ 免責聲明 (Disclaimer)

本工具僅供安全性評估、資產盤點與合規稽核用途。在企業網絡中執行掃描前，請確保您已取得相關授權。作者不對因使用本工具造成的任何系統中斷或數據遺失負責。

---

## 📝 版本紀錄 (Version History)

- **v1.0.0 (Current)** - 2025-12-19
  - [發布] 初始版本發布。
  - [新增] 支援 Win32 與 Windows Store Apps 雙軌掃描。
  - [新增] 智慧型 Hash 計算：支援路徑正規化與 SHA256 輸出。
  - [優化] JSON 輸出格式：針對自動化工具優化欄位定義。

---

## 👥 作者 (Authors)

- **Sapang** - 專案開發與核心邏輯 (Core Developer)
- **Gemini** - AI 協作助手與程式優化 (AI Assistant)
