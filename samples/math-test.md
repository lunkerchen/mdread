# 數學公式驗證

這份檔案專門用來確認三件事：行內公式、獨立公式、以及公式與排版的共存。

## 行內公式

愛因斯坦場方程的核心是 $E = mc^2$，歐拉恆等式 $e^{i\pi} + 1 = 0$ 被稱為最美的公式。圓面積 $A = \pi r^2$，而 $\sqrt{2}$ 是無理數。

質能等價寫成 $E = \gamma m_0 c^2$，其中 $\gamma = \frac{1}{\sqrt{1 - v^2/c^2}}$。

## 獨立公式

高斯積分：

$$
\int_{-\infty}^{\infty} e^{-x^2}\,dx = \sqrt{\pi}
$$

傅立葉變換：

$$
\hat{f}(\xi) = \int_{-\infty}^{\infty} f(x)\, e^{-2\pi i x \xi}\,dx
$$

泰勒展開：

$$
e^x = \sum_{n=0}^{\infty} \frac{x^n}{n!} = 1 + x + \frac{x^2}{2!} + \frac{x^3}{3!} + \cdots
$$

## 矩陣與線性代數

$$
\mathbf{A} = \begin{pmatrix}
a_{11} & a_{12} & a_{13} \\\\
a_{21} & a_{22} & a_{23} \\\\
a_{31} & a_{32} & a_{33}
\end{pmatrix}, \qquad
\det(\mathbf{A}) = \sum_{\sigma \in S_n} \operatorname{sgn}(\sigma) \prod_{i=1}^{n} a_{i,\sigma(i)}
$$

## 麥克斯韋方程組

$$
\begin{aligned}
\nabla \cdot \mathbf{E} &= \frac{\rho}{\varepsilon_0} \\\\
\nabla \cdot \mathbf{B} &= 0 \\\\
\nabla \times \mathbf{E} &= -\frac{\partial \mathbf{B}}{\partial t} \\\\
\nabla \times \mathbf{B} &= \mu_0 \mathbf{J} + \mu_0 \varepsilon_0 \frac{\partial \mathbf{E}}{\partial t}
\end{aligned}
$$

## 極限與微積分

$$
\lim_{n \to \infty} \left(1 + \frac{1}{n}\right)^n = e
$$

$$
\frac{d}{dx}\left[\int_{a}^{x} f(t)\,dt\right] = f(x)
$$

## 希臘字母與符號對照

| 符號 | LaTeX | 意義 |
| :--- | :--- | :--- |
| $\alpha, \beta, \gamma$ | `\alpha, \beta, \gamma` | 常見參數 |
| $\Delta, \nabla$ | `\Delta, \nabla` | 差分、梯度 |
| $\sum, \prod$ | `\sum, \prod` | 求和、連乘 |
| $\int, \oint$ | `\int, \oint` | 積分、環積分 |
| $\infty$ | `\infty` | 無窮 |

## 與其他元素共存

公式不該破壞段落節奏：

> 若 $f$ 在 $[a,b]$ 連續，則存在 $\xi \in (a,b)$ 使得
> $f'(\xi) = \dfrac{f(b)-f(a)}{b-a}$。
>
> —— 均值定理

程式碼區塊裡的 `$` 不該被當成公式：

```swift
let price = "$19.99"
let total = price.count  // 6
```

```python
def normal_pdf(x, mu=0, sigma=1):
    return (1 / (sigma * (2 * 3.14159) ** 0.5)) * 2.718 ** (-0.5 * ((x - mu) / sigma) ** 2)
```

## 檢查清單

- [x] 行內公式與文字同高
- [x] 獨立公式居中、字級放大
- [x] 矩陣與多行對齊正確
- [ ] 程式碼區塊內的 `$` 保持原樣

---

*若上面每一條公式都是漂亮的分數、積分符號與希臘字母，而不是 `$...$` 原始碼，代表 KaTeX 正常運作。*
