<!--
SPDX-FileCopyrightText: 2019-Present Christian Kußowski
SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat

SPDX-License-Identifier: AGPL-3.0-or-later
-->

<img src="https://raw.githubusercontent.com/krille-chan/fluffychat/refs/heads/main/assets/logo/img/banner.png">

[FluffyChat](https://fluffychat.im) 是一款开源、非营利的即时通讯应用，界面简洁可爱，基于 [Matrix](https://matrix.org) 协议，并使用 [Flutter](https://flutter.dev) 开发。我们的目标是为所有人提供一款易于使用且人人都能访问的即时通讯工具。

### Android 下载

- [下载最新版 Android APK](https://github.com/lvery/fluffychat/releases/latest/download/FluffyChat-Android.apk)
- [下载 Android App Bundle（AAB）](https://github.com/lvery/fluffychat/releases/latest/download/FluffyChat-Android.aab)

成功完成 Android 签名构建后，下载链接会自动更新为最新版本。

### 相关链接

- 🌐 [Weblate：帮助 FluffyChat 翻译成你的语言](https://hosted.weblate.org/projects/fluffychat/)
- 🌍 [加入社区](https://matrix.to/#/#fluffy-space:matrix.org)
- 📰 [在 Mastodon 获取动态](https://troet.cafe/@krille)
- 💝 [支持 FluffyChat 开发](https://de.liberapay.com/KrilleChritzelius)

<a href='https://ko-fi.com/krille' target='_blank'><img height='36' style='border:0px;height:36px;' src='https://storage.ko-fi.com/cdn/kofi5.png?v=3' border='0' alt='在 Ko-fi 上支持 FluffyChat' /></a>

### 应用截图

<img src="https://github.com/krille-chan/fluffychat-website/blob/main/public/img/screenshot_mobile.png?raw=true" height="300">
<img src="https://github.com/krille-chan/fluffychat-website/blob/main/public/img/screenshot_desktop.png?raw=true" height="300">

# 功能特色

- 📩 发送各种类型的消息、图片和文件
- 🤙 使用 Matrix RTC 进行视频通话
- 🎙️ 发送语音消息
- 📍 共享位置信息
- 🔔 推送通知
- 💬 不限数量的私聊和群组聊天
- 📣 可容纳大量成员的公开频道
- 🛠️ 丰富的群组管理功能，支持 Matrix 的各项功能
- 🔍 发现并加入公开群组
- 🎨 Material You 设计风格
- 😄 自定义表情符号和贴纸
- 🌌 Spaces（空间）
- 🔐 端到端加密
- 🔒 加密聊天记录备份
- 😀 表情验证和跨签名
……还有更多功能！

# 安装

请访问官方网站查看安装说明：

- https://fluffychat.im

# 配置与移动设备管理（MDM）

FluffyChat 支持通过 MDM 对 Android 和 iOS 进行配置（自 v2.10.0 起），Web 版本则支持通过 `config.json` 文件进行配置。

Android 版可配置的完整项目列表位于：

`/android/app/src/main/res/xml/app_restrictions.xml`

配置示例请参阅仓库中的 `config.sample.json` 文件。

# 如何构建

1. 构建 FluffyChat 需要安装 [Flutter](https://flutter.dev) 和 [Rust](https://www.rust-lang.org/tools/install)。

2. 克隆仓库：

```bash
git clone https://github.com/lvery/fluffychat.git
cd fluffychat
```

3. 在对应平台运行调试：

```bash
flutter run
```

### Web 版本

运行或构建 Web 版本前，请先执行一次以下命令：

```bash
./scripts/prepare-web.sh # 安装 Vodozemac
```

你也可以选择在与 FluffyChat 相同的路径下提供 `config.json` 文件进行配置。示例请参阅 `config.sample.json`。其中所有配置项均为可选项。

**请只修改确实需要更改的配置项。** 例如，如果只想更改默认 homeserver，只需修改 `defaultHomeserver`。

## 如何运行集成测试

需要先在本机安装 Docker。每次测试前都需要运行准备脚本：

```bash
./scripts/prepare_integration_test.sh
```

然后运行全部测试：

```bash
flutter test integration_test/mobile_test.dart
```

# 特别感谢

- 感谢 [Fabiyamada](https://github.com/fabiyamada) 设计 FluffyChat 的 Logo 和横幅。
- 感谢所有翻译者和测试人员！因为你们的帮助，FluffyChat 已支持十多种语言。
- 感谢 Matrix Foundation 创建并维护用于表情验证的 [表情翻译数据](https://github.com/matrix-org/matrix-spec/blob/main/data-definitions/sas-emoji.json)，该数据采用 Apache 2.0 许可证。
- 特别感谢 MTRNord、Sorunome 和 Advocatux。
