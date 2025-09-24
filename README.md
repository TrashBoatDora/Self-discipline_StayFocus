# 自律助手 (Self-Discipline StayFocus)

一套完整的 Windows 程式與網站時間限制工具，幫助您控制遊戲與娛樂網站的使用時間，提升自律能力。

## 功能特色

### 程式限制
- 可自訂要限制的程式清單（如遊戲、社交軟體等）
- 支援時段限制（如晚上10點到早上7點禁用）
- 支援每日總時長限制（如每天最多2小時）
- 自動監控並強制關閉超時或禁用時段的程式

### 網站封鎖
- 可自訂要封鎖的網站清單（如 YouTube、Facebook 等）
- 透過修改 hosts 檔案實現封鎖
- 支援與程式限制相同的時段和時長控制

### 使用統計
- 詳細記錄每日程式使用時間
- 視覺化顯示使用統計和剩餘時間
- 支援歷史記錄查看

### 彈性設定
- 圖形化設定界面，操作簡單直覺
- 可調整監控間隔
- 支援啟用/停用特定限制功能

## 檔案結構

```
Self-discipline_StayFocus/
├── 啟動設定界面.bat        # 開啟設定界面
├── 查看統計.bat           # 查看使用統計
├── 設定監控.bat           # 設定系統監控（需管理員權限）
├── 測試監控.bat           # 測試監控功能
├── config/
│   └── settings.json      # 主要設定檔
├── scripts/
│   ├── Monitor.ps1        # 核心監控腳本
│   ├── ShowStats.ps1      # 統計查看腳本
│   └── Setup-Scheduler.ps1 # 工作排程器設定腳本
├── ui/
│   └── SettingsUI.ps1     # 圖形化設定界面
└── logs/
    ├── daily_usage.json   # 每日使用記錄
    └── monitor.log        # 監控日誌
```

## 快速開始

### 1. 首次設定

1. 設定限制項目
   - 雙擊 `啟動設定界面.bat`
   - 在「程式限制」分頁中新增要限制的程式
   - 在「網站限制」分頁中新增要封鎖的網站
   - 在「時間設定」分頁中配置限制條件

2. 啟動監控
   - 雙擊 `設定監控.bat`（需要以系統管理員身分執行）
   - 系統會自動建立 Windows 工作排程器任務
   - 監控將在背景持續運行

### 2. 日常使用

- **查看統計**: 執行 `查看統計.bat` 查看今日使用情況
- **修改設定**: 執行 `啟動設定界面.bat` 調整限制設定
- **測試功能**: 執行 `測試監控.bat` 檢查監控是否正常運作

## 詳細設定說明

### 程式限制設定

1. **新增程式**
   - 程式名稱：顯示用的名稱（如「英雄聯盟」）
   - 執行檔名：實際的 exe 檔名（如「League of Legends.exe」）

2. **尋找執行檔名**
   - 開啟工作管理員
   - 啟動要限制的程式
   - 在「詳細資料」分頁中找到對應的 .exe 檔名

### 時間限制設定

1. **時段限制**
   - 設定禁用的時間範圍（如 22:00 - 07:00）
   - 支援跨日設定
   - 在禁用時段內，所有被監控的程式和網站都會被封鎖

2. **每日時長限制**
   - 設定每天最多可使用的小時數
   - 超過限制後，當天剩餘時間內會自動封鎖
   - 每日 00:00 自動重置計時

## 進階操作

### 手動管理工作排程器

```powershell
# 查看任務狀態
Get-ScheduledTask -TaskName "SelfDisciplineMonitor"

# 手動啟動監控
Start-ScheduledTask -TaskName "SelfDisciplineMonitor"

# 停止監控
Stop-ScheduledTask -TaskName "SelfDisciplineMonitor"

# 移除監控任務
Unregister-ScheduledTask -TaskName "SelfDisciplineMonitor" -Confirm:$false
```

### 緊急解除封鎖

如果需要緊急解除網站封鎖：

1. 以系統管理員身分開啟 PowerShell
2. 執行：`notepad C:\Windows\System32\drivers\etc\hosts`
3. 刪除包含 `# SelfDiscipline Block Start` 到 `# SelfDiscipline Block End` 之間的所有行
4. 儲存檔案
5. 執行：`ipconfig /flushdns`

## 注意事項

### 系統需求
- Windows 10/11
- PowerShell 5.1 或更高版本
- 系統管理員權限（用於修改 hosts 檔案和設定排程器）

### 使用限制
- 網站封鎖透過 hosts 檔案實現，技術熟練的使用者可能會繞過
- 程式限制透過強制關閉程序實現，某些程式可能會自動重啟
- 建議搭配自律意志使用，作為輔助工具而非絕對限制

### 安全性
- 所有資料儲存在本機，不會上傳到網路
- 不包含惡意程式碼，可以安全使用
- 建議定期備份設定檔案

### 注意事項（hosts 寫入失敗排查）

- 本工具封鎖網站是透過自動修改 Windows hosts 檔案實現。
- 若遇到「hosts 檔案無法自動寫入」或「網站未被封鎖」：
  1. 請優先檢查是否有防毒軟體（如 F-Secure、Avast、Norton 等）啟用 hosts 保護，這類防毒常會靜默攔截自動修改。
  2. 請確認 hosts 檔案權限，SYSTEM 與 Administrators 需有完全控制權限，且檔案屬性不可唯讀。
  3. Windows Defender 的「受控資料夾存取」也可能阻擋 hosts 寫入，可於「病毒與威脅防護」→「勒索軟體防護」中暫時關閉測試。
  4. 若在乾淨的虛擬機測試一切正常，則主機問題多半來自上述外部保護機制。
- 本工具已內建 hosts 寫入驗證，若寫入失敗會自動記錄錯誤於 monitor.log，請依 log 訊息排查。

## 故障排除

### 常見問題

1. **無法修改 hosts 檔案**
   - 確保以系統管理員權限執行
   - 檢查防毒軟體是否阻止修改 hosts 檔案

2. **程式無法被關閉**
   - 確認執行檔名稱正確
   - 某些程式可能有防護機制，需要特殊處理

3. **監控沒有運作**
   - 檢查工作排程器中是否有 "SelfDisciplineMonitor" 任務
   - 執行 `測試監控.bat` 檢查腳本是否正常

4. **設定界面無法開啟**
   - 檢查 PowerShell 執行原則
   - 執行：`Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser`

## 更新日誌

### v1.0.0 (2025-09-18)
- 首次發布
- 完整的程式和網站限制功能
- 圖形化設定界面
- 自動監控和統計功能

### 2025/09/19 重大更新內容
## 2025/09/19 重大更新內容

### 監控重設自動重置狀態
- 執行「設定監控.bat」時，會自動重置 daily_usage.json，避免舊狀態誤判導致網站無法重新封鎖。

### 設定界面擴充
- 設定界面（SettingsUI.ps1）可直接新增/移除要封鎖的程式與網站，無需手動編輯設定檔。

### hosts 寫入失敗排查與白名單教學
- 若遇到網站無法封鎖，請將本專案資料夾與 hosts 檔案加入防毒軟體白名單：
   1. 專案資料夾：`d:\ReturnCS\MyCodes\Self-discipline_StayFocus\`
   2. hosts 檔案：`C:\Windows\System32\drivers\etc\hosts`
   3. PowerShell 程式：`C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe`
   詳細設定方式請參考各防毒軟體官方說明。

----

## 授權條款

本專案採用 MIT 授權條款，您可以自由使用、修改和分發此程式。

## 貢獻

歡迎提交 Issue 和 Pull Request 來改善這個專案！

---

免責聲明: 此工具僅作為自律輔助使用，無法完全阻止有決心的使用者繞過限制。請配合個人意志力使用以達到最佳效果。