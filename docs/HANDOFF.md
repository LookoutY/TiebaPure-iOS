# TiebaPure-iOS 开发交接

这份文档面向后续接手的开发者或 agent。当前交付为 **TiebaPure 1.5.7（Build 67）**，最低部署版本为 **iOS 16.4**。

本交付基于上游 [infinityf4p/TiebaPure-iOS](https://github.com/infinityf4p/TiebaPure-iOS) 的 [5a87225（v1.4.15）](https://github.com/infinityf4p/TiebaPure-iOS/commit/5a87225190d6a79b1e3ad3b7d846edd407d416c7)，是按 [GPL-3.0-only](../LICENSE) 分发的衍生版本。用 `git diff 5a87225` 可以查看本工作树相对上游的修改。仅克隆上游不会得到下列改动；仅克隆衍生仓库也不会得到尚未推送的本地修改。

## 交付与改动

- 1.5.7 未签名 IPA 可从 [`v1.5.7` Release](https://github.com/LookoutY/TiebaPure-iOS/releases/tag/v1.5.7) 下载，本地对应 `build/TiebaPure-1.5.7-67-unsigned.ipa`。SHA-256：`73abf096616b3592371e83f643ebfa6136d497e5eceb7299e58e62b4d7029e8e`。安装前需要签名；`build/` 不随源码分发。
- 已发布的 1.5.5 包仍可从 [`v1.5.5` Release](https://github.com/LookoutY/TiebaPure-iOS/releases/tag/v1.5.5) 下载。
- 已发布的 1.5.2 包仍在衍生仓库的 [`v1.5.2` Release](https://github.com/LookoutY/TiebaPure-iOS/releases/tag/v1.5.2)，SHA-256：`85d5908215f9b6a467f27a8ff94377f4e5e3498c127f0fbd0e1fcfb1a6a09881`。
- **1.5.0 / 60：** 用新版 SDK 适配 Duo 原生竖排导航；放宽双栏左列默认宽度，允许拖动分栏，切换尺寸保留当前帖子。修了 iOS 27 重选首页不刷新的问题；同时拉开深色页面与卡片的颜色层次，收紧排版和媒体预览尺寸。也拆分了吧内排序菜单的 SwiftUI 表达式，解决新编译器的类型检查超时。
- **1.5.1 / 61：** 首页、进吧、吧内列表、主帖、楼层和楼中楼统一为有外边距的圆角卡片。个人帖子、搜索结果、消息、关注贴吧与离线阅读复用相同组件。进吧在辅助功能大字号下改用单列，吧名可以换行。
- **1.5.2 / 62：** 统一发帖入口、底部回复框、楼层回复按钮、编辑器和图片／表情／草稿工具。编辑区按键盘和工具区的可用空间调整；Duo 外屏继续使用系统右侧工具栏。收藏、历史、本地保存、关注与粉丝、搜索历史也改为卡片样式；设置和资料表单统一底色与间距，保留原生开关、选中态、滑动删除和批量管理。发帖、回复、草稿、收藏及登录的业务规则未改。
- **1.5.3 / 63：** Duo 外屏的首页、吧内、搜索结果和帖子卡片延伸到系统竖排工具栏下方，正文和控件避开工具栏。Duo 外屏、iPhone 17e 和 iPad mini 的 10 项 UI 测试通过；未验证真机开合。
- **1.5.4 / 64：** 正文、摘要和媒体使用卡片新增的宽度，可滚到系统工具栏下方；只有点赞、菜单、回帖和筛选等操作行保留工具栏避让。
- **1.5.5 / 65：** 重排「进吧」页的打开贴吧、最近浏览和关注贴吧。吧标统一为圆角方形，缺图时显示吧名首字；最近浏览默认预览 4 条，展开可看全部，管理界面为单列。打开贴吧、删除记录和签到沿用原有行为。
- **1.5.6 / 66：** Duo 内屏竖屏单栏、横屏双栏，旋转时保留当前帖子。调整双栏分隔线时显示实际左栏占比，停止后自动收起。
- **1.5.7 / 67：** 修复首页和帖子打开多图预览时当前页向左偏移、露出下一张。多图按全屏边界分页，底部操作仍遵循系统安全区。

## 从哪里开始改

### 卡片、排版和深浅色

- [ReaderCard.swift](../TiebaPure/Core/UI/ReaderCard.swift) 管结构，[TiebaPureTheme.swift](../TiebaPure/Core/UI/TiebaPureTheme.swift) 管语义色、字号样式、圆角与间距。滑动内容用 `ReaderCardStack` + `ReaderCard`；现有控件只需加外观时用 `readerCardSurface()`。默认卡片间距 8 pt、圆角 12 pt；标准／双栏的外边距分别为 12／8 pt，内容内边距分别为 16／12 pt。
- 原生 `List` 需要 `selection`、`onDelete` 或 `swipeActions` 时，用 `readerListCard()`，保留原列表。原生 `Form` 用 `readerSettingsSurface()`。可编辑输入面用 `readerFieldSurface(isFocused:)`；底部固定操作用 `readerDock()`，让正文与底部卡片对齐，同时尊重键盘、Home Indicator 和右栏安全区。
- [ForumThreadRow（在 ForumThreadsView.swift）](../TiebaPure/Features/Forum/ForumThreadsView.swift) 由首页、吧内、搜索和个人主页共用，`Presentation` 主要决定行首显示吧名还是作者。主帖和楼层走 [PostRowView](../TiebaPure/Features/Thread/PostRowView.swift)，楼中楼展开与阅读位置定位在 [ThreadDetailView](../TiebaPure/Features/Thread/ThreadDetailView.swift)，本地快照在 [SavedThreadsView](../TiebaPure/Features/Settings/SavedThreadsView.swift)。
- 正文、摘要和楼中楼的字号／行距规则在 [ReadingPreferences.swift](../TiebaPure/Domain/Models/ReadingPreferences.swift)，文本组装与可选择正文在 [ContentBlockView.swift](../TiebaPure/Features/Thread/ContentBlockView.swift)。媒体大小从 [MediaGridView.swift](../TiebaPure/Core/UI/MediaGridView.swift) 的 `ForumFeedMediaLayoutPolicy`、[ImageViewer.swift](../TiebaPure/Features/Media/ImageViewer.swift) 的 `InlineImageLayoutPolicy` 和 [VideoPlayerView.swift](../TiebaPure/Features/Media/VideoPlayerView.swift) 入手。改尺寸后要验证点图、关闭全屏回到原缩略图、手动加载和节省流量模式；不要把缩略图与全屏原图的策略合并。
- [ImageViewer.swift](../TiebaPure/Features/Media/ImageViewer.swift) 的 `FullScreenImagePager` 使用 `UIPageViewController`，使页面按全屏宽度对齐。SwiftUI 分页 `TabView` 会把 Duo 右侧安全区加进分页定位，即使外层已经铺满窗口；不要把这个内边距加回图片页。

### Duo、分栏和导航

- [ReaderSplitLayout.swift](../TiebaPure/Core/UI/ReaderSplitLayout.swift) 使用原生 `NavigationSplitView`。`readerLayoutSizeClass` 为首页、进吧和分栏提供同一个布局依据：手机按不含键盘影响的窗口比例识别竖屏并走单栏，iPad 继续使用实际 size class。`ReaderSplitColumnWidthPolicy` 提供系统栏宽范围；占比按实际左栏宽度除以分栏容器宽度，不接管系统拖动。
- [HomeView.swift](../TiebaPure/Features/Home/HomeView.swift) 的 `HomeSplitDetailBridgePolicy` 和 [ForumHubView.swift](../TiebaPure/Features/ForumHub/ForumHubView.swift) 的 `ForumHubSplitDetailBridgePolicy` 负责在两种版式间迁移当前帖子路由。改跳转时一起测左栏点帖／搜索命中、右栏替换详情、缩窄后返回，以及普通手机的独立导航栈。
- `readerVerticalBarEdges` 读取 iOS 27.1+ 的 `toolbarVerticalEdge`，用编译和运行时可用性检查回退到旧系统。系统仍负责 Duo 的竖排栏；`readerContentUnderVerticalBar()` 只让紧凑窗口的阅读滚动区延伸到这条边。标题、正文和媒体用常规卡片内边距。仅给操作行加 `readerCardControlsClearOfBar()` 或 `readerCardControlPadding(_:)`，不要给整张卡片设置工具栏避让。不改底部回复框、输入界面和双栏，打开「降低透明度」时也保留原布局。`ThreadDetailView.searchInOverflow` 会在窄的横排栏把「搜索本吧」移到「更多」，给当前贴吧入口留空间。[RootView.swift](../TiebaPure/App/RootView.swift) 的 `TabSelectionObserver` 同时承接旧 `UIViewController` 和现代 `UITab` 回调；在详情里点首页只返回列表，已在首页时再点才刷新。

### 发帖、回帖和编辑器

- 路径是「我的 → 设置 → 发帖与互动」→ [ContentSubmissionSettingsStore](../TiebaPure/Domain/Models/ContentSubmissionSettings.swift) → [ForumThreadsView](../TiebaPure/Features/Forum/ForumThreadsView.swift) 或 [ThreadDetailView](../TiebaPure/Features/Thread/ThreadDetailView.swift) → [`ContentComposerPresentation`](../TiebaPure/Features/Compose/ContentComposerPresentation.swift) → [`ContentComposerView`](../TiebaPure/Features/Compose/ContentComposerView.swift)。默认发帖和点赞开启，回帖关闭；写入入口和提交仍受开关及登录状态控制。
- 横排吧页的「发帖」在分类卡片里，也可从「更多」进入；竖排时用系统工具栏。整帖底部是 `ContentReplyEntryBar`，单楼层／楼中楼按钮由 [PostRowView.swift](../TiebaPure/Features/Thread/PostRowView.swift) 的 `ThreadPostMetadataView` 渲染。导航标题不是可靠的按钮父元素：Duo 上「取消」「发送」可移出横向导航栏，UI 测试用 `content-composer-cancel` / `content-composer-send` 找按钮。
- `ContentComposerPresentation` 管草稿恢复、恢复异常和风险确认，`ContentComposerView` 管输入、表情盘、附件与关闭确认。[ContentSubmission.swift](../TiebaPure/Domain/Models/ContentSubmission.swift) 的 `ContentSubmissionTarget` 区分新主题、整帖、楼层和楼中楼；[ContentDraft.swift](../TiebaPure/Domain/Models/ContentDraft.swift) 和 [ContentSubmissionCoordinator.swift](../TiebaPure/Core/State/ContentSubmissionCoordinator.swift) 管草稿存储和发送。改外观时不要重置草稿、丢失目标或改变提交成功后的跳转；发帖仍为文字主题，回帖最多 9 张图片。

## 本地复现和构建

当前验证环境：**Xcode 27.3 / SDK 27.3，iOS 27.2 模拟器，XcodeGen 2.45.0**。只编译现有工程不需 XcodeGen；新增源文件、修改目标或发新版时，从 [project.yml](../project.yml) 重新生成 `TiebaPure.xcodeproj`。`SwiftProtobuf` 固定为 [Package.resolved](../TiebaPure.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved) 中的 1.38.1。上游 [CI](../.github/workflows/ci.yml) 仍固定 Xcode 26.6 / iOS 26.5，并未随本地工具链升级。

### 在 Workspace 下开一个新的测试目录

以下命令在现有 `TiebaPure-iOS` 根目录执行。同一轮可以复用生成的 Xcode 数据，下一轮用新的目录，以免复用旧 `.xcresult` 或已有测试账号状态。

```bash
repo="$(pwd -P)"
mkdir -p "$repo/build"
run="$(mktemp -d "$repo/build/agent.XXXXXX")"
mkdir -p "$run/tmp" "$run/home" "$run/cache" "$run/devices"
export TMPDIR="$run/tmp/" XDG_CACHE_HOME="$run/cache"

tbxc() {
  HOME="$run/home" CFFIXED_USER_HOME="$run/home" xcodebuild \
    -project "$repo/TiebaPure.xcodeproj" -scheme TiebaPure \
    -derivedDataPath "$run/DerivedData" \
    -clonedSourcePackagesDirPath "$run/SourcePackages" \
    -packageCachePath "$run/cache/Packages" \
    -onlyUsePackageVersionsFromResolvedFile "$@"
}
tbsim() { xcrun simctl --set "$run/devices" "$@"; }

xcodebuild -version
tbsim list runtimes
tbxc -resolvePackageDependencies

phone="$(tbsim create 'TiebaPure QA' com.apple.CoreSimulator.SimDeviceType.iPhone-17e \
  com.apple.CoreSimulator.SimRuntime.iOS-27-2)"
tbsim bootstatus "$phone" -b
tbxc "-DVTSimulatorSetLocation=$run/devices" \
  -destination "platform=iOS Simulator,id=$phone" \
  -parallel-testing-enabled NO -resultBundlePath "$run/offline.xcresult" \
  test -only-testing:TiebaPureTests -skip-testing:TiebaPureTests/AnonymousLiveSmokeTests
```

若测试 Duo，设备类型改为 `com.apple.CoreSimulator.SimDeviceType.iPhone-Duo`；本机 iOS 27.2 Duo 对应的 runtime 是 `com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4`，不是通用 iOS 27.2。`simctl --set` 和 `xcodebuild -DVTSimulatorSetLocation=…` 用同一个目录。跑完用 `tbsim shutdown "$phone"` 和 `tbsim delete "$phone"` 清理自己创建的设备，然后删除本轮 `run` 目录，保留已有的 `build/` 产物。

### 用离线数据复现 UI

优先在 [TiebaPureUITests.swift](../TiebaPureUITests/TiebaPureUITests.swift) 导航到相应测试，复用 `launchApp(...)`。单个 UI 测试用 `-only-testing:TiebaPureUITests/TiebaPureUITests/<方法名>` 替换上面单元测试的筛选选项，同时换一个 `-resultBundlePath`。

- Debug 才有 `UITEST_USE_FIXTURES`，[AppEnvironment.swift](../TiebaPure/App/AppEnvironment.swift) 切换到本地 [FixtureTiebaAPI](../TiebaPure/Core/Network/FixtureTiebaAPI.swift)。手动运行可给 app 传 `UITEST_USE_FIXTURES`，用 `SIMCTL_CHILD_TIEBAPURE_FIXTURE_SCENARIO=layoutPreview` 和 `SIMCTL_CHILD_TIEBAPURE_FIXTURE_ACCOUNT=loggedIn` 随 `tbsim launch --terminate-running-process "$phone" dev.infinityf4p.tiebapure ...` 启动。用 `tbsim ui "$phone" appearance dark` / `light` 切换外观。
- `layoutPreview` 适合短正文、回复和布局截图；`imageGesture` 有可加载的合成媒体；`subpostReference` 适合楼层和楼中楼。`UITEST_RESET_CONTENT_SUBMISSION` 在 fixture 下预先开启回帖并清理该测试账号草稿；只测实际开关默认值时用 `UITEST_RESET_CONTENT_SUBMISSION_RISK`，它不会清掉已有草稿。不要依赖前一个用例留下的开关、草稿或模拟器数据。
- 测编辑流程：`testEnablingPostingAndRepliesUsesReaderCards`、`testLoggedInUserCanAcknowledgeComposeRiskSaveDraftAndPublishThread`、`testLoggedInUserCanReplyToFloorAndReturnsToUpdatedSubpostList`、`testComposerPromptsForUnsavedChangesFromCancelAndSwipeDismissal`。
- 测阅读布局：`testForumAndThreadCardsFollowHomeLayout`、`testDarkFeedSeparatesCardsAndBoundsMedia`、`testReaderVerticalBarFloatsOverFeedAndThreadOnCoverDisplay`、`testReaderDividerResizesWithoutLosingSelection`、`testReaderKeepsSelectionAtDuoDisplaySizes`。
- 测进吧页：`testForumHubPreviewsRecentsWithoutHidingFollowedForums` 覆盖最近浏览的预览、展开、管理以及打开关注的贴吧；`testForumHubTitleStaysInsideNavigationBarWhileScrolling` 覆盖大字号、下拉刷新和返回列表顶部。
- 测管理列表：`testBrowsingHistorySearchAndBatchDeleteManageVisibleRecords`、`testThreadFavoritesFilterBatchDeleteKeepsHiddenFavorites`。测多图预览用 `testImageGalleryOpensCenteredWithoutShowingNextPhotoFromFeedAndThread`，在 Duo 外屏检查首页与帖子点开中间一张后的位置和边缘像素，再用 `testFullScreenImagePagingDoesNotConflictWithDismissGesture` 验证滑动和退出。测试发送的是合成内容，不需要真实账号。
- 对照视觉时用 `attachScreenshot(named:)` 留下通过的界面；测试结束后用 `xcrun xcresulttool export attachments --path "$run/editor.xcresult" --output-path "$run/shots" --filter '*.png'` 导出。`editor.xcresult` 替换为本次测试的实际结果路径。

### 发行包

发新版时，同步更新 `project.yml` 中 **App 和 `TiebaPureOpenIn`** 的 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`，用 `xcodegen generate --spec project.yml` 重新生成工程并检查 diff。只改文档不用升版本。常用的上游 [打包脚本](../scripts/package-unsigned-ipa.sh) 会用 XcodeGen 检查工程一致性，并在 `build/` 生成 `TiebaPure-unsigned.ipa`；在本机使用它时，传 `TIEBAPURE_DERIVED_DATA="$run/DerivedData"` 和上面的 `TMPDIR`，否则脚本默认用系统临时目录。脚本的同名 staging 和输出会被重建，已有版本包用不同文件名保留。

要把归档、依赖缓存和打包暂存都锁进本轮目录，可沿用这次使用的直接归档方式：

```bash
tbxc -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -skipPackageUpdates -archivePath "$run/TiebaPure.xcarchive" \
  -resultBundlePath "$run/archive.xcresult" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" archive

mkdir -p "$run/package/Payload"
ditto --noextattr --norsrc \
  "$run/TiebaPure.xcarchive/Products/Applications/TiebaPure.app" \
  "$run/package/Payload/TiebaPure.app"
out="$repo/build/TiebaPure-<版本>-<构建号>-unsigned.ipa" # 改成未使用的新包名
test ! -e "$out" &&
  (cd "$run/package" && zip -qry "$out" Payload) &&
  unzip -tq "$out" && shasum -a 256 "$out"
```

交付前检查包内 App 与分享扩展版本一致，`MinimumOSVersion` 仍为 16.4，二进制包含 `arm64`；`SwiftData` 仍为 `LC_LOAD_WEAK_DYLIB`，且包内保留隐私清单、许可证和 `CADisableMinimumFrameDurationOnPhone`。不要把本机账号数据、签名文件、构建缓存或 `.xcresult` 加入源码提交。

## 验证边界与下一轮优先项

1. **先补 Duo 铰链实测。** iOS 27.2 Duo 外屏验证原生竖排栏；Debug `UITEST_READER_RESIZE` 宿主在 iPad 上模拟 466×678、669×951 和 951×669 pt，验证单／双栏切换、选帖保留及拖动百分比。尺寸模拟不等于真实内屏开合；建议下一轮用支持开合的模拟器或真机补帖子、搜索和键盘打开时的旋转与开合。
2. **继续保证旧系统和小尺寸。** 1.5.2 Release 归档零错误、零警告；抽查了 iPhone 18 Pro、iPhone 17e、Duo 外屏和 iPad mini。离线单元测试 833 项通过，另外 6 项真实账号相关测试跳过，并排除了匿名线上冒烟；没有跑完整 UI 矩阵、旧 iOS 真机验证或真实账号发送。iOS 16.4 的结论是部署目标与链接检查通过，不是设备实测。新增系统 API 记得留可用性检查。
3. **先复现，再改共享层。** 从用户实际操作入口和 fixture 开始，先看现有 `ReaderCard` / `readerDock()` 能否覆盖，不要复制一套卡片样式。优先看是否在窄栏、大字号、键盘出现和深色模式下仍能点击、读完、返回，再决定是否改布局。滚动或刷新有问题时先看 [ShortPullRefresh.swift](../TiebaPure/Core/UI/ShortPullRefresh.swift)、`ThreadDetailView` 的滚动定位与 UI 测试动作；不要为了测试拖拽距离去改产品的刷新阈值。修复后补一个覆盖具体入口的测试，并记录哪些设备和路径是实际验证过的。
