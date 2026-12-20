# Today 待办

一个原生 macOS 桌面待办小组件，使用 Swift + AppKit 编写，不依赖第三方库。

![App Icon](docs/icon.png)

> macOS 14 及以上 · Apple Silicon / Intel 通用 · 本地数据，不联网

## 功能

- 接近系统小组件的玻璃质感，浅色 / 深色模式自动切换
- 用大日期作为标题，实时显示每日进度、完成比例和百分比
- **Work / Life** 两个清单，底部切换新待办加入哪个清单
- 圆角方形勾选框，完成后文字加白色划线
- 每个待办右侧的 `…` 可添加子待办或删除
- 子待办每次添加一个，添加后自动收起输入框
- **有子待办的父待办算作分组**：不计入总数、完成数和百分比；子待办全部完成时父待办自动勾选，任一子待办未完成时父待办自动取消
- 底部的 `Aa` 位置换成了齿轮，可调：
  - 正文字号（小 / 标准 / 大 / 特大）
  - 背景透明度（0% 系统玻璃，100% 完全透出壁纸）
- 右上角图钉可置顶 / 放回桌面层；红色叉号直接退出
- 拖动顶部可移动，拖动任意边或角可调整大小
- 菜单栏图标提供显示 / 隐藏、尺寸预设、打开数据文件夹、开机自动启动等选项
- 待办保存在本机 `~/Library/Application Support/TodayWidget/data.json`

## 下载安装

1. 打开本仓库右侧的 **Releases**，下载最新的 `Today-Todo-macOS.zip`
2. 解压后，把 `Today 待办.app` 拖到「应用程序」文件夹
3. 第一次打开：在 App 上右键 → **打开**；如果仍被拦截，到 **系统设置 → 隐私与安全性** 点 **仍要打开**
4. 如果提示“已损坏，无法打开”，打开「终端」执行

```bash
xattr -dr com.apple.quarantine "/Applications/Today 待办.app"
```

然后重新打开即可。

> 本应用没有使用 Apple 开发者证书做公证，所以首次打开需要在系统里放行一次。这是本地构建应用的正常现象。

## 使用

- **右上角图钉**：切换置顶显示 / 放回桌面层
- **右上角红色叉号**：退出 App
- **减号已移除**：如果想只隐藏不退出，用菜单栏的清单图标 →「隐藏到菜单栏」
- **齿轮**：调整正文字号与背景透明度
- **待办右侧 `…`**：添加子待办 / 删除待办
- **Work / Life**：选择新待办要加到哪个清单（两个清单仍同时显示）
- **菜单栏图标**：显示 / 隐藏小组件、尺寸预设、开机自动启动、打开数据文件夹、退出

## 从源码构建

需要 macOS 14 或更新版本，以及 Xcode Command Line Tools：

```bash
xcode-select --install
```

然后克隆仓库并运行：

```bash
./scripts/build_app.sh
```

构建结果在 `build/Today 待办.app`，会自动编译 Apple Silicon 与 Intel 两个架构并做 ad-hoc 签名。

构建本身不需要 Python；如果修改了 `scripts/make_icon.py` 并想重新生成图标，需要 Python 3 和 Pillow：

```bash
python3 -m pip install pillow
python3 scripts/make_icon.py build
iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns
./scripts/build_app.sh
```

## 项目结构

```
Sources/TodayWidget/    Swift 源码
Resources/              Info.plist、AppIcon.icns
scripts/build_app.sh    一键构建通用二进制 App
scripts/make_icon.py    生成图标资源
docs/icon.png           README 使用的图标
```

## 已知限制

- 需要 macOS 14 及以上
- 第一次打开有 Gatekeeper 安全提示，需要手动放行一次
- 数据和设置在本地保存，没有 iCloud 或账号同步
- 目前只有 macOS 版本

## License

[MIT](LICENSE)
