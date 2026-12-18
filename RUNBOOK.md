# LANovo 重刷 Runbook（Lenovo Smart Display）

最後更新：2026-12-14。適用於把 Lenovo Smart Display 改造成 LANovo。
重刷前先看「0. 確認機型」——**刷錯韌體會造成觸控偏移、相機/音效異常**（已實際遇過）。

---

## 0. 先確認機型（最重要）

| 機型 | 代號 | 面板 | 辨識方式 |
|---|---|---|---|
| Smart Display M10（日本 ZA4T0001JP） | `m10` / **SD-X501F** | 10.1 吋 **1280×800** | 面板貼紙 ZA4T0001JP；`cat /sys/class/graphics/fb0/modes` → `800x1280`；觸控 `goodix-ts`；正確韌體下 `getprop ro.oem.product.model` = `Lenovo Smart Display M10` |
| Smart Display 10 | `blueberry` / SD-X701B | 10.1 吋 **1920×1200** | `fb0/modes` → `1200x1920`；好幾台藍牙/Wi-Fi 子型號 |
| Smart Display 8 | `amber` / SD-8501F | 8 吋 1280×800 | `fb0/modes` → `800x1280`，但觸控通常是 `himax-touchscreen` / `Elan Touchscreen`（不是 goodix） |
| Smart Display 7 | `ivy` | 7 吋 1024×600 | `fb0/modes` → `1024x600` |

- 不確定時，先進 fastboot 讀 `fastboot getvar all`（看 `product`、`at-attest-uuid`），或開機後讀上面幾項。
- **M10 絕對不要刷 blueberry（非日版）的 XDA Debug 韌體**：能開機，但實測會
  1. **觸控偏移**：goodix 上限被設定成 800×1200，但這台實際回報到 1275，越靠邊越偏；
  2. **相機完全不能用**：log 出現 `mtkcamera: opening 1920x1080@30: the camera refused`；
  3. 音效等其他硬體也可能異常。
  M10 一定要用下面 SD-X501F 專用韌體。

---

## 1. 工具與檔案位置（本機）

- `D:\RTK_AI\lanovo.exe` — LANovo 0.0.12（Windows x86_64）
- `D:\RTK_AI\tools\platform-tools\` — adb / fastboot 37.0.3（含 mke2fs.exe）
- `D:\RTK_AI\tools\zadig-2.9.exe` — WinUSB 驅動安裝工具
- `C:\RTK_AI\sdx501f\` — SD-X501F 韌體原始 zip 與解壓後的 14 張映像
- `D:\RTK_AI\STATUS.md` — 已完成那台的狀態
- 日誌：`D:\RTK_AI\lanovo_install*.log`、`D:\RTK_AI\firmware\flash.log`

Python 3 已安裝（3.13）。adb/fastboot 都可用完整路徑呼叫；要跑 `.bat` 前把
`D:\RTK_AI\tools\platform-tools` 加進 PATH。

---

## 2. Windows 驅動（只有第一次需要）

1. 裝置在 fastboot 模式時會是 `USB\VID_18D1&PID_D00D`（介面名稱 `fastboot`）。
2. 用 Zadig：`Options → List All Devices`，選 `Android`，Driver 選 `WinUSB`，按 `Install Driver`。
3. 在裝置鍵加入 LANovo/adb 用的介面 GUID（REG_MULTI_SZ），再重啟裝置：
   ```powershell
   $p='HKLM:\SYSTEM\CurrentControlSet\Enum\USB\VID_18D1&PID_D00D\<序號>\Device Parameters'
   $guids=@('{E6C633B6-87EF-4594-9E3C-DDBC5303D0A2}','{F72FE0D4-CBCB-407D-8814-9ED673D0DD6B}','{A5DCBF10-6530-11D2-901F-00C04FB951ED}')
   Set-ItemProperty -Path $p -Name DeviceInterfaceGUIDs -Value $guids -Type MultiString
   pnputil /restart-device 'USB\VID_18D1&PID_D00D\<序號>'
   ```
4. 刷完機、裝置變成 `18D1:4EE7`（Android Composite ADB Interface）時，Windows 會用
   官方 Google 驅動（本機已裝 oem112.inf）——adb 直接可用，不需要再調。

檢查：`fastboot devices` 應列出 `<序號> fastboot`；`adb devices` 應列出 `<序號> device`。

---

## 3. 進入 fastboot

1. 拔掉電源。
2. 按住機身音量 **－** 鍵。
3. 插上電源，持續按住 10–15 秒（開進 fastboot 很慢是正常的）。
4. `fastboot devices` 確認。

---

## 4. 解鎖（若 `fastboot getvar unlocked` 不是 yes）

> 會清資料。Bootloader 與 AVB 是分開的：`unlocked`（bootloader）與 `avb-locked`（AVB/DM-verity）。

```powershell
$fb='D:\RTK_AI\tools\platform-tools\fastboot.exe'
# 1) AVB challenge
& $fb oem at-get-vboot-unlock-challenge
& $fb get_staged 'D:\RTK_AI\challenge.bin'
# 2) 用 ATBU 的公開 API 換簽章憑證（伺服器端有 amber/blueberry/cube/ivy 的憑證）
$body=[IO.File]::ReadAllBytes('D:\RTK_AI\challenge.bin')
$r=Invoke-WebRequest 'https://android-things-unlocker.vercel.app/api/v1/unlock_challenge' -Method Post -Body $body -ContentType 'application/octet-stream'
$r.Headers['X-Matched-Credential-Set']   # 例如 blueberry
[IO.File]::WriteAllBytes('D:\RTK_AI\unlock_credential.bin', $r.RawContentStream.ToArray())
# 3) 套用
& $fb stage 'D:\RTK_AI\unlock_credential.bin'
& $fb oem at-unlock-vboot
& $fb flashing unlock
& $fb reboot-bootloader
& $fb getvar unlocked      # 應為 yes
& $fb getvar avb-locked    # 應為 0
```

注意：
- 這次 M10（HUA08MAK）的 challenge 產品雜湊剛好對到 **blueberry** 憑證而成功。
  如果另一台的雜湊對不到（API 回 404），代表公開站沒有該機型的憑證，需要另外的 unlock 憑證。
- `fastboot flashing unlock` 回「already unlocked」時，重開 bootloader 後再查一次 `getvar unlocked`。

---

## 5. 刷韌體

### A. M10（SD-X501F）— 用專用韌體

來源：https://github.com/daivietpda/SD-X501F-firmware/releases/tag/v1.1
- 檔名：`SD-X501F-5459842-Android8.1-root-slot-A.zip`
- SHA-256：`5cfe3aab6a31d8c065edbe6ee542a430e323d1c85ad35ed2b20d461af0df5149`
- 本機：`C:\RTK_AI\sdx501f\pkg\SD-X501F-5459842-Android8.1-root-slot-A\`

驗證（不接裝置）：
```powershell
Set-Location 'C:\RTK_AI\sdx501f\pkg\SD-X501F-5459842-Android8.1-root-slot-A'
.\flash-all.bat --verify-only     # 應顯示 Verified 14 slot A images
```
（本機有 `NoDefaultCurrentDirectoryInExePath=1`，命令前要加 `.\`）

原套件設計用 EDL（pyserial + QDLoader 9008）；bootloader 已解鎖時可直接用 fastboot 刷同樣映像：
```powershell
$fb='D:\RTK_AI\tools\platform-tools\fastboot.exe'
$dir='C:\RTK_AI\sdx501f\pkg\SD-X501F-5459842-Android8.1-root-slot-A'
foreach($p in 'boot_a','system_a','vendor_a','vbmeta_a','modem_a','bluetooth_a','dsp_a','oem_a','aboot_a','cmnlib_a','devcfg_a','rpm_a','sbl1_a','tz_a'){
  & $fb flash $p (Join-Path $dir ($p+'.img'))
}
& $fb set_active a
& $fb reboot
```
> `oem_bootloader` 刻意不刷（套件也排除）。**不要重新上鎖 AVB**（vbmeta_a 未重簽）。

刷完驗證：
```powershell
Get-Content 'C:\RTK_AI\sdx501f\...\README.md'   # 套件說明
adb shell 'dmesg | grep "touch input parameters"'  # 應為 <11 800 1280 1024 1024>
adb shell getprop ro.oem.product.model              # Lenovo Smart Display M10
```

### B. 標準 10 吋 blueberry / 8 吋 amber — XDA 韌體

來源：XDA 討論串（deadman96385）內的 `jasper-blueberry_Prod-MSM8x53_2089_8.12.3+debug.1.1.0.5307861_development_build.zip`
（本機曾下載過，已刪除；需要時重新下載）。
解壓後在資料夾內：
```powershell
$env:PATH='D:\RTK_AI\tools\platform-tools;'+$env:PATH
cmd /c cd /d <解壓資料夾> && .\flash-all.bat
```
（同樣要 `.\`。腳本會刷雙槽、format userdata、reboot。AVB unlocked 時會通過它的檢查。）

---

## 6. 安裝 LANovo

```powershell
$env:PATH='D:\RTK_AI\tools\platform-tools;'+$env:PATH
.\lanovo.exe check --serial <序號>
.\lanovo.exe install --serial <序號> --name "<名稱>" --ssid "<SSID>" --password "<密碼>" --yes --reboot
```

- 名稱之後改會被 HA 視為新裝置，一次取好。
- Wi-Fi 請用裝置掃得到的 SSID；本機環境 `FeiNick_35-3_5G` 掃不到，只有 `FeiNick_35-3_IOT`。
  若 /data 已有存過的網路，裝置會自動連上；`--ssid` 給了掃不到的 SSID 時，
  安裝會在 45 秒後印 `✗ wpa: did not join ...`，但後續仍可用（非致命）。
- 安裝會重開 2–3 次，USB 保持插著。`install` 可重跑，會跳過已完成步驟。

驗證：
```powershell
.\lanovo.exe check --serial <序號>      # 全部 ok / ready
adb -s <序號> shell 'getprop init.svc.lanovod; ip -4 addr show wlan0'
# 螢幕應顯示時鐘/媒體畫面；Wi-Fi 有 192.168.100.x 時 :6053 可達
```

---

## 7. Home Assistant

1. 手機掃螢幕上的 QR，或在 HA「設定 → 裝置與服務 → 新增整合 → ESPHome」輸入
   `<IP>:6053`。首次會自動設定金鑰（不需密碼）。
2. 在該裝置的 ESPHome 整合 **選項** 打開
   **Allow the device to perform Home Assistant actions**。
3. 要用 HA 儀表板／Tessera：安裝 **EchoLocal**（HACS），在整合 Configure 裡
   把一個 HA 使用者加入「Users device screens may show dashboards as」。
   沒設定時 log 會出現：
   `helper stopped helper="dashboard page" err="homeassistant: that user is not allowed on device screens"`。

---

## 8. 疑難排解（這次實際遇到）

- **螢幕全黑、沒有 IP、GUI 沒起**：
  多半是 lanovod 卡在啟動或 supplicant 狀態異常。先 `getprop init.svc.lanovo_wpa`、
  `getprop init.svc.lanovod`。必要時：
  ```powershell
  adb shell 'setprop ctl.restart lanovod'
  ```
  實測重啟 lanovod 後 DHCP 與 GUI 就正常（`gui: running size=1280x800`）。
- **wpa 卡在 restarting**：等它重啟；或用
  `setprop ctl.start lanovo_wpa`，確認 `/data/misc/wifi/sockets` 存在。
- **`lanovo install` 卡住不返回**：若卡在 `setprop ctl.start lanovo_wpa`（已知情況），
  直接重開機後重跑 install。
- **刷 blueberry（非日版）韌體到 M10 的症狀**：觸控越靠邊越偏（`goodix ... 800 1200`）、
  相機完全不能用（log：`the camera refused`），可能還有音效異常 → 改刷第 5 節 A 的專用韌體。
- **Windows 上 flash-all.bat「not recognized」**：本機 `NoDefaultCurrentDirectoryInExePath=1`，
  用 `.\flash-all.bat` 或 `cmd /c cd /d <dir> && .\flash-all.bat`。
- **fastboot 看不到裝置**：確認 PID 是 `18D1:D00D`（fastboot 介面）且 WinUSB 已綁、
  DeviceInterfaceGUIDs 含 `{F72FE0D4-...}`。

---

## 9. 備份與風險

- 本次沒有保留 M10 原廠分區備份（原機已先被刷成 blueberry）。如之後重做，
  建議先用 daivietpda 的 EDL 腳本 `--backup-dir` 備份目標分區（需要 QDLoader 9008 驅動 + pyserial）。
- 不要把 AVB 重新上鎖（尤其刷了非原簽章映像時），可能無法開機。
- 各機型都可用 fastboot/EDL 重刷恢復。

---

## 10. 繁體中文語系（自訂 lanovod build）

LANovo 0.0.12 內建 en/de/it/nl/vi，沒有中文。做法：

1. 在 `libcountertop/pkg/say/messages/` 放入 `zh-TW.yaml`（本 repo 的 `translations/zh-TW.yaml`，
   對齊 0.0.12 的 libcountertop commit `61a2eb9`；2,437 條字串，`.sentence` 語音語法與
   `.example` 保留英文）。
2. 日期字串在地化：`libcountertop/pkg/display/clockview/reading.go` 的 `Read()` 原本硬編碼
   `at.Format("Monday, 2 January")` 與 `PM`。對 `zh*` 語系改成 `12月18日 星期五` 與 `上午/下午`。
3. 在 LANovo 加入 replace 並交叉編譯（不需 payload tag，裝置上的 native parts 已存在）：
   ```powershell
   cd D:\RTK_AI\LANovo
   go mod edit -replace github.com/ygelfand/libcountertop=../libcountertop
   $env:GOOS='linux'; $env:GOARCH='arm'; $env:GOARM='7'; $env:CGO_ENABLED='0'
   go build -ldflags "-s -w -X github.com/ygelfand/LANovo/internal/layout.Version=0.0.12-zhTW" -o D:\RTK_AI\lanovod-zh ./cmd/lanovod
   ```
4. 安裝到裝置（lg 選擇 繁體中文）：
   ```powershell
   .\lanovo.exe install --binary D:\RTK_AI\lanovod-zh --serial <序號> --name "<名稱>" --ssid "<SSID>" --password "<密碼>" --yes --reboot
   ```
   語言也可直接改 `/data/misc/lanovo/state.json` 的 `"screen": { "language": "zh-TW" }`，
   再 `adb shell setprop ctl.restart lanovod`。
5. 驗證：`adb exec-out screencap -p > screen.png` 應看到中文（CJK 字型 0.0.12 已內建）。

注意：日後若用官方新版 `lanovo install` 更新，會覆蓋成官方 lanovod（沒有 zh-TW）；
需要保留 `D:\RTK_AI\lanovod-zh` 或重做上面的 build。`go test ./pkg/say` 可用來驗證
「每語言涵蓋完整字串＋佔位符一致」；`pkg/display/clockview` 在 Windows 上無法跑測試
（相依的 surface 套件是 Linux syscall），用 `GOOS=linux GOARCH=arm go build` 檢查編譯。
