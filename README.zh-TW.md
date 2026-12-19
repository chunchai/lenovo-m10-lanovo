# Lenovo Smart Display M10 + LANovo — 實作筆記

**English: [README.md](README.md)**

把 **Lenovo Smart Display M10（ZA4T0001JP / SD-X501F，LANovo 代號 `m10`）** 改造成
本地端 [Home Assistant](https://www.home-assistant.io/) 顯示器的實作筆記、刷機流程與輔助腳本，
使用 [LANovo](https://github.com/ygelfand/LANovo)。

本 repo 只包含文件與腳本，刻意**不包含**韌體映像、工具執行檔或任何憑證。

<p align="center">
  <img src="assets/m10-lanovo.webp" alt="Lenovo Smart Display M10 顯示 LANovo 繁體中文時鐘畫面" width="360">
</p>
<p align="center"><em>Lenovo Smart Display M10 執行 LANovo（SD-X501F 專用韌體、繁體中文介面）。</em></p>

## 這台裝置是什麼

| | |
|---|---|
| 型號 | Lenovo Smart Display M10（日本 ZA4T0001JP） |
| 主板代號 | `m10` — LANovo 辨識為 **SD-X501F** |
| 面板 | 10.1 吋，1280 × 800（原生直向 800 × 1280） |
| 觸控 | `goodix-ts` |
| SoC | Qualcomm msm8x53（Android Things 8.1，API 27） |

M10 **不是**一般版的 Smart Display 10（`blueberry`、SD-X701B、1920 × 1200）。刷通用（非日版）
blueberry 的 Android 8.1 Debug 韌體雖然可以開機，但會留下兩個問題：

- **觸控偏移**：Goodix 觸控上限被設成 800 × 1200，但這台實測會回報到 ~1275；LANovo 用錯的
  最大值換算，越靠螢幕邊緣偏移越大。
- **相機完全不能用**：log 出現 `mtkcamera: opening 1920x1080@30: the camera refused`；
  音效行為也可能異常。

**請改用 SD-X501F 專用韌體：**
[daivietpda/SD-X501F-firmware](https://github.com/daivietpda/SD-X501F-firmware/releases)
（`SD-X501F-5459842-Android8.1-root-slot-A.zip`，build 5459842，SHA-256
`5cfe3aab6a31d8c065edbe6ee542a430e323d1c85ad35ed2b20d461af0df5149`）。

## 已驗證可用的狀態

- Bootloader 已解鎖、AVB 已解鎖（`avb-locked: 0`）、dm-verity 已停用
- Android Things 8.1 build **5459842** / Things 1.1.0，`ro.oem.product.model` =
  `Lenovo Smart Display M10`
- 刷入正確韌體後 Goodix 參數：`800 1280`
- LANovo 0.0.12：lanovod 執行中、GUI 解析度 1280 × 800、ESPHome native API 埠 6053
- 已連上 Wi-Fi 並取得 DHCP 位址，Home Assistant 可連到裝置

## 韌體備份

本機使用的 SD-X501F rooted slot A 套件備份放在這個 private repo 的
[firmware-sd-x501f-v1.1 release](https://github.com/chunchai/lenovo-m10-lanovo/releases/tag/firmware-sd-x501f-v1.1)
附件中，附 SHA-256 校驗檔。這是 [daivietpda](https://github.com/daivietpda/SD-X501F-firmware)
發佈的第三方韌體，僅作為裝置持有者的復原備份；來源、雜湊與注意事項見 release notes。

## 文件

- **[RUNBOOK.md](RUNBOOK.md)** — 完整重刷流程（繁體中文）：辨識機型、進入 fastboot、
  AVB/bootloader 解鎖（ATBU challenge-response）、用 fastboot 刷 SD-X501F 映像、
  安裝 LANovo、Home Assistant 設定，以及過程中遇到的坑。
- **[STATUS.md](STATUS.md)** — 已改造這台的狀態與待辦事項。

## 腳本

所有腳本都用完整路徑或相對於 repo 解析路徑，且不包含任何憑證。

- `scripts/check-device.ps1` — 透過 adb 印出型號、面板模式、Goodix 參數、LANovo 服務狀態與 IP。
- `scripts/unlock-atbu.ps1` — 對公開的 Android Things Unlocker API 做 AVB challenge-response
  解鎖，接著執行 `fastboot flashing unlock`。
- `scripts/flash-sdx501f.ps1` — 用 fastboot 刷入 SD-X501F 套件的 14 張 `_a` 映像並設 slot A 為 active。
- `scripts/install-usb-driver.ps1` — 在 Windows 為 `18D1:D00D` 加入 adb/fastboot 所需的
  裝置介面 GUID（WinUSB 驅動本身用 [Zadig](https://github.com/pbatard/libwdi) 安裝）。

## 繁體中文（zh-TW）介面

LANovo 0.0.12 內建 en/de/it/nl/vi 的介面字串，沒有繁體中文。`translations/zh-TW.yaml`
是對齊 0.0.12 libcountertop 鍵集（2,437 條）的繁體中文目錄；放進
`libcountertop/pkg/say/messages/` 並重新編譯 lanovod 後，語言選單就會出現 **繁體中文**。

時鐘日期與 12 小時制前綴原本在 `libcountertop/pkg/display/clockview/reading.go` 對所有語系都硬編碼
英文。上游的改法改為語言中立：日期排列順序、星期/月份名稱與上午/下午都改由 `say` 訊息目錄提供
（`clock.reading.date` 範本，帶 `Weekday`/`Day`/`Month`；`common.day.*`、`common.month.*`、
`clock.reading.am`/`pm`），zh-TW 只需要語系目錄、不需要程式碼分支。裝置端 0.0.12 的建置仍沿用
`RUNBOOK.md` 第 10 節原本的 `zh*` patch；編譯與部署指令見該節。

語音命令語法（`.sentence` 條目）刻意保留英文，`pkg/voice` 的本地時間/語音解析目前也還沒有中文。

上游 PR：

- https://github.com/ygelfand/libcountertop/pull/39 — zh-TW 訊息目錄（branch `zh-tw-upstream`，
  已 rebase 到 main `271f4df`）
- https://github.com/ygelfand/libcountertop/pull/40 — 改由訊息目錄提供時鐘日期與上午/下午
  （branch `clock-reading-locale`）

兩個 PR 合併後官方版本就會內建繁體中文，更新也不會消失。兩個 PR 共用目錄完整性測試，
後合併的那個要補上另一邊的 zh-TW 時鐘字串（`1月`…`12月`、`'{{.Month}}{{.Day}}日 {{.Weekday}}'`、
`上午`/`下午`）。

## 注意事項

- 解鎖會清除使用者資料，風險自負。刷了非原廠映像時**不要**重新上鎖 AVB。
- SD-X501F 套件裡的 `vbmeta_a` 並未針對修改後的 system 重新簽章；只能在已解鎖的裝置使用。
- 韌體與第三方工具仍受各自授權條款約束，本 repo 不再散布；
  LANovo 由 [ygelfand](https://github.com/ygelfand/LANovo) 開發。

## 授權

本 repo 的筆記與腳本採用 MIT 授權（見 `LICENSE`）。
