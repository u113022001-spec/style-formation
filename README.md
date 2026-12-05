# 茶葉研究所（TEA RESEARCH LAB）圖卡生成專案

統一風格的飲料店圖卡產生流程：`notes/*.md` → `html/*.html` → `png/*.png`

## 資料夾結構
- `notes/`：存放每張圖卡的文字內容（Markdown + YAML Frontmatter）
- `html/`：自動生成的單頁 HTML 圖卡，以及 `index.html` 總覽預覽頁
- `png/`：最終輸出的高解析度圖卡（預設 `2160 × 2700`，4:5 比例）
- `templates/`：統一視覺規範（`style-guide.md`、`card.css`、`card.html`）
- `assets/`：簡約風格配圖與視覺素材
- `scripts/`：自動化建置腳本（`build.ps1`）

## 如何產生圖卡
在專案根目錄執行 PowerShell 指令即可一鍵產出所有 HTML 與 PNG：

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1
```

### 常用參數
- **只產出特定檔案**：`.\scripts\build.ps1 -Only closure`
- **指定輸出倍率**：`.\scripts\build.ps1 -Scale 1`（輸出 `1080 × 1350`；預設 `-Scale 2` 輸出 `2160 × 2700`）
- **只生成 HTML 預覽**：`.\scripts\build.ps1 -SkipPng`
