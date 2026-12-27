# Git View

Flutter 中文桌面 Git 浏览器。准备 Flutter 3.29.3 或兼容版本、Git 2.31+ 和目标平台桌面工具链，用 flutter doctor 检查环境。

```sh
flutter pub get
flutter run -d linux
```

Windows 和 macOS 分别将 linux 换成 windows 和 macos。macOS 桌面工程为访问本地 Git 和仓库关闭了 App Sandbox，仅用于本地运行。只打开可信仓库。

顶部输入本地工作树路径，回车打开。左侧筛选本地分支或查看工作区。点击提交查看差异，合并提交与第一父提交比较。搜索范围为已加载的最多 300 条记录，搜索时隐藏连线。未跟踪文件只列出名称。外部改动后点击刷新。

```sh
dart analyze
flutter test
dart --enable-asserts test/check.dart
```

## 桌面布局和快捷键

以 Linux 1280 × 720 窗口为基准。宽度达到 1024 时并排显示导航、历史和差异。中等窗口将差异放到下方。宽度不足 760 时使用抽屉导航。窄窗口或中等宽度且高度不足 620 时，选择提交后进入详情，通过左上角返回。

- Ctrl+L 定位仓库路径，Ctrl+F 搜索提交。macOS 使用 Command 代替 Ctrl。
- F5 刷新，点击详情页复制按钮复制完整哈希。
- 只读浏览，不切换分支或修改索引。

Node.js 工具环境使用 24.x，支持 nvm use。应用本身使用 Flutter 和系统 Git，无需 Node.js 运行时。
