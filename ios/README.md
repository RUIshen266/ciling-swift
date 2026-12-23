# 词邻 · iOS 原生工程（SwiftUI）

按 [`APP_DESIGN_PLAN.md`](../../ciling/word-neighbor/APP_DESIGN_PLAN.md) 落地：纯原生、与 `https://ciling.icu` 共享同一后端 / 同一账号 / 同一套数据，视觉沿用 Web Design Token。

## 环境

- macOS + Xcode 15+，iOS 16.0+ 部署目标
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)（`brew install xcodegen`）

```bash
cd "ciling app/ios"
xcodegen generate          # 生成 WordNeighbor.xcodeproj
open WordNeighbor.xcodeproj
```

`project.yml` 已配置 Bundle ID `icu.ciling.wordneighbor`、中文显示名「词邻」、Face ID 用途说明、`wordneighbor://` URL Scheme。推送上线时需在 Signing & Capabilities 增加 Push Notifications，并把 entitlements 的 `aps-environment` 改为 `production`。

## 目录

| 路径 | 内容 |
|---|---|
| `Design/Theme.swift` | Design Token（配色/圆角/字体）、背景双光晕+壁纸、原生毛玻璃 `UIVisualEffectView`、动效常量、触觉反馈 |
| `Models/Models.swift` | `WNCard` / `WNUser` / `WNStats` / 全部响应 DTO，字段与 `server.js` 的 `cardDto` 对齐，缺失字段有默认值 |
| `Services/KeychainStore.swift` | Token 只进 Keychain（`whenUnlockedThisDeviceOnly`），Face ID 门禁 `BiometricLock` |
| `Services/APIClient.swift` | 全部 `/api/*` 契约；统一注入 `X-Auth-Token`；401 清 token、429 友好提示、离线识别 |
| `Services/SessionStore.swift` | 全局状态、会话恢复、登录/验证码、卡片与收藏、离线缓存与写队列、位置记忆 |
| `Views/Components.swift` | `WNChip` / `WNSegmented` / `WNSwitch` / `WNTag` / `WNEmptyState` / `WNToast` 等 |
| `Views/CardView.swift` | 卡片四段结构（单词行圆角胶囊，对齐网站 `.word-row`）+ 牌堆跟手拖拽；下层卡全部透明，只渲染一张顶卡 |
| `Views/HomeView.swift` | 首页（进度+提示合并的 `DeckFooter`）、全屏检索、收藏列表与悬浮卡片预览 `CardPreviewSheet` |
| `Views/Sheets.swift` | 创建/编辑表单（字段过滤 + 校验）、登录/注册/验证码（防连点） |
| `Views/ProfileView.swift` | 统计、账号、App 增量能力开关 |
| `WordNeighborApp.swift` | `@main`、自定义 TabBar、深层链接、生物识别锁 |

## 已覆盖

- **P0**：Token/主题库、网络层、安全存储、登录注册含 6 位验证码、`/api/config` 探活、`/api/me` 启动恢复会话。
- **P1**：卡片 deck 跟手滑动 + 触觉、类型筛选、公共/我的切换、全屏检索、创建/编辑/删除、收藏、公开切换、统计、「我的」页、停留位置记忆、401/429 处理。
- **P2 骨架**：生物识别锁、离线读缓存 + 写队列、深层链接、推送上报方法（后端接口见 `docs/PUSH_API_PROPOSAL.md`）。
- **未做**（需额外工程/后端配合）：WidgetKit 小组件、APNs 推送服务端、复习算法、SSL Pinning、商店素材。

## 关键约束

1. 客户端只有 `baseURL = "https://ciling.icu"`，**绝不内嵌 Supabase URL/Key**。
2. 鉴权头必须是 `X-Auth-Token`，不要用 `Authorization`。
3. `/api/auth/*` 被 Cloudflare 限流 10 次 / 10 秒；登录页有 `busy` 防连点，429 提示「操作太频繁，请稍后再试」。
4. 写操作以服务端为准，本地缓存只用于离线读；`PendingWrite` 队列在联网后回传。
5. 拖拽期间 `glass(dragging: true)` 退化为实色，与 Web 的 `is-dragging` 降功耗策略一致。

## 与原型对照

浏览器打开 `prototype/index.html` 可交互预览全部界面；`docs/NATIVE_COMPONENT_SPEC.md` 给出每个组件在两端的标注值，`docs/MOTION_PARAMS.md` 给出动效参数到原生 API 的逐条映射。

## 构建验证

- **自动构建**：`.github/workflows/ios-build.yml`（macOS runner，`xcodegen generate` + `xcodebuild` 免签名编译），推到 GitHub 即验证可构建。
- **本地运行 / 真机排错 / 连真实后端 `ciling.icu`**：见 [`../docs/BUILD.md`](../docs/BUILD.md)。
- **商店图标 / 文案 / 截图清单**：见 [`../docs/STORE.md`](../docs/STORE.md)。
