# HarmonyJump 交付说明（设备受限调试包）

## 结论先说

本目录中的 HAP **不是可面向任意用户分发的安装包**。

- 它使用华为 **debug 调试证书与 debug Profile** 签名，Profile 仅授权 **2 台调试设备**，有效期至 **2027-12-18**。
- HarmonyOS 普通用户不能像安装 APK 一样自由侧载 HAP；调试包需要设备在 Profile 白名单内，并通过开发者模式 + `hdc`/DevEco 安装。
- 因此它只适合在已授权的当前测试手机 PLR-AL80 上做内部验证，**不能满足“别人下载到手机即可直接安装”的要求**。

满足“任意用户下载后无需电脑直接安装”的方式只有正式发布路径，见下文「替代分发方案」。

## 本目录文件

- `HarmonyJump-1.0.0-PLR-AL80-API26-debug-device-bound.hap`
  - 包名：`com.example.harmonyjump`
  - 版本：1.0.0（versionCode 1000000）
  - 大小：363,402 字节
  - SHA-256：`F3EE536A454BC98F7CC8BEE0DFE46DE5A2DC89D8E90935ABFB06EACC0B97DB51`
  - 签名：`SHA256withECDSA`，华为开发者调试证书；`hap-sign-tool verify-app` 通过
  - Profile：`debug`，`app_gallery` 签发，授权 2 台设备，有效期至 2027-12-18
  - 构建配置：debug 构建，目标/最低 API 12，编译 SDK 26.0.1

本目录没有附带 `.p12`、`.cer`、`.p7b` 等私密签名材料。

## 当前设备验证状态

- 上一次同源构建的 HAP 曾在当前测试手机 PLR-AL80（HarmonyOS 7.0.0.111，API 26）上通过 `hdc install -r` 安装成功。
- 当时手机锁屏，启动被系统拒绝（`10106102 The device screen is locked`），未能完成打开应用后的手动验收。
- 本次整理时 `hdc list targets` 无设备，当前 HAP 副本尚未重新在设备上安装/启动。

## 已授权调试设备的手动安装步骤

需要 Windows 电脑、USB 数据线、已开启开发者模式与 USB 调试，并在手机弹窗中授权：

```powershell
$hdc = '<DevEco Studio 安装目录>\sdk\default\openharmony\toolchains\hdc.exe'
& $hdc list targets
& $hdc -t <设备号> install -r '<本目录>\HarmonyJump-1.0.0-PLR-AL80-API26-debug-device-bound.hap'
& $hdc -t <设备号> shell bm dump -n com.example.harmonyjump
```

安装后解锁手机，从桌面点击「跳一跳」即可运行（应用无需联网）。

## 替代分发方案（面向普通用户，需正式发布）

### A. 华为应用市场（AppGallery）正式发布 —— 最通用

最终用户从 AppGallery 下载安装，无需电脑、无需开发者模式。需要：

1. 已实名的华为开发者账号（个人或企业）。
2. 在 AppGallery Connect 创建应用，包名 `com.example.harmonyjump`。
3. 使用正式发布证书（release）和正式 Profile，而不是本目录的 debug 材料；重新生成 release 签名的 `.app` 包。
4. 准备应用图标、截图、简介、隐私政策说明、年龄分级；本游戏不联网、不收集个人信息。
5. 上传 `.app` 提交审核，审核通过后上架。

这是唯一能同时满足“任意用户、无需电脑、直接安装”的合规路径。

### B. AppGallery Connect 内部测试 / 公开测试

适合小范围用户，无需完整公开上架，但同样需要 release 签名和 AGC 应用记录；测试用户通过 AppGallery 接受邀请安装，无需电脑。

### C. 企业应用分发

如果目标用户属于同一组织，可申请华为企业开发者账号，使用企业证书与 Profile，通过企业 MDM/内部应用市场分发，可实现受管理设备的无电脑安装。个人开发者无法使用此路径。

### D. 把目标设备加入调试白名单（当前包可用的唯一方式）

在 AppGallery Connect 的调试 Profile 中添加目标手机的 UDID，重新生成 Profile，再重新签名。限制：

- 调试设备数量有上限；
- 仍需电脑 + hdc 或 DevEco 安装；
- 签名有效期最长一年；

这不是面向公众的分发方式，且不满足“无需电脑”。

## 需要你提供什么才能继续完成公众可分发包

至少要提供以下之一：

- 正式发布签名材料：release `.p12`、`.cer`、`.p7b` 及密码；或
- 允许登录你的华为开发者账号，在 AGC 中创建 release 证书与 Profile。

另需确认：应用市场上架信息（应用名、简介、隐私政策、截图等）和是否接受华为审核流程。

在这些条件就绪前，本工程只能交付“已授权的调试设备可安装”的内部 HAP，不能交付普适的 `.hap`/`.app` 安装包。
