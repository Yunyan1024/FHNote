# NoteCode 云电脑迁移与打包指南

> 把手机上的核心代码搬到 x64 云电脑，继续写 Flutter UI 层并打包 APK。

## 一、你手上的东西

文件：`NoteCode-core.tar.gz`（约 50KB，43 个文件）

包含：
- `lib/` —— 核心逻辑（纯 Dart，124 项测试全通过）
- `test/` —— 测试代码
- `bin/demo.dart` —— 命令行演示
- `preview/` —— UI 原型（HTML，已确认的设计稿）
- `PRD.md` —— 产品需求文档
- `DEVELOPMENT_PLAN.md` —— 开发计划

**注意**：目前只有「核心逻辑」，还没有 Flutter 界面层。云电脑上要先写 UI，再打包。

## 二、把文件传到云电脑

任选一种：
1. **网盘中转**：手机把 `NoteCode-core.tar.gz` 传到网盘（百度网盘/阿里云盘/微信文件传输助手），云电脑下载。
2. **云电脑直传**：多数云电脑（阿里云无影、腾讯云等）支持从本地上传文件，直接把手机里这个文件传上去。
3. **微信/QQ**：文件小，用微信"文件传输助手"最方便。

## 三、云电脑上的操作（Windows 举例）

### 第 1 步：安装 Flutter SDK
1. 下载 Flutter：https://docs.flutter.dev/get-started/install/windows
2. 解压到 `C:\flutter`，把 `C:\flutter\bin` 加到系统 PATH。
3. 安装 Android Studio（会自带 Android SDK）。
4. 验证：命令行运行 `flutter doctor`，确保 Android toolchain 打勾。

### 第 2 步：解压代码
```powershell
# 解压 tar.gz（Windows 10+ 自带 tar）
mkdir C:\NoteCode
tar -xzf NoteCode-core.tar.gz -C C:\NoteCode
cd C:\NoteCode
```

### 第 3 步：验证核心逻辑（可选但推荐）
```powershell
# 先装 Dart SDK，或直接用 Flutter 自带的 dart
dart pub get
dart test        # 应显示 124 个测试全部通过
dart run bin/demo.dart   # 看演示
```

### 第 4 步：把纯 Dart 核心包改造成 Flutter 项目
当前 `pubspec.yaml` 是纯 Dart 包。要建 Flutter App：
```powershell
flutter create --org com.notecode --project-name notecode app
# 然后把 lib/src 核心代码拷进 app/lib，作为 Flutter 项目的依赖
```

### 第 5 步：写 Flutter UI 层
照着 `preview/index.html`（已确认的设计稿）和 `PRD.md` 写界面：
- 底部三 Tab：文档 / 闪卡 / 设置
- 文档页 = 文件树主页
- 闪卡页 = 卡组列表
- Obsidian 风格（深色、小圆角、紫色强调）

### 第 6 步：打包 APK
```powershell
cd app
flutter build apk --release
# 产物在 app\build\app\outputs\flutter-apk\app-release.apk
```

### 第 7 步：装到手机
把 APK 传到手机（网盘/微信），点击安装。

## 四、备选：用 Linux 云服务器

若租的是 Linux 云主机（Ubuntu x64），流程类似：
```bash
# 安装 Flutter（下载 x64 tar.xz）+ Android SDK + JDK
# 其余步骤与 Windows 相同
```

## 五、重要提醒

- **核心逻辑已经测过、不用重写**。云电脑上主要工作是「写 UI + 打包」。
- 核心包是纯 Dart（无 Flutter 依赖），可直接被 Flutter 项目 `path` 依赖复用，不用改核心代码。
- 遇到问题随时回来问，我会基于这份代码继续给方案。
