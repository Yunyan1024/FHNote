# 用 GitHub 自动打包 APK —— 最简操作步骤

> 你只需要做「注册账号 → 建仓库 → 上传 → 下载 APK」四件事，全程点鼠标，不用敲命令。

## 第 1 步：注册 GitHub 账号

1. 手机浏览器打开 https://github.com
2. 点右上角 **Sign up**（注册）
3. 填邮箱、密码、用户名，按提示完成验证
4. 登录成功即可

## 第 2 步：新建一个仓库

1. 登录后，点右上角 **+** 号 → **New repository**
2. Repository name 填：`notecode`（或任意名字）
3. 选 **Public**（公开，免费）
4. **不要**勾选任何初始化选项（README/gitignore 都不勾）
5. 点 **Create repository**

## 第 3 步：上传代码

两种方式任选其一：

### 方式 A：网页直接上传（最简单）
1. 手机里找到文件：`/sdcard/Download/DSH-Go/NoteCode-github.zip`（我已放好）
2. 用手机浏览器/文件管理器，把这个 zip 传到电脑（微信文件传输助手 / 网盘均可），或在电脑上直接下载
3. 在电脑浏览器打开你的 GitHub 仓库页面
4. 点 **Add file** → **Upload files**
5. 把 `NoteCode-github.zip` 解压后的**所有文件**（不是 zip 本身）拖进页面
6. 点 **Commit changes**

### 方式 B：Git 命令行（如果你会用）
```bash
# 解压 zip 后，进入项目目录
git init
git add .
git commit -m "init"
git remote add origin https://github.com/你的用户名/notecode.git
git push -u origin main
```

## 第 4 步：自动打包（无需操作，自动开始）

代码上传后，GitHub 会**自动开始打包**（因为已配好 `.github/workflows/build.yml`）。

查看进度：
1. 仓库页面点 **Actions** 标签
2. 看到名为 **Build APK** 的运行记录，点进去
3. 等它跑完（约 5-10 分钟），显示绿色 ✓

## 第 5 步：下载 APK 装到手机

1. 在 Actions 运行详情页底部，找到 **Artifacts** 区块
2. 点 **notecode-apk** 下载
3. 把下载的 APK 传到手机（微信/网盘）
4. 手机上点开 APK 安装（需允许"安装未知来源应用"）

## 如果打包失败怎么办

1. 回到 Actions 详情页，点开红色的失败步骤
2. 把报错信息截图或复制给我
3. 我根据报错改代码，改完你重新上传一次即可

## 常见问题

- **上传后 Actions 没自动跑？** → 到 Actions 页，点 **Build APK** → **Run workflow** 手动触发。
- **找不到 Artifacts？** → 要等运行结束且成功，Artifacts 才会出现。
- **想更新代码？** → 直接再上传覆盖同名文件，或重新提交，Actions 会重新打包。
