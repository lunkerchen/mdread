# 離線同步機制設計

手機在沒有訊號時仍要能記帳。這份文件說明本機與伺服器的資料如何合併，以及衝突由誰決定。

```mermaid
flowchart LR
    A[新增帳目] --> B{有網路?}
    B -->|有| C[送到伺服器]
    B -->|沒有| D[存進本機佇列]
    D --> E[恢復連線]
    E --> C
    C --> F[更新畫面]
```

## 合併規則

| 情況 | 處理方式 | 需要使用者確認 |
| :--- | :--- | :---: |
| 只有一邊修改 | 採用修改過的版本 | 否 |
| 兩邊改不同欄位 | 逐欄合併 | 否 |
| 兩邊改同一欄位 | 保留兩份並提示 | 是 |

## 重試間隔

第 $n$ 次重試前等待 $t_n$ 秒，上限為五分鐘：

$$
t_n = \min\left(300, 2^{n} + \varepsilon\right), \quad \varepsilon \sim U(0, 1)
$$

## 佇列實作

```swift
actor SyncQueue {
    private var pending: [Entry] = []

    func flush(using client: SyncClient) async throws {
        while let entry = pending.first {
            try await client.send(entry, timeout: .seconds(10))
            pending.removeFirst()
        }
    }
}
```

## 待決事項

- [x] 決定衝突時的預設行為
- [x] 確認佇列上限
- [ ] 補上長時間離線的測試
