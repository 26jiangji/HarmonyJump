# HarmonyJump 设计说明

## 1. 总体结构

工程是 Stage 模型单 HAP，页面只有一个 `Index.ets`。游戏逻辑与 ArkUI 页面分离，便于单独验证：

```text
Index.ets
  ├─ 输入桥接：TouchEvent → GameEngine.beginCharge / releaseCharge / cancelCharge
  ├─ 帧驱动：displaySync('frame') → GameEngine.update → GameRenderer.render
  ├─ ArkUI HUD：得分、最高分、蓄力条、连击提示
  ├─ 结束面板：GameOver 状态时展示并处理「再来一局」
  └─ 持久化：BestScoreStore（Preferences）

GameEngine
  ├─ GamePhase 状态机
  ├─ 平台序列与当前索引
  ├─ 蓄力进度、跳跃弧线、落地/坠落计时
  ├─ 计分与中心连击
  └─ 相机目标与平滑跟随

GameRenderer
  └─ 只读 GameEngine 快照，在 Canvas 上绘制场景
```

所有世界坐标以 390 虚拟像素宽为基准；渲染时按实际 Canvas 宽度等比缩放。这样不同手机宽度下蓄力时间、平台间距和判定半径的体感一致。

## 2. 渲染模块

文件：`entry/src/main/ets/game/GameRenderer.ets`

### 2.1 坐标与缩放

```ts
scale = context.width / 390
virtualHeight = context.height / scale
context.scale(scale, scale)
```

之后所有绘制都在 390 × virtualHeight 的空间中完成。地面高度由 `GameEngine.calculateSurfaceY()` 依据虚拟高度计算，并限制在 `[340, height - 220]`，保证头部 HUD 和底部蓄力条不遮挡平台。

### 2.2 绘制顺序

1. 天空渐变、太阳光晕、云、远景城市剪影、丘陵。
2. 地面渐变、透视细线、漂浮微尘。
3. 当前索引前后共至多 6 块平台（屏幕外裁剪）。
4. 下一平台的脉冲中心光环。
5. 蓄力地环、角色投影。
6. 角色（先平移/旋转/缩放，再画脚座、身体、围巾、头部、眼睛）。
7. 完美/普通/落空浮字与副标题。
8. 顶部与底部渐变压暗，增强 HUD 对比度。

平台绘制采用“菱形顶面 + 左侧面 + 右侧面”：

```text
        T
   L ─────── R
        B
```

`topY` 是菱形中心，也是角色脚底和中心判定的视觉位置。每块平台根据随机 `colorIndex` 从五组暖色/低饱和调色板取色，并绘制中心小标记；下一平台额外绘制呼吸光环。

### 2.3 角色动画

- 蓄力：`scaleX = 1 + 0.24p`、`scaleY = 1 - 0.38p`，脚底为缩放锚点。蓄满时加入 32 rad/s 的微小脉动。
- 起跳：`scaleX ≈ 0.92`、`scaleY ≈ 1.10`，随后沿飞行进度回正；身体倾角随弧线轻微变化。
- 落地：从 `scaleX = 1.23 / scaleY = 0.76` 在 220 ms 内 ease-out 回正；同时绘制扩散落地光环。
- 坠落：角色继续下坠并旋转，0.88 s 后进入结束态。

绘制代码不修改游戏状态，因此渲染帧率和物理正确性解耦。

### 2.4 HUD 与命中穿透

HUD 与底部蓄力条使用 ArkUI 声明式组件叠加在 Canvas 上方。整层 Column 设置：

```ts
.hitTestBehavior(HitTestMode.None)
```

这样按钮以外的屏幕区域（包括得分区域）都能把长按事件传递到 Canvas，实现“任意位置蓄力”。结算面板默认参与命中测试，因此会遮挡并接管底下的游戏触摸。

## 3. 输入与蓄力模块

文件：`entry/src/main/ets/pages/Index.ets`、`entry/src/main/ets/game/GameEngine.ets`

### 3.1 输入路径

Canvas 的 `onTouch` 只处理三种事件：

- `TouchType.Down`：若当前状态为 `Ready`，记录 `chargeStartedAt = Date.now()`，进入 `Charging`；返回 `true` 时记录主触点 `activeTouchId`。
- `TouchType.Up`：只接受主触点抬起；调用 `releaseCharge(Date.now())`。
- `TouchType.Cancel`：直接取消蓄力，恢复 `Ready`。

多指时，非主手指按下或抬起会被过滤，避免蓄力过程中被第二根手指打断。页面隐藏时也会主动取消蓄力并暂停帧循环。

### 3.2 蓄力参数

`GameConfig` 中的核心参数：

| 参数 | 值 |
| --- | --- |
| 最大蓄力时间 | 1150 ms |
| 最短跳跃距离 | 72 |
| 最长跳跃距离 | 315 |
| 最短飞行时间 | 0.44 s |
| 最长飞行时间 | 0.62 s |
| 弧线高度 | 96–132 |

公式：

```text
progress = clamp((releaseTime - pressTime) / 1150ms, 0, 1)
distance = 72 + (315 - 72) × progress
duration = 0.44 + (0.62 - 0.44) × progress
height   = 96 + (132 - 96) × progress
```

起跳阶段使用正弦弧线：

```text
x(t) = fromX + distance × t
y(t) = surfaceY - sin(πt) × height
```

这样落点计算是可解释、可测试的，同时起跳与落地高度都精确落回平台顶面。

### 3.3 帧驱动

页面在 `onCanvasReady` 后创建 HarmonyOS `displaySync` 实例，并把回调设置为 60 fps：

```ts
frameSync.setExpectedFrameRateRange({ expected: 60, min: 30, max: 120 });
frameSync.on('frame', this.frameHandler);
frameSync.start();
```

每帧把以纳秒为单位的时间戳换算为秒，并把 `dt` 上限钳制为 50 ms，避免应用切回前台或系统卡顿时角色瞬移。`onPageHide/aboutToDisappear` 停止帧回调，`onPageShow` 恢复。

## 4. 落地判定模块

文件：`GameEngine.resolveLanding()`、`PlatformFactory.ets`

### 4.1 成功判定

当飞行进度达到 1：

```text
landingX = fromX + jumpDistance
success = next.x - next.width/2 ≤ landingX ≤ next.x + next.width/2
perfect = |landingX - next.x| ≤ 16
```

成功后把 `landingX` 直接作为角色新位置，而不是吸附到中心；玩家可以落在平台边缘，下一跳从实际位置起跳。然后：

1. `currentIndex += 1`
2. 补充下一块平台（保持 `currentIndex + 1` 始终存在）
3. 更新相机目标
4. 进入 `Landing`，展示压扁回弹并结算得分
5. 220 ms 后回到 `Ready`

### 4.2 失败判定

落点在下一平台顶面之外（短跳落入空隙或超远跳过头）时：

1. 进入 `Falling`，保留当前落点横坐标。
2. 施加重力，角色向屏幕下方坠落并缓慢右移、旋转。
3. 0.88 秒后进入 `GameOver`，停止计分。

### 4.3 平台间距的可跳性

`PlatformFactory.createNext` 将中心距强制夹在 `[152, 224]`。平台宽度范围为 `[86, 116]`，初始平台宽 122。

最不利情况：角色落在当前平台最右边缘，离平台中心 `+61`，则到下一平台中心的距离为：

```text
224 + 61 = 285 < MAX_JUMP_DISTANCE (315)
```

因此任何一次成功落地后，下一平台中心一定在可跳范围之内；同时最小跳跃距离 72 与平台宽度约束保证玩家仍需通过蓄力控制来命中平台，而不是随便轻点都能成功。

### 4.4 相机

相机目标是让当前平台和下一平台都进入视口：

```text
anchor = 104
如果下一平台右边缘会超出安全区，则缩小 anchor
anchor = clamp(anchor, 58, 132)
cameraTargetX = current.x - anchor
```

每帧用指数平滑靠近目标：

```text
cameraX += (cameraTargetX - cameraX) × (1 - exp(-8 × dt))
```

蓄力/正常跳跃时，相机保持平台构图。若单次跳跃的横坐标超过视口 66% 处，将相机目标向角色方向前推；这样“跳过头”时角色仍然可见，落地/结束后相机再平滑回到平台构图。

## 5. 计分与持久化模块

文件：`GameEngine.applyPerfectScore()`、`Index.syncHud()`、`entry/src/main/ets/data/BestScoreStore.ets`

### 5.1 计分规则

| 情况 | 得分 | 中心连击 |
| --- | --- | --- |
| 普通落地 | `+1` | 清零 |
| 第 1 次中心命中 | `+2` | 1 |
| 第 2 次 | `+3` | 2 |
| 第 3 次 | `+4` | 3 |
| 第 4 次及以后 | `+5` | 继续累加 |

公式：

```text
perfectGain = 2 + min(streak - 1, 3)
```

`centerStreak` 驱动 HUD 的“完美连击 ×N”胶囊；`maxCenterStreak` 和 `perfectCount` 保留给结算页。普通落地或本局结束会把当前连击清零，但本局最高连击仍保留用于展示。

### 5.2 局内同步

`GameEngine` 不依赖 ArkUI；页面在每个渲染帧后比较引擎字段与 `@State`：

```ts
if (this.engine.score !== this.score) {
  this.score = this.engine.score;
  if (this.score > this.bestScore) this.bestScore = this.score;
}
```

只有分值、蓄力整数百分比或连击数变化时才更新 `@State`，避免每帧触发无意义的 HUD 重建。蓄力百分比取整后展示，Canvas 内部仍使用连续值。

### 5.3 最高分持久化

`BestScoreStore` 使用：

```ts
preferences.getPreferences(context, 'harmony_jump_preferences')
key = 'best_score'
```

最高分在本局结束、页面隐藏、页面销毁时写入，并通过页面里的 `saveChain` Promise 队列串行执行，保证并发保存的顺序。加载完成前不会用初始值 `0` 覆盖已有存档；如果加载返回的存档低于本次已经取得的新高分，会补一次保存。

### 5.4 结束与重新开始

`GameEngine` 进入 `GameOver` 后页面显示结算层，并锁定 Canvas 输入。点击「再来一局」：

1. `engine.reset()`：重建平台序列、清零分数/连击/反馈、把相机重置到初始构图。
2. 清空页面中的结束态和 `@State` 分数。
3. 以当前持久化最高分作为新一局的 `bestAtRoundStart`，用来判断“新纪录”徽标。

## 6. 生命周期与异常处理

- Ability 创建时设置全屏、隐藏状态栏/导航栏、保持亮屏；窗口配置失败只记录日志，不阻断页面加载。
- 页面初始化使用 `UIContext.getHostContext()` 获取 UIAbilityContext，不使用已废弃的全局 `getContext`。
- Preferences 的打开、读取、写入各自 `try/catch` 并写入 hilog；失败时游戏仍可继续，最高分显示为 0 或沿用内存值，不会崩溃。
- 页面隐藏时停止 `displaySync`、取消未完成的蓄力，避免后台耗电和返回时误起跳。

## 7. 可扩展点

- 音效/震动：在 `GameEngine` 的 `startJump / resolveLanding / fallShort` 中派发事件，或由页面比较阶段变化后调用 HarmonyOS 音频/振动能力。
- 美术主题：替换 `GameRenderer.PALETTES`、天空/地面渐变和角色绘制函数；全部是矢量 Canvas，不依赖位图素材。
- 难度曲线：按当前分数逐步缩窄平台宽度或调整中心让利；约束仍由 `GameConfig` 和平台工厂保证。
- 排行榜/账号：当前明确不做；若要加入，应把最高分存储替换为服务端同步，并保留本地兜底。
