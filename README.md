# HarmonyJump · 跳一跳

一款使用 **ArkTS + ArkUI 声明式开发范式** 实现的 HarmonyOS 原生小游戏，玩法对标微信「跳一跳」。工程不依赖 Android 兼容层、WebView 或第三方游戏引擎。

## 工程标识

| 项 | 值 |
| --- | --- |
| 工程名 | `HarmonyJump` |
| Bundle Name | `com.example.harmonyjump` |
| 应用显示名 | 跳一跳 / Jump Jump |
| 目标与最低 API | API 12（`5.0.0(12)`） |
| 设备形态 | Phone，固定竖屏 |
| 第三方依赖 | 无 |

> 工程以 API 12 作为 `compatibleSdkVersion` 与 `targetSdkVersion`。本次构建使用 DevEco Studio 26.0.1 自带的 HarmonyOS SDK 26.0.1 编译，仅调用了 API 12 及以下能力，不依赖 API 26 新特性。使用 DevEco Studio 5.0.x + API 12 SDK 也可以编译。

## 已实现功能

- 长按屏幕蓄力，松手起跳；最长蓄力 1150 ms，跳跃距离跟随蓄力进度从 72 虚拟像素增长至 315 虚拟像素。
- 跳跃弧线、角色压缩/拉伸、落地回弹、落空坠落、中心命中光环和浮动得分反馈。
- 平台随机生成；中心距被约束在 152–224 虚拟像素，保证任意一次起跳都能找到可达落点，平台边缘不会重叠。
- 相机平滑跟随；长距离跳跃时相机会追出画面边缘以保持角色可见。
- 单局实时计分；普通落地 `+1`；命中平台中心 `+2`，连续中心命中递增为 `+3`、`+4`、`+5`（封顶）。
- 落空或跳过头后结束本局，展示本局得分、最高分、完美落地次数、最高中心连击，并可重新开始。
- 使用 HarmonyOS `Preferences` 将最高分持久化到本地；重启应用后自动恢复。
- 无联网、排行榜、账号登录等额外依赖。

## 目录结构

```text
HarmonyJump/
├─ AppScope/
│  ├─ app.json5                              # 应用包名、版本、应用图标与名称
│  └─ resources/
│     ├─ base/element/string.json            # 默认应用名
│     ├─ base/media/app_icon.png             # 512×512 应用图标
│     ├─ en_US/element/string.json
│     └─ zh_CN/element/string.json
├─ entry/
│  ├─ build-profile.json5                    # entry 模块构建配置
│  ├─ hvigorfile.ts
│  ├─ obfuscation-rules.txt
│  ├─ oh-package.json5
│  └─ src/main/
│     ├─ module.json5                        # 模块、Ability、竖屏、启动页配置
│     ├─ ets/
│     │  ├─ entryability/
│     │  │  └─ EntryAbility.ets              # 全屏、常亮、加载首页
│     │  ├─ pages/
│     │  │  └─ Index.ets                     # ArkUI 页面、HUD、输入、生命周期、UI 状态
│     │  ├─ data/
│     │  │  └─ BestScoreStore.ets            # Preferences 最高分读写
│     │  └─ game/
│     │     ├─ GameConfig.ets                # 全部玩法参数
│     │     ├─ GameTypes.ets                 # 阶段、反馈类型、平台数据
│     │     ├─ PlatformFactory.ets           # 随机平台生成与间距约束
│     │     ├─ GameEngine.ets                # 蓄力、跳跃、落地、计分、相机状态机
│     │     └─ GameRenderer.ets              # Canvas 场景与 2.5D 绘制
│     └─ resources/
│        ├─ base/element/color.json
│        ├─ base/element/string.json
│        ├─ base/media/
│        │  ├─ background.png                # 分层图标背景
│        │  ├─ foreground.png                # 分层图标前景
│        │  ├─ layered_image.json
│        │  └─ startIcon.png                 # 启动窗口图标
│        ├─ base/profile/main_pages.json
│        ├─ en_US/element/string.json
│        └─ zh_CN/element/string.json
├─ hvigor/
│  └─ hvigor-config.json5
├─ docs/
│  ├─ DESIGN.md                              # 四个关键模块的设计说明
│  └─ VERIFICATION.md                        # 构建、逻辑验证与未验证范围
├─ build-profile.json5                       # 产品、API 版本、模块声明
├─ hvigorfile.ts
├─ oh-package.json5
├─ .gitignore
└─ README.md
```

## 关键设计（摘要）

详细说明见 [docs/DESIGN.md](docs/DESIGN.md)。

1. **渲染**：`GameRenderer` 将所有内容画在 390 虚拟像素宽的 Canvas 舞台上，再按真实组件宽度等比缩放。平台用“菱形顶面 + 左右侧面”拼成 2.5D 方块；绘制顺序为天空/远景 → 地面 → 平台 → 目标光环 → 角色 → 浮动文字。HUD、蓄力条和结束面板使用 ArkUI 组件叠在 Canvas 上，HUD 设置 `HitTestMode.None` 让触摸穿透到 Canvas。
2. **输入与蓄力**：`Index.ets` 只负责把 `TouchType.Down/Up/Cancel` 转发给 `GameEngine`。按下记录时间，每帧按 `elapsed / 1150ms` 更新压缩比例；松手后用最终蓄力值计算跳跃距离和飞行时长。多指触摸通过 `activeTouchId` 过滤，非主手指抬起不会提前起跳。
3. **落地判定**：飞行采用固定时长的正弦弧线。落点横坐标处于下一平台顶面范围即成功；距离平台中心不超过 16 虚拟像素判定为“完美”。任何未命中都会进入坠落阶段，0.88 秒后进入结束态。平台生成时把中心距夹在 `[152, 224]`；即使角色站在当前平台最远端（最大半宽 61），到下一平台中心的距离也不超过 285，小于最大跳跃距离 315。
4. **计分**：普通落地 `+1` 并清零中心连击；中心命中 `+2 + min(连击数 - 1, 3)`，因此连续命中依次得到 `+2/+3/+4/+5/+5…`。局内分数实时映射到 HUD；最高分一旦被超过就在 UI 中刷新，并在本局结束或页面隐藏时通过 `Preferences` 串行写入，避免并发写入乱序。

状态机：

```text
Ready --按下--> Charging --松手--> Jumping --落点命中--> Landing --0.22s--> Ready
                                         \--未命中--> Falling --0.88s--> GameOver
GameOver --再来一局--> Ready
```

## 在 DevEco Studio 中运行

### 0. 先确认路径（重要）

DevEco/Hvigor 会拒绝包含中文字符的工程路径。请把工程解压/复制到只含 ASCII 字符的目录，例如：

```text
D:\HarmonyProjects\HarmonyJump
```

不要直接使用类似 `D:\资料\跳一跳\HarmonyJump` 的路径，否则同步阶段会报：
`Invalid project path`。

### 1. 准备工具链

- 安装 DevEco Studio 5.0 或更新版本（推荐带 HarmonyOS NEXT API 12 及以上 SDK）。
- 打开 **Settings > SDK**（或首次启动向导），确认已安装 API 12 及以上的 HarmonyOS SDK。
- 工程没有 `hvigorw` / `oh_modules` 等本机生成物；打开工程后由 DevEco Studio 自动 Sync，无需手工安装第三方依赖。

### 2. 导入工程

1. 启动 DevEco Studio。
2. 选择 **File > Open**。
3. 选中 `HarmonyJump` 整个目录（该目录下应直接看到 `AppScope`、`entry`、`build-profile.json5`）。
4. 点击 **OK**，在提示时选择 **Trust Project**。
5. 等待右下角 **Sync** 完成；首次 Sync 可能会下载/索引 SDK 组件。

### 3. 配置签名

未配置签名时可以编译，但产物是 unsigned HAP，无法安装到设备。

1. 登录 DevEco Studio 中的华为账号（右上角账号入口）。
2. 打开 **File > Project Structure > Project > Signing Configs**。
3. 勾选 **Automatically generate signature**（自动生成签名），等待配置生成。不同 DevEco 版本可能把材料写入 `build-profile.json5` 的 `signingConfigs`，也可能写入工程内的 `.sign/sign-config.json5`。
4. 如果没有自动签名选项，可按华为官方说明在 AppGallery Connect 创建调试证书与 Profile，再在 **Signing Configs** 中手动指定 `.p12`、`.cer`、`.p7b` 和密码。
5. 确认根目录 `build-profile.json5` 的 default 产品带有 `"signingConfig": "default"`。**这一步不能省**：自动签名材料存在并不够，Hvigor 只有在产品引用了签名配置名称时才会执行 `SignHap`。如果材料在 `.sign/sign-config.json5`，`signingConfigs` 可以保持空数组。
6. 确认 **Build > Build Hap(s)/APP(s)** 能成功产出带签名的 HAP，产物目录中应出现 `entry-default-signed.hap`。

工程中的 `signingConfigs` 初始为空，`signingConfig` 只引用名称，不含密码。若手动把证书材料写进 `build-profile.json5`，请勿把个人证书和密码提交到公共仓库。

**如果已配置自动签名仍报 `Install Failed ... no signature file`：**

- 看 `.hvigor/outputs/build-logs/build.log`，若出现 `No signingConfig found for product default`，说明产品没有引用签名配置。
- 检查根目录 `build-profile.json5`：`products` 中必须有 `"signingConfig": "default"`；仅勾选自动签名、生成 `.sign/sign-config.json5` 但没有引用时，产物仍是 unsigned HAP。
- 补上该字段后点击 **Sync**，执行 **Build > Clean Project**，再点 **Run**；也可以直接运行 `Build Hap(s)`，确认 `entry-default-signed.hap` 生成。
- 不要用旧标签页里的 `entry-default-unsigned.hap` 去安装；unsigned HAP 一定会报 `no signature file`。

### 4. 启动模拟器或真机

**模拟器**

1. 打开 **Tools > Device Manager**。
2. 在 **Local Emulator** 中安装并启动一台 API 12 或更高版本的 Phone 模拟器。
3. 等待设备状态变为 running，DevEco 顶部设备下拉框能选中该模拟器。

**真机**

1. 在 HarmonyOS 手机上打开开发者模式与 USB 调试。
2. 用数据线连接电脑并在手机上确认调试授权。
3. DevEco 顶部设备下拉框选择该真机。

**运行**

1. 保持模块为 `entry`，启动配置为 `entry`。
2. 点击 **Run 'entry'** 或 `Shift + F10`。
3. 应用启动后会自动进入游戏画面（无独立开始页）。

### 5. 手动验收清单

- [ ] 首屏显示 `SCORE 0`、最高分、两块平台；长按任意位置时角色明显压扁，底部蓄力条增长。
- [ ] 松手后角色沿弧线跳出，相机平滑跟随，落地时有回弹压缩。
- [ ] 落在下一平台后分数增加；落在平台中心会出现“完美 +N”，连续中心命中时奖励递增，底部出现 `完美连击 ×N`。
- [ ] 短跳落入空隙或蓄力过头后会坠落，约 0.9 秒后弹出本局结算。
- [ ] 结算页显示本局得分、完美落地次数和最高连击；点击「再来一局」重置分数和场景。
- [ ] 得到最高分后结束本局，杀掉进程再启动，`BEST` 仍然保留（Preferences 持久化）。

## 变更包名 / 应用名

- 包名：修改 `AppScope/app.json5` 中的 `bundleName`；同时把 DevEco 签名配置关联到新的包名。
- 应用名：修改 `AppScope/resources/*/element/string.json` 的 `app_name`，以及 `entry/src/main/resources/*/element/string.json` 的 `entry_ability_label`。
- 玩法参数：集中修改 `entry/src/main/ets/game/GameConfig.ets`。
- 页面文案：在 `entry/src/main/ets/pages/Index.ets` 中。当前为最小可玩版本，未加入音效和正式美术资源；图标为本工程自绘。

## 构建验证

本机已使用 DevEco Studio 26.0.1 的 Hvigor 完成命令行构建：

```text
BUILD SUCCESSFUL in 1 min 38 s 111 ms
34 tasks in total: 34 executed, 0 up-to-date
产物：entry/build/default/outputs/default/entry-default-unsigned.hap
```

该结果来自把交付 ZIP 解压到干净 ASCII 目录后的全量构建。另外用 TypeScript 编译了与工程完全一致的纯逻辑文件，执行了 246 条断言，覆盖中心加分、连续奖励、普通落地、落空、跳过头、100 组随机平台可达性、相机取景、蓄力取消和长跳跟踪，全部通过。

构建与验证细节、以及“未验证范围”的记录见 [docs/VERIFICATION.md](docs/VERIFICATION.md)。设备端的实际点击流程需要配置签名后在模拟器/真机完成。

## 已知限制

- 当前机器没有已下载的 HarmonyOS 模拟器系统镜像，也没有连接真机，因此未在本机完成设备端的触摸与 Preferences 持久化实测；代码已通过 ArkTS 编译和纯逻辑验证。
- 为了保持最小可玩版本，未加入音效、震动、正式关卡主题、排行榜和联网功能。
- 平台外观固定为 2.5D 菱形方块，中心判定基于顶面投影的一维横坐标；这是有意简化的“跳一跳”模型。
