# LANovo 改造進度 — 2026-12-14（更新）

完整重刷步驟請看 **`D:\RTK_AI\RUNBOOK.md`**（含機型判斷、解鎖、刷機、LANovo、HA、疑難排解）。

## 重要更正：這台是 Lenovo Smart Display M10（SD-X501F），不是 blueberry

- 型號：Lenovo Smart Display M10（日本 ZA4T0001JP / **SD-X501F**），LANovo 代號 `m10`
- 面板：10.1 吋 **800×1280**（直向原生），觸控 `goodix-ts`
- 原本照 XDA 刷 blueberry（非日版、SD-X701B）的 Android 8.1 Debug 韌體 5307861：
  - **觸控偏移**（goodix DT 參數被設成 800×1200，實際回報到 1275，越靠邊越偏）
  - **相機完全不能用**（log：`mtkcamera: opening 1920x1080@30: the camera refused`）
  - 音效等其他硬體也可能異常
  - `ro.oem.product.model` 顯示成 10 吋 blueberry

## 已完成的修正

1. 改用 SD-X501F 專用韌體（社群整理，v1.1）：
   `https://github.com/daivietpda/SD-X501F-firmware/releases/tag/v1.1`
   下載 `SD-X501F-5459842-Android8.1-root-slot-A.zip`（SHA256 `5cfe3aab…f5149`），
   解壓到 `C:\RTK_AI\sdx501f\pkg\`，`flash-all.bat --verify-only` 已通過 14 張映像。
2. 以 fastboot 刷入 slot A 的 14 張 `_a` 映像（原套件設計用 EDL，fastboot 等效）：
   boot/system/vendor/vbmeta/modem/bluetooth/dsp/oem/aboot/cmnlib/devcfg/rpm/sbl1/tz
   然後 `fastboot set_active a`、`fastboot reboot`。
3. 驗證結果（正確）：
   - goodix 觸控參數：`[id x y w p]<11 800 1280 1024 1024>` → 觸控映射應已修正
   - `ro.oem.product.model = Lenovo Smart Display M10`
   - `ro.build.version.incremental = 5459842`、Things `1.1.0`、userdebug
   - bootloader `unlocked: yes`、`avb-locked: 0`、`ro.boot.veritymode=disabled`
4. 重裝 LANovo 0.0.12（`lanovo install`，需跳過已完成的 boot patch）：
   - 名稱 `LANOVO#2`、lanovod 執行中、GUI `size=1280x800`
   - ESPHome API 監聽 `:6053`

## 目前網路狀態

- 連上 `FeiNick_35-3_IOT`（2.4GHz；`FeiNick_35-3_5G` 掃描不到）
- IP `192.168.100.179`（與 PC 同網段），port 6053 可達
- 注意：`lanovo install --ssid FeiNick_35-3_5G` 會 45 秒後失敗（掃不到），
  但裝置會用 /data 裡已存的 `FeiNick_35-3_IOT` 設定自動連上；
  DHCP 由 lanovod 提供，若重開後沒 IP，`setprop ctl.restart lanovod` 一次即可。

## 繁體中文語系（2026-12-18）

- 新增 `zh-TW.yaml`（libcountertop `pkg/say/messages/`，2,437 條）並本地化時鐘日期
  （`clockview/reading.go`：`12月18日 星期五`、`上午/下午`）。
- 以自訂 lanovod（`D:\RTK_AI\lanovod-zh`，go build linux/arm，無 payload tag）部署到
  HUA08MAK；`state.json` 的 `screen.language = "zh-TW"`。
- 截圖確認中文字型正常、日期為繁體中文。語音 `.sentence` 規則仍為英文（本地 `pkg/voice`
  沒有中文解析，使用者表示不需要語音）。
- 檔案：`translations/zh-TW.yaml`、建置步驟見 RUNBOOK 第 10 節。

## 音量（2026-12-18）

- 回報音量太小 → 檢查 `/data/misc/lanovo/state.json`：`volume.main = 30`（LANovo 預設 40），
  其他串流（media/alerts/voice/feedback）都是 100。
- 將 `main` 改為 `100` 並 `setprop ctl.restart lanovod` → 使用者確認正常。
- 結論：**設定值問題**，不是硬體/M10 韌體問題，不需要回報上游或改韌體。
  （LANovo 的 Qualcomm 喇叭路徑沒有硬體音量控制，軟體上限就是 100%；調到 100 即為最大。）

## 0.0.14-dev 更新後找回中文化（2026-12-19）

- 裝置更新到 `0.0.14-dev.1797649762`（`/system/bin/lanovod` 的 sha256 與該 release asset 一致；
  dev 通道），官方版沒有 zh-TW → 介面變回英文，`state.json` 的 `language` 仍是 `zh-TW`。
- 以同版本重建自訂 lanovod：
  - LANovo tag `0.0.14-dev.1797649762`（其 libcountertop 綁 `1f853fdfd1d7`）
  - 本地 libcountertop 分支 `m10-0.0.14-dev`（commit `ff6fa14`）：PR #39 的 `zh-TW.yaml`（含 main 新增的 5 條）
    + PR #40 的語言中立時鐘本地化（commit `e356ea9`）+ zh-TW 時鐘字串
    （`common.month.*` = `1月`…`12月`、`clock.reading.date`、`am`/`pm`）
  - 產物 `D:\RTK_AI\lanovod-zh-0.0.14`（Version `0.0.14-dev.1797649762-zhTW`，linux/arm，無 payload tag）
- 部署：`setprop ctl.stop lanovod` → `blockdev --setrw /dev/block/bootdevice/by-name/system_a` →
  `mount -o remount,rw /` → push 到 `/system/bin/lanovod` → `chmod 755; restorecon` →
  `mount -o remount,ro /` → `setprop ctl.start lanovod`
- 備份：官方原檔 `D:\RTK_AI\lanovod-0.0.14-official`、裝置 `/data/local/tmp/lanovod.official.bak`
- 驗證：截圖（`display_zh_0014b.png`）設定頁為繁體中文、版本列 `0.0.14-dev.1797649762-zhTW`、
  `init.svc.lanovod=running`、IP 192.168.100.179。
- ⚠ 上游 PR 合併前，按 UI 更新會再被官方版覆蓋（channel 目前是 `dev`）；更新後要重新做上面的
  重建與替換。

## 上游 PR（2026-12-19）

- 維護者 ygelfand 在 PR #39 回覆：clock 本地化要拆出去，不要用 `if chinese()`，要用語言中立
  的方式；並確認 zh-TW 翻譯是否由繁體中文母語人士校對。
- 已處理：
  - PR #39（`zh-tw-upstream`）rebase 到上游 main `271f4df`，只留 `pkg/say/messages/zh-TW.yaml`
    （補上 main 新增的 5 條 doorbell/music 字串），`go test ./pkg/say` 通過。
  - 另開 PR #40（`clock-reading-locale`）：`clockview.Read` 的日期順序、星期/月份名稱、
    上午/下午改由訊息目錄提供（`clock.reading.date`/`am`/`pm`、`common.month.*`，
    重用 `common.day.*`），de/it/nl/vi 一併補翻譯。
  - 已回覆 PR #39，確認翻譯由繁體中文母語人士（本人）校對。
- 待辦：兩個 PR 有合併順序相依（新增字串要由後合併的那個補齊）。等 PR #40 合併後，
  把 zh-TW 的時鐘字串補進 PR #39：`common.month.jan..dec` = `1月`…`12月`、
  `clock.reading.date: '{{.Month}}{{.Day}}日 {{.Weekday}}'`、`clock.reading.am`/`pm` = `上午`/`下午`。

## 待確認 / 待辦

- [ ] 使用者實測觸控是否已準（重點：四角與中央）
- [ ] 相機、喇叭、麥克風、按鍵實測（M10 韌體 README 提到部分版本喇叭無聲、相機轉向）
- [ ] Home Assistant：LANovod 的 dashboard helper 出現
      `homeassistant: that user is not allowed on device screens` —
      需安裝 EchoLocal 整合（HACS）並在設定裡允許一個 HA 使用者供裝置螢幕使用；
      另在該裝置的 ESPHome 整合選項打開
      「Allow the device to perform Home Assistant actions」。
- [ ] 第一台（HUA08MSF，實際型號待確認）尚未改造

## 工具位置

- `D:\RTK_AI\lanovo.exe`（0.0.12）
- `D:\RTK_AI\tools\platform-tools`（adb/fastboot 37.0.3）
- `D:\RTK_AI\tools\zadig-2.9.exe`（WinUSB 驅動；18D1:D00D 需在裝置鍵的
  `DeviceInterfaceGUIDs` 加入 `{F72FE0D4-CBCB-407D-8814-9ED673D0DD6B}`）
- `C:\RTK_AI\sdx501f\`（SD-X501F 韌體與解壓包）
- 日誌：`D:\RTK_AI\lanovo_install*.log`、`C:\RTK_AI\sdx501f\...\README.md`

## 重做流程（摘要）

1. 進 fastboot：拔電、按住音量－、插電 10–15 秒。
2. （若尚未解鎖）ATBU challenge-response 解 AVB，再 `fastboot flashing unlock`。
3. 刷 SD-X501F slot A 的 14 張映像 → `set_active a` → reboot。
4. `lanovo install --serial <序號> --name "<名稱>" --ssid "<SSID>" --password "<密碼>" --yes --reboot`
   （SSID 請用掃得到的；5G 那組掃不到）
5. HA 端：ESPHome 整合 + EchoLocal 允許使用者 + 打開 device actions。

Wi-Fi 密碼不寫在此檔。
