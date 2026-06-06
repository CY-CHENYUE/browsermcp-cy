# browsermcp 使用手册（流程 C 详细版）

> 这份文档是 SKILL.md 路由"流程 C: 日常使用（已装好）"指向的工具使用手册。
>
> ✅ **本文档基于真机实测**（2026-05-29，browsermcp 已装、扩展已 Connect）。工具签名和行为都是从实际调用验证过的。

## 核心心智模型

browsermcp 给 AI 提供一组工具，让 AI 像用户本人一样操作**当前激活的 Chrome 标签页**。

跟 headless 方案（Selenium / Puppeteer / browse / gstack）的核心差异：**用的是用户当前真实浏览器进程**——所有 cookie、登录态、扩展、书签全部保留。这是它最大的价值，也是它不能跑 headless 任务（夜间自动签到之类）的原因。

## 完整工具清单（实测签名）

| 工具 | 参数 | 说明 |
|---|---|---|
| `browser_snapshot` | （无） | 返回当前页 **accessibility tree（YAML）**，含每个元素的 `ref` |
| `browser_navigate` | `url` | 跳转 URL，**返回值自动带新页面的 snapshot** |
| `browser_click` | `element`, `ref` | 点击。`element`=人类可读描述（权限确认用），`ref`=snapshot 里的引用 |
| `browser_type` | `element`, `ref`, `text`, `submit` | 输入文字。`submit`=布尔**必填**（true 则输完按回车） |
| `browser_select_option` | `element`, `ref`, `values[]` | 下拉选择，`values` 是**数组**（支持多选） |
| `browser_hover` | `element`, `ref` | 悬停 |
| `browser_press_key` | `key` | 按键，如 `ArrowLeft` / `Enter` / `a` |
| `browser_wait` | `time` | 等待秒数（数字） |
| `browser_go_back` | （无） | 后退 |
| `browser_go_forward` | （无） | 前进 |
| `browser_screenshot` | （无） | 截图当前页 |
| `browser_get_console_logs` | （无） | 拿浏览器 console 日志，调试网页报错用 |

**注意**：没有 `browser_fill`——填表用 `browser_type`。

## snapshot 长什么样（实测）

`browser_snapshot` 返回的是 YAML 格式的 accessibility tree，例如导航到 example.com 后：

```yaml
- Page URL: https://example.com/
- Page Title: Example Domain
- Page Snapshot
- document [ref=s1e2]:
  - heading "Example Domain" [level=1] [ref=s1e5]
  - paragraph [ref=s1e6]: This domain is for use in documentation examples...
  - paragraph [ref=s1e7]:
    - link "Learn more" [ref=s1e8]:
      - /url: https://iana.org/domains/example
```

- 每个可交互元素都有 `[ref=sXeY]` 形式的引用
- 点击/输入时把这个 ref 传给 `browser_click` 等工具的 `ref` 参数
- 文本内容、链接 URL、heading 层级都直接在树里——**提取数据时直接 parse 这个 YAML，不用截图**

## 关键操作模式

### 模式 1: snapshot → 找 ref → 操作

操作类工具（click / type / hover / select）都需要 `ref`，而 `ref` 只能从 snapshot 拿到。所以：

1. `browser_snapshot()` → 拿到元素树和 ref
2. 从树里找目标元素的 `ref`（AI 推理）
3. 执行操作，把 `ref` 和一个人类可读的 `element` 描述传进去

`element` 参数是给"操作前权限确认"用的人类可读描述（比如 "登录按钮"），不影响定位——定位只看 `ref`。

### 模式 2: navigate 后不用再 snapshot

**重要省调用技巧**：`browser_navigate` 的返回值**已经包含新页面的 snapshot**。所以：

```
browser_navigate("https://example.com")   # 返回里就有 snapshot 了
# 直接从返回值里找 ref，不用再单独调 browser_snapshot()
```

这跟点击/输入不一样——点击后页面变了，需要手动再 snapshot。

### 模式 3: 操作之间要重新 snapshot

点击、输入后页面状态会变（跳转、弹窗、刷新），旧 ref 失效。所以：

```
click(element="提交", ref="s1e12")
snapshot()                            # 看变成什么了，拿新 ref
click(element="确认", ref=新ref)
```

不要拿旧 snapshot 的 ref 连续点。

### 模式 4: SPA 等待

React / Vue 等动态页面，操作后状态要时间更新：

```
click(element="加载更多", ref="s1e20")
wait(time=2)
snapshot()                            # 等 2 秒再看
```

`browser_navigate` 通常已经等页面加载完才返回 snapshot，但复杂 SPA 的异步内容可能还需要额外 `wait`。

### 模式 5: 表单填写

```
snapshot()                                              # 拿表单元素 ref
type(element="姓名输入框", ref="s1e5", text="张三", submit=false)
type(element="邮箱输入框", ref="s1e6", text="z@example.com", submit=false)
select_option(element="国家下拉", ref="s1e7", values=["中国"])
snapshot()                                              # 确认填好
click(element="提交按钮", ref="s1e9")
wait(time=2)
snapshot()                                              # 看是否成功 / 跳转
```

**`submit` 字段**：`browser_type` 的 `submit=true` 等于输完直接按回车（适合搜索框一步到位）；填多字段表单时用 `submit=false`，最后单独 click 提交按钮。

### 模式 6: 优先 snapshot，最后才 screenshot

| 用途 | 用啥 |
|---|---|
| AI 推理、找元素、提取数据 | `snapshot`（结构化、便宜） |
| 给用户看视觉效果 | `screenshot`（贵，token 多） |
| 调"为什么没点中" | `screenshot` 看视觉布局 |
| 网页报 JS 错误 | `browser_get_console_logs` |

snapshot 已经带文本和链接，提取数据**不需要** screenshot。screenshot 留给"必须让人看图"的场景。

## 常见任务示例

### 任务 A: 在登录态网站发内容（如公众号后台）

```
browser_navigate("https://mp.weixin.qq.com/...")    # 用户已登录，返回带 snapshot
# 从 snapshot 找"新建图文"的 ref
browser_click(element="新建图文", ref="s1e30")
browser_wait(time=2)                                 # 等编辑器加载
browser_snapshot()                                   # 拿标题框 ref
browser_type(element="标题框", ref="s1e45", text="标题", submit=false)
# ...填正文...
browser_click(element="预览", ref="...")             # 不直接发布
browser_screenshot()                                 # 把预览给用户看，等拍板
# 用户确认后再 click 发布
```

### 任务 B: 抓页面数据

```
browser_navigate("https://example.com/data")    # 返回直接带 snapshot
# 从 snapshot 的 YAML 里直接 parse 出文本/链接/表格，不用 screenshot
```

### 任务 C: 翻页直到没有下一页

```
browser_snapshot()
# 提取当前页数据，找"下一页"ref
# 若找不到 / disabled → 结束
browser_click(element="下一页", ref="...")
browser_wait(time=2)
browser_snapshot()
# 循环
```

### 任务 D: 调试网页 JS 报错

```
browser_navigate("https://有问题的页面")
browser_get_console_logs()                       # 拿 console 错误
```

## 限制 / 不能做的事

- **必须先在扩展点 Connect**：没 Connect 时所有工具报 `No connection to browser extension`（这是最常见的"装好了但用不了"）
- **连的是当前激活标签页**：切到别的标签要重新 Connect
- **不能跑 headless**：用户得开着 Chrome
- **不能突破登录态**：需要登录的网站，用户自己得先登录好
- **连不上 chrome:// 内部页**：扩展只能连普通网页，停在 `chrome://extensions` 这类页面时 Connect 会失败

## 出问题排查

1. 报 `No connection to browser extension` → 去扩展弹窗点 Connect（确认当前标签是普通网页不是 chrome:// 页）
2. 工具完全不出现 → 跑 `./scripts/doctor.sh`
3. 其他 → 看 `references/troubleshooting.md`
