
115-AI智慧辦公與數位商務應用
即將到期的作業
太好了，沒有近期內要繳交的作業！

張貼者：社團法人中華民國多元職能推廣協會邱品勳
社團法人中華民國多元職能推廣協會邱品勳
建立時間：上午10:18上午10:18
日期:2026/12/18
內容:Codex檔案彙整

講師: 邱品勳




------------------------------------------------------------md內容-----------------------------------------------------------------

# 角色與任務
你是一位資深前端工程師。請幫我建立一個**多款商品展示型錄網頁**，並輸出可直接於瀏覽器開啟的完整 `index.html`（或將商品資料獨立為 `products.js` 並由 `index.html` 載入，確保離線/雙擊開啟也能正常運作）。

# 核心交易與連結規則（全家好賣+）
- 採用「**一商品一連結**」機制，不建立站內金流結帳頁。
- 每筆商品資料必須包含 `famiUrl` 欄位，存放該商品對應的「全家好賣+」賣場網址。
- 商品卡片與詳情彈窗（Quick View）的購買按鈕：
  - 使用 `<a :href="product.famiUrl" target="_blank" rel="noopener noreferrer">` 外部開啟。
  - 若某商品尚未填入有效網址（例如為空字串或占位連結），按鈕改為停用狀態並顯示「賣場連結建置中」，避免誤導點擊。
  - 若有「多規格/多款式」但共用同一個好賣+連結，在點擊前往好賣+ 前，於卡片或 Modal 提示「請於好賣+ 頁面再次確認規格/數量」。

# 圖片分類與 Base64 內嵌規範
- 圖片來源採**檔名語意分類**（請在註解與資料結構中建立對應規則，方便我後續替換）：
  - 建議命名慣例：`{分類代碼}_{商品代號}_{視角或序號}.{副檔名}`，例如 `mug_m01_main.jpg`、`mug_m01_detail.jpg`、`bag_b02_main.png`。
  - 每筆商品需記錄 `imageSource` 物件：`{ categoryCode, skuCode, role, fileName }`，並將實際圖片以 **Base64 Data URI**（`data:image/jpeg;base64,...` 或 `data:image/png;base64,...`）內嵌至 `images` 陣列。
- 內嵌效能與維護要求：
  - 先以輕量合法的 Base64 占位圖完成可運作原型，並在檔案頂部註明每張圖的建議解析度與檔案大小上限（建議壓縮後單張控制在 150–300KB 以內，避免 `index.html` 過肥）。
  - 額外提供一份本機轉換腳本（例如 `scripts/images-to-base64.ps1` 或 `scripts/build-products.js`），可掃描指定資料夾、依檔名分類解析 `categoryCode` / `skuCode` / `role`，自動轉成 Base64 並更新商品資料檔。

# 商品資料結構（請提供至少 6 筆示範商品）
```js
const PRODUCTS = [
  {
    id: "prod-001",
    sku: "M01",
    name: "示範商品名稱",
    category: "分類名稱",
    price: 590,
    originalPrice: 690,
    badge: "熱銷",
    variants: ["款式A", "款式B"],
    famiUrl: "[https://famistore.famiport.com.tw/](https://famistore.famiport.com.tw/)...",
    imageSource: {
      categoryCode: "mug",
      skuCode: "m01",
      role: "main",
      fileName: "mug_m01_main.jpg"
    },
    images: [
      "data:image/jpeg;base64,..."
    ],
    shortDesc: "一句話賣點摘要",
    specs: { material: "材質", size: "尺寸", package: "包裝" }
  }
];