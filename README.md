# TiebaPure-iOS

[![上游 iOS CI](https://github.com/infinityf4p/TiebaPure-iOS/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/infinityf4p/TiebaPure-iOS/actions/workflows/ci.yml?query=branch%3Amain)
[![License](https://img.shields.io/badge/license-GPL--3.0--only-blue)](LICENSE)
[![上游发行版](https://img.shields.io/github/v/release/infinityf4p/TiebaPure-iOS)](https://github.com/infinityf4p/TiebaPure-iOS/releases/latest)

基于 SwiftUI 的第三方百度贴吧客户端，支持 iOS 16.4 及更高版本。

## 来源与修改

本仓库是 [infinityf4p/TiebaPure-iOS](https://github.com/infinityf4p/TiebaPure-iOS) 的衍生版本，基于上游 [v1.4.15（`5a87225`）](https://github.com/infinityf4p/TiebaPure-iOS/commit/5a87225190d6a79b1e3ad3b7d846edd407d416c7)。当前源码版本为 **1.5.7（Build 67）**，不是上游正式发行版。保留上游及第三方许可，本衍生版本继续采用 [GPL-3.0-only](LICENSE)。

相对上游的修改：

- **1.5.0 / 60：** 适配 iPhone Duo 系统竖排工具栏与可拖动双栏，切换尺寸时保留当前帖子；修复 iOS 27 首页重选刷新，改进深色层次、排版和媒体预览。
- **1.5.1 / 61：** 首页、吧列表、主帖与回复统一为圆角卡片，搜索、消息、个人帖子和离线阅读复用相同组件；进吧列表在辅助功能大字号下改用单列。
- **1.5.2 / 62：** 统一发帖和回复入口、编辑器及附件工具的外观，按键盘和工具区调整编辑空间；收藏、历史、关注、粉丝和设置沿用卡片或表单样式。本轮不改变发帖、回复、草稿、收藏或登录的业务规则。
- **1.5.3 / 63：** iPhone Duo 折叠时保留系统竖排工具栏，让它浮在阅读卡片上，不再独占一列；正文和按钮避开工具栏，展开双栏和回复编辑界面不变。
- **1.5.4 / 64：** 标题、摘要、正文和媒体一起延伸到竖排工具栏下方，而不只是加宽卡片。点赞、菜单、筛选等操作行仍避开工具栏。
- **1.5.5 / 65：** 统一进吧页的输入框、分区图标和吧标，最近浏览与关注贴吧改用横向的贴吧卡片。最近浏览默认展示 4 条，全部记录仍可展开；管理与辅助功能大字号使用单列。
- **1.5.6 / 66：** iPhone Duo 展开后竖屏改用单栏，横屏保留双栏；调整分隔线时短暂显示左栏占比，切换布局时保留当前帖子。
- **1.5.7 / 67：** 修复从首页和帖子打开多图预览时当前图片向左跳动、右侧露出下一张的问题。

## 截图

<p align="center">
  <img src="docs/images/home-light.png" width="31%" alt="未登录访客首页" />
  <img src="docs/images/thread-guest-light.png" width="31%" alt="未登录访客帖子详情" />
  <img src="docs/images/search-light.png" width="31%" alt="未登录访客搜索结果" />
</p>

<p align="center"><sub>未登录访客模式下的公开内容</sub></p>

## 功能

**浏览**（无需登录）

- 首页推荐、进吧、吧内列表，「最新 / 精华」分类，可按回复时间或发帖时间排序
- 搜索主题与回复，吧内搜索
- 帖子详情、楼中楼、图片缩放与保存、视频播放

**登录后**

- 消息：回复我的、@我的
- 关注或取消关注用户、贴吧，查看关注与粉丝列表
- 收藏帖子，收藏保存在贴吧账号里，与官方客户端同步；收藏列表支持搜索、按阅读进度筛选和批量取消
- 贴吧签到：一键为关注的贴吧签到，也可以设置每天第一次打开时自动签到
- 主贴、楼层、楼中楼点赞
- 发布文字主题，回复帖子、楼层与楼中楼；回复支持最多 9 张图片，编辑器支持贴吧表情和本机草稿
- 编辑本人资料（昵称、简介和性别）

注意！发布、回复和个人资料编辑目前仅为实验性功能，均通过非官方接口完成，可能存在风险，会触发百度官方风控导致删帖等。

**本机功能**

- 关键词 / 用户 / 贴吧屏蔽
- 浏览历史支持搜索、筛选和批量管理，上限 500 条；阅读位置自动恢复，上限 500 条
- iPhone Duo 内屏横屏和 iPad 宽屏使用双栏，Duo 内屏竖屏使用单栏；拖动分隔线可调整栏宽并查看左栏占比（iOS / iPadOS 26 及以上）
- iPhone Duo 折叠时，首页、吧内、搜索结果和帖子中的文字和媒体可在系统竖排工具栏下滚动；独立操作按钮避开工具栏
- 外观可跟随系统或手动选择浅色 / 深色，支持「减弱动态效果」
- 深链接 `tiebapure://thread/...`、`tiebapure://forum/...`，以及 Safari 分享菜单中的「用 TiebaPure 打开」


## 下载

从本仓库 [`v1.5.7` Release](https://github.com/LookoutY/TiebaPure-iOS/releases/tag/v1.5.7) 下载 **未签名** IPA，安装前需要使用自己的证书签名。IPA 不进入源码提交。[`v1.5.5` Release](https://github.com/LookoutY/TiebaPure-iOS/releases/tag/v1.5.5) 仍保留；[上游 Releases](https://github.com/infinityf4p/TiebaPure-iOS/releases/latest) 不包含本衍生版本。

## 构建

App 最低支持 iOS 16.4，使用 XcodeGen 2.45.x 生成工程。要启用 iPhone Duo 的系统竖排工具栏，请使用 iOS 27.1 或更新版本的 SDK 构建。本版使用 Xcode 27.3 和 iOS 27.2 模拟器验证。

```bash
xcodegen generate --spec project.yml
```

```bash
xcodebuild -project TiebaPure.xcodeproj -scheme TiebaPure \
  -destination 'generic/platform=iOS Simulator' build
```

## 开发交接

继续维护这个衍生版本，请先读[开发交接文档](docs/HANDOFF.md)：包含版本改动、代码入口、离线复现和打包流程，以及尚未验证的设备场景。

## 开源许可

TiebaPure-iOS 以 [GPL-3.0-only](LICENSE) 发布，不提供任何担保。项目使用的 [SwiftProtobuf](https://github.com/apple/swift-protobuf) 采用 [Apache-2.0 许可证及 Runtime Library Exception](LICENSES/SwiftProtobuf-Apache-2.0.txt)。

## 声明

本项目与百度公司、百度贴吧官方无隶属、授权或认可关系。

“百度”“贴吧”及相关名称与标识归其各自权利人所有。

## 感谢

感谢 [TiebaLite](https://github.com/HuanCheng65/TiebaLite) 为项目早期开发提供参考，也感谢 [aiotieba](https://github.com/lumina37/aiotieba) 对贴吧协议的整理与开源实现。

感谢[LINUX DO](https://linux.do/) 社区的支持。
