# AGENTS.md — 茶葉研究所（TEA RESEARCH LAB）圖卡生成專案規範

本文件為在本工作區協作的 AI Agent 與開發者提供標準操作規範，確保所有產出的內容、排版與圖片始終維持一致的品牌風格與品質。

---

## 1. 專案目標與三階段流程

本專案為飲料店品牌 **「茶葉研究所（TEA RESEARCH LAB）」** 產出統一風格的社群與門市宣傳圖卡，固定流程如下：

1. **步驟 1（文字內容）**：將圖卡文案以 `.md` 格式建立於 `notes/` 資料夾。
2. **步驟 2（單頁 HTML）**：**製作或修改任何圖卡 HTML 時，一律必須先讀取並套用本專案專用 Skill [tea-lab-html-card](.agents/skills/tea-lab-html-card/SKILL.md)**，透過固定風格模板與腳本將 `notes/*.md` 轉為單頁圖卡 HTML，輸出至 `html/`（含總覽頁 `html/index.html`）。
3. **步驟 3（高解析 PNG）**：使用本機 Chrome/Edge Headless 截圖輸出 `1080 × 1350`（預設 `2×` Retina，即 `2160 × 2700 px`）的圖卡至 `png/`。

> **強制規則**：本專案之單頁 HTML 風格模式已定案固定；凡執行 HTML 製作、改版或轉檔任務，必須使用 `.agents/skills/tea-lab-html-card/SKILL.md` 所定義的色彩、字級、圓角與結構規範，不得擅自改回其他風格。

---

## 2. 目錄結構

```text
風格生成專案/
├── AGENTS.md                       # 本專案 Agent 操作規範（必讀）
├── README.md                       # 使用說明與指令參考
├── .agents/skills/tea-lab-html-card/
│   └── SKILL.md                    # 專案專用 HTML 圖卡風格 Skill（做 HTML 必套用）
├── notes/                          # [步驟 1] 原始圖卡內容 (.md)
├── html/                           # [步驟 2] 生成的單頁圖卡 (.html) 與 index.html
├── png/                            # [步驟 3] 最終輸出的圖卡圖片 (.png)
├── templates/                      # 統一設計規範 (style-guide.md)、CSS (card.css) 與 HTML 殼層 (card.html)
├── assets/images/                  # 圖卡搭配的簡約風格靜物圖 / 向量插畫 (.png / .svg)
├── scripts/                        # 自動化轉換腳本 (build.ps1)
└── .cache/                         # Headless 瀏覽器執行暫存（勿手動編輯）
```

---

## 3. 品牌與視覺設計原則（嚴格遵守）

- **品牌名稱**：茶葉研究所｜`TEA RESEARCH LAB`
- **風格定位**：**簡約俐落風**、當代編輯排版與溫潤職人茶館感（以 `Noto Serif TC` 主標搭配 `Noto Sans TC` 內文，用柔和圓角、留白與細線分隔取代生硬方框）。
- **視覺禁忌**：
  - **不可加入可愛元素**：禁止使用 Q 版插畫、卡通人物、表情符號（Emoji）、愛心/星星貼紙、波浪裝飾或過度圓潤的字體。
  - **不可過度裝飾或過於冷硬**：避免花俏背景紋理，也避免四處堆砌死板的 0px 直角線框。
- **焦點原則（一眼看懂重點）**：
  - 每張圖卡只能有一個最強視覺焦點（如公休日期、新品品名與主圖、折扣大標、或清晰價目）。
  - 文案務必精簡，每張卡片內文建議控制在 80～150 字內，避免爆版與擠壓留白。
- **色彩主調（深藍色系）**：
  - 主色深藍：`#0D213A`（搭配漸層至 `#081526` 與微幅暖金光暈）
  - 暖紙畫布（菜單用）：`#F7F3EC`（搭配深藍 `#0D213A` 標題帶與文字）
  - 溫潤點綴色：`#D4AC6A`（用於重點標籤、索引序號或細線點綴）
- **配圖規範**：
  - 可依內容需求自行生成或製作簡約配圖並存於 `assets/images/`。
  - 圖片必須與深藍背景協調（建築光影、極簡茶飲靜物、低干擾幾何構圖），不可出現雜亂背景或可愛道具。

---

## 4. `notes/*.md` 寫作與版型規範

所有 `.md` 必須使用 **UTF-8 編碼**，並包含 YAML Frontmatter。詳細設計參數請參閱 `templates/style-guide.md`。

### 常用 Frontmatter 欄位
```yaml
---
title: 主標題
subtitle: 副標題或摘要
tag: 右上角分類標籤（例如：NOTICE // 01）
layout: notice | launch | menu | promo
theme: dark | light          # menu 預設 light，其餘預設 dark
badge: 選填標籤（例如：LIMITED OFFER · 期間限定）
highlight: 選填焦點大字（notice / promo 使用，例如：12/15 週一 公休一日）
price: 選填價格（launch 使用，例如：NT$ 65）
image: ../assets/images/檔名.svg   # 選填配圖路徑
footer_left: TEA RESEARCH LAB · 每日 10:30 – 21:30
footer_right: "@tea.research.lab"
---
```

### 四大版型正文寫法
1. **`notice`（公休 / 營業公告）**：使用 `### 小標題` 搭配 `- 內容` 生成整齊的資訊方塊。
2. **`launch`（新品上市）**：使用 `- 標籤：數值` 列出 3 項規格（如產地、焙度、建議喝法），其餘段落作為風味說明。
3. **`menu`（菜單價目表）**：使用 `## 分類名稱` 分區，每行品項格式為 `- 品名 | 簡短備註 | NT$ 價格`（推薦品項可加 `[LAB PICK] ` 前綴），`> 備註` 作為底部說明條。
4. **`promo`（廣告宣傳單）**：`highlight` 放最大優惠焦點，正文用 `### 小標題` 搭配條列寫出活動期間與規則。
5. **多頁輪播**：同一份 `.md` 若需拆成多張圖卡，可用單獨一行的 `---` 分隔，輸出 PNG 時會自動編號（`-01.png`、`-02.png`）。

---

## 5. 建置與驗證指令

本環境採用免額外依賴的 Windows PowerShell 腳本與本機 Chrome/Edge Headless 進行轉檔：

```powershell
# 產出所有圖卡的 HTML 與 PNG (2160 x 2700)
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1

# 僅重建檔名符合關鍵字的圖卡
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1 -Only closure

# 僅產出 HTML（不截圖）
powershell -ExecutionPolicy Bypass -File .\scripts\build.ps1 -SkipPng
```

### Agent 交付檢查清單
- [ ] **製作或修改任何 HTML 圖卡前，已讀取並遵循 `.agents/skills/tea-lab-html-card/SKILL.md`**。
- [ ] 新增或修改 `notes/*.md` 後，必須執行 `.\scripts\build.ps1` 重新產出 `html/` 與 `png/`。
- [ ] **必須實際檢視生成的 `png/*.png` 圖片**，確認無文字溢位、過小字體、過度留白、不自然斷行或圖片遺失。
- [ ] 若調整共用版型或色彩，請同步更新 `templates/style-guide.md`、`templates/card.css` 與專案 Skill。
