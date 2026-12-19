# 验证记录

## 测试环境

- Windows 主机，工程源码位于中文工作目录，构建时复制到 ASCII 路径 `D:\harmonyjump-build`。
- DevEco Studio 26.0.1（`DS-261.23567.138.36.2601450`）。
- HarmonyOS SDK 26.0.1（`sdk/default`，API 26 编译器；工程声明 compatible/target API 12）。
- Hvigor 6.26.22，Node 24.14.1。

## 已验证：ArkTS 编译与 HAP 打包

构建命令（使用 DevEco 自带 Hvigor；等价于 DevEco 的 Make Module）：

```powershell
$env:JAVA_HOME = 'D:\deveco\DevEco Studio\jbr'
$env:DEVECO_SDK_HOME = 'D:\deveco\DevEco Studio\sdk'
$env:PATH = 'D:\deveco\DevEco Studio\tools\node;D:\deveco\DevEco Studio\jbr\bin;' + $env:PATH
& 'D:\deveco\DevEco Studio\tools\hvigor\bin\hvigorw.bat' `
  assembleHap --mode module -p product=default -p module=entry@default `
  -p buildMode=debug --no-daemon
```

结果：

```text
> hvigor Finished :entry:default@CompileArkTS... after 3 s 242 ms
> hvigor Finished :entry:default@PackageHap... after 455 ms
> hvigor WARN: No signingConfig found for product default
> hvigor BUILD SUCCESSFUL in 7 s 326 ms
```

- 产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`
- HAP 大小：325,037 字节（约 317 KB；不同构建环境可能略有差异）。
- 除“未配置签名”外没有 ArkTS 编译警告或资源编译错误。
- 未配签名不影响编译，但无法直接安装；DevEco 自动签名后会生成可安装的 HAP。

又把交付 ZIP 解压到全新的 ASCII 目录 `D:\harmonyjump-delivery-check\HarmonyJump` 后重新执行了同样的全量构建，确认压缩包本身包含完整工程：

```text
> hvigor Finished :entry:default@CompileArkTS... after 38 s 507 ms
> hvigor Finished :entry:default@PackageHap... after 615 ms
> hvigor BUILD SUCCESSFUL in 1 min 38 s 111 ms
34 tasks in total: 34 executed, 0 up-to-date
```

干净解压构建的 HAP 为 325,037 字节，SHA-256：

```text
9D832C2A93F46210B04A83B16B10C16A9EAA30141E2BB5C3082405FFDE25A29F
```

## 已验证：纯逻辑回归

从工程原样复制以下文件，改为 `.ts` 后用 TypeScript 4.9.5 编译并在 Node 中执行：

- `GameConfig.ets`
- `GameTypes.ets`
- `PlatformFactory.ets`
- `GameEngine.ets`

共 **246 条断言全部通过**，覆盖：

- 初始中心目标位于可跳范围内；
- 第一次中心命中得到 2 分，平台索引前进；
- 连续 5 次中心命中得到 `+2/+3/+4/+5/+5`，总分 19；
- 偏离中心的有效落点只得到 1 分并清零连击；
- 蓄力为 0 的短跳坠落后进入 `GameOver`，分数不增加；
- 满蓄力跳过头同样进入 `GameOver`；
- 100 组随机生成平台的中心距、宽度和边缘不重叠约束全部成立；
- 100 次跳跃过程中相机始终同时框住当前平台与目标平台；
- 长跳过头时相机会跟踪角色，角色横向位置最大值 312 < 390，不会飞出视口；
- 取消蓄力可恢复到 `Ready` 且缩放归位。

结果末尾：

```text
PASS  100 generated gaps stay inside the jump envelope
PASS  100 generated widths stay inside their range
PASS  camera always frames current and target platforms
PASS  overshoot reaches GameOver while tracking
PASS  overshooting player stays inside the viewport (max x 312.0)
PASS  cancelCharge returns to Ready
--- RESULT: PASS 246 / FAIL 0 ---
```

测试代码是开发期临时工具，没有放进交付工程以免影响 HAP 构建。

## 未验证：设备端手动流程

本机没有已下载的 HarmonyOS 模拟器系统镜像（`C:\ProgramData\huawei\Sdk` 为空），`hdc list targets` 也没有连接真机，因此以下验收项没有在本机实测：

- 真实 Canvas 的触摸长按与松手时序；
- 真实 Preferences 文件在应用重启后的最高分恢复；
- 模拟器/真机上的画面观感与性能。

尝试直接启动 DevEco 自带 ArkUI Previewer 以渲染页面时，Previewer 在初始化图形窗口阶段崩溃，无法得到有效 UI 预览。这一失败发生在加载页面代码之前，不能作为页面运行结果。

建议在配置签名后在 API 12+ 模拟器或 HarmonyOS 真机上完成 `README.md` 中的手动验收清单。若设备端出现编译之外的问题，优先检查：

1. 工程是否被解压到纯 ASCII 路径（中文路径会在 Sync 阶段直接失败）；
2. 设备 API 是否 ≥ 12；
3. 是否已配置自动签名或有效调试证书；
4. 是否允许应用获取本地存储（Preferences 不需要额外权限，但应用沙箱必须正常初始化）。

## 构建复现注意

- 本机第一次构建在中文路径下失败，错误为 `Invalid project path`；复制到 `D:\harmonyjump-build` 后编译通过。这与工程代码无关，是 Hvigor 的路径限制。
- 工程没有 `hvigorw` 包装器；在 DevEco 中打开由 IDE 执行构建即可。如果要用命令行，调用 DevEco 安装目录下的 `tools/hvigor/bin/hvigorw.bat`，并设置 `JAVA_HOME` 和 `DEVECO_SDK_HOME`。
