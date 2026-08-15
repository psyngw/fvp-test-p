# FVP Alpha Test (iOS)

验证 `FVP + VP9 Alpha WebM` 透明视频在 **iPhone 12 (iOS 14, TrollStore)** 上的播放。

## 播放逻辑

`lib/main.dart`：

1. 优先尝试网络视频源：`http://192.168.5.83:8000/alpha_test.webm`
2. 网络源失败（超时 8 秒或初始化错误）时，自动回退到本地 asset：`assets/alpha_test.webm`
3. 页面背景为蓝色，用于验证视频透明区域是否透出 Flutter 背景

## 素材

- `assets/alpha_test.webm`：人工生成的透明背景 + 红色方块 VP9 Alpha WebM（512×512, 30fps, 3s）
- 用 `ffprobe` 验证过：`codec_name=vp9`，`tags.alpha_mode=1`

## iOS 14 兼容：AVFAudio 弱链接补丁

**背景**：iOS 17 SDK 起，`AVAudioSession` 会被链接到 iOS 17 才引入的 `AVFAudio.framework`。老系统（iOS 14/15/16）没有该框架，dyld 启动即崩：

```
dyld: dependent dylib '/System/Library/Frameworks/AVFAudio.framework/AVFAudio'
      not found for 'Runner.app/Runner'
```

**修复**：`tools/patch_avfaudio_weak.py` 在构建后扫描 `Runner.app` 内所有 Mach-O，把 `AVFAudio` 的强链接 `LC_LOAD_DYLIB` 改成弱链接 `LC_LOAD_WEAK_DYLIB`。老系统上框架缺失被跳过（符号降级为 NULL，ObjC nil 消息 no-op）；iOS 17+ 正常加载。TrollStore 安装时会对全部二进制重签，补丁不影响签名。

**状态：已打 AVFAudio 弱链接补丁，但 iOS 14 上仍启动闪退（缺另一个库，未定位）。** 详见测试记录指南 `fvp_alpha_test_codex_guide.md` 第 17 节。

## iOS 配置要点

- 部署目标 `IPHONEOS_DEPLOYMENT_TARGET = 13.0`，兼容 iOS 14
- `Info.plist` 已加 `NSAppTransportSecurity/NSAllowsArbitraryLoads`（允许 HTTP 局域网源）
- `Info.plist` 已加 `NSLocalNetworkUsageDescription`（iOS 14+ 局域网权限说明）

## GitHub Actions 打包未签名 IPA

`.github/workflows/ios-test.yml`：

- 触发器：`workflow_dispatch`（手动）
- 步骤：macOS runner → Flutter stable → `flutter build ios --release --no-codesign` → 打包 `Payload/Runner.app` 为 zip → 上传 artifact

### 触发方法

1. 打开仓库 <https://github.com/psyngw/fvp-test-p>
2. 顶部 **Actions** 标签页
3. 左侧选择 **Build iOS Test**
4. 右侧点击 **Run workflow** → 保持 branch 为默认 → 点击 **Run workflow**
5. 等待构建完成（首次约 5-10 分钟，含 Flutter SDK 安装 + CocoaPods）
6. 构建完成后，在 workflow run 页面底部 **Artifacts** 区下载 `fvp-alpha-test-unsigned`
7. 解压得到 `fvp_alpha_test_unsigned.ipa`

### TrollStore 安装

1. iPhone 12 (iOS 14) 上安装并打开 TrollStore
2. 将 `fvp_alpha_test_unsigned.ipa` 通过 AirDrop / 文件 App 传到手机
3. 在文件 App 中点击该 ipa → 选择用 TrollStore 打开 → 安装
4. 安装后桌面出现 **Fvp Alpha Test**
5. 打开 App，确认网络源可达（`192.168.5.83:8000` 需与 iPhone 同局域网且服务在跑）
6. 预期：蓝色背景 + 红色方块，方块外透出蓝色

## 已知约束

- 只构建 ARM64（`ndk.abiFilters`），不用于 Android x86_64 模拟器
- IPA 未签名，只能通过 TrollStore 等安装，不能上架 App Store
