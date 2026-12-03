# NoteCode

本地优先的笔记 App（自用），融合四类能力：

| 参照 | 能力 |
|------|------|
| Notion | 多维表格（数据库） |
| Obsidian | 笔记编辑、文件树 |
| Anki | 闪卡（FSRS 调度） |
| 幕布 | 思维导图（大纲式，含挖空） |

数据以纯 Markdown 文件存在手机公开可见文件夹，电脑可用 Typora/Obsidian 直接打开。

## 项目结构

```
NoteCode/
├── core/                  # 纯 Dart 核心逻辑（无 Flutter 依赖）
│   ├── lib/src/
│   │   ├── fsrs/          #   FSRS-5 调度算法 + 卡片索引 + 卡片服务
│   │   ├── markdown/      #   Markdown 解析器（双向链接/标签/挖空）
│   │   ├── models/        #   Note / MindMap 模型
│   │   ├── storage/       #   工作区文件读写、文件树
│   │   ├── database/      #   多维表格 schema
│   │   └── sync/          #   备份与恢复
│   ├── test/              # 132 项单元测试
│   └── bin/demo.dart      # 命令行演示
├── app/                   # Flutter UI 层（Obsidian 风格）
│   └── lib/
│       ├── main.dart      #   入口 + 底部三 Tab
│       ├── theme.dart     #   深/浅色主题
│       └── pages/         #   文档/闪卡/复习/编辑/表格/导图/设置
├── preview/               # UI 原型（已确认的设计稿）
├── PRD.md                 # 产品需求文档
├── DEVELOPMENT_PLAN.md    # 开发计划
└── .github/workflows/     # GitHub Actions 自动打包
```

## 本地开发

```bash
# 核心逻辑测试（纯 Dart，无需 Flutter）
cd core
dart pub get
dart test          # 132 项测试

# 命令行演示
dart run bin/demo.dart

# Flutter UI
cd app
flutter pub get
flutter run
```

## 自动打包 APK（GitHub Actions）

项目已配置 `.github/workflows/build.yml`。推送到 GitHub 后：

1. 自动运行核心逻辑测试（`dart test`）
2. 自动运行 Flutter 静态分析（`flutter analyze`）
3. 自动构建 release APK
4. APK 作为 Artifact 上传，可在 GitHub 的 **Actions → 本次运行 → Artifacts** 下载

手动触发：GitHub 仓库 → **Actions** → **Build APK** → **Run workflow**。

## 产品需求

详见 [PRD.md](PRD.md)，开发计划见 [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md)。
