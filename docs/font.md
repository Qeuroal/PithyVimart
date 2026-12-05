# Nerd Fonts 字体

## 可随项目安装

在项目根目录依次运行这两条命令.

```bash
make gsu
make build
```

- `make gsu` 初始化并更新项目的 Git 子模块. 安装所需的字体压缩包位于 `assets/remote` 子模块中.
- `make build` 会在处理软件包之后安装这些字体. 如果本地没有字体压缩包, `make build` 会跳过字体安装.

## 下载

- [Nerd Fonts 下载网址](https://www.nerdfonts.com/font-downloads): 包含所有常用的 Nerd Fonts 字体
- JetBrainsMono Nerd Font [点击下载](https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip)

## 手动安装

- macOS

    - **用「字体册」安装.** 「字体册」是 macOS 自带的应用. 在 Finder 中双击 `.ttf` 或 `.otf` 文件, 然后点击「安装」. [Apple 使用指南](https://support.apple.com/zh-cn/guide/font-book/fntbk1000/mac)
    - **手动复制并刷新字体缓存.** 这套步骤依赖 `fontconfig`, 它提供 `fc-cache` 和 `fc-list`. 如果缺少这两个命令, 可以运行 `brew install fontconfig` 安装, [Homebrew 包说明](https://formulae.brew.sh/formula/fontconfig)
        1. 将字体所在文件夹移动到 `~/Library/Fonts` 目录.
        1. 刷新 Fontconfig 的字体缓存: `fc-cache -vf`.
        1. 查看 Fontconfig 识别到的字体: `fc-list`.

- Linux:

    1. 将字体所在文件夹移动到 `~/.local/share/fonts` 目录
    1. 运行 `fc-cache -vf` 刷新字体缓存. 这个命令由 `fontconfig` 提供.
    1. 查看字体列表: `fc-list`

- Windows:

   1. 选中字体文件, 右键-安装
