# General

- [如何在 Linux 和 macOS 上手动安装 Neovim](manual.md#手动安装-neovim).
- Neovim 默认设置: 见[官方说明](https://neovim.io/doc/user/vim_diff.html#nvim-defaults).
- 如何查看配置路径
    ```vim
    :echo stdpath('config')
    ```
- 创建用户配置文件 [init.vim](https://neovim.io/doc/user/starting.html#init.vim):
    ```vim
    :exe 'edit '.stdpath('config').'/init.vim'
    :write ++p
    ```

- 插件运行异常: 在 Neovim 中执行 `:checkhealth <插件名>`, 查看报错信息.

## Error running markdownlint-cli2: ENOENT: no such file or directory

默认由 Mason 安装 `markdownlint-cli2`. 遇到此报错时, 可以先在 Neovim 中运行 `:Mason` 检查安装状态. 需要手动安装时, 可参考以下命令.

- Arch Linux: `sudo pacman -S --noconfirm markdownlint-cli2`
- macOS:
    - `brew install markdownlint-cli2`
    - `npm install -g markdownlint-cli2`
- Ubuntu:
    - 原命令: `sudo apt install markdownlint`. 这个包提供 Ruby 的 `mdl`.
    - 补充方式: `npm install -g markdownlint-cli2`. 在 Ubuntu 上还需实测 Neovim 能否找到该命令.

## 重新信任 `.lazy.lua`

1. 打开文件 `~/.local/state/nvim/trust`
1. 删除目标项目 `.lazy.lua` 对应的那一行
1. 重新打开项目, 确认信任该文件后选择允许加载

> [!TIP]
> **trust 文件格式**
>
> - 拒绝为: `! <项目目录>/.lazy.lua`
> - 允许为: `<xxx> <项目目录>/.lazy.lua`

## Markdown 图片, 公式和 Mermaid 图表的依赖

Arch Linux 用户可直接查看[手动安装 Snacks.image 预览依赖](manual.md#手动安装-snacksimage-预览依赖-arch-linux-可选).

使用 Snacks 显示这些内容时, 按需安装对应工具:

- **ImageMagick**: 用于图片格式转换. macOS 使用 MacPorts 时, 可执行 `sudo port install imagemagick`.
- **Ghostscript (`gs`)** 用于渲染 PDF, 包括 Snacks 编译 LaTeX 公式后生成的 PDF.
- **Mermaid CLI (`mmdc`)** 用于渲染 Mermaid 图表.
    - Arch Linux 使用 `sudo pacman -S --needed mermaid-cli`.
    - 其他平台已安装 Node.js 和 npm 时, 可使用 `npm install -g @mermaid-js/mermaid-cli`.
- **LaTeX 编译器** 用于将公式编译成 PDF, 安装 `tectonic` 或 `pdflatex` 其中之一即可.

安装后, 重新打开终端并启动 Neovim, 执行:

```vim
:checkhealth snacks
```

同时确认已启用 Snacks 的 `image` 功能, 并使用支持 Kitty 图形协议的终端; 文档内渲染还需要对应语言的 Tree-sitter 解析器. 具体见 [Snacks 图片功能文档](https://github.com/folke/snacks.nvim/blob/main/docs/image.md), 编译器与 Mermaid 命令见[转换实现](https://github.com/folke/snacks.nvim/blob/main/lua/snacks/image/convert.lua).

# Linux

- 添加 AppImage ("universal" Linux package)

    从 [Neovim 发布页](https://github.com/neovim/neovim/releases/latest) 下载对应架构的 AppImage 即可直接运行. 下面以 x86_64 为例. 如果 `uname -m` 显示 `aarch64`, 把下载地址中的 `nvim-linux-x86_64.appimage` 改成 `nvim-linux-arm64.appimage`.

    ```bash
    curl -fL -o nvim.appimage https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.appimage &&
    chmod u+x nvim.appimage &&
    ./nvim.appimage
    ```

    To expose nvim globally:

    ```bash
    mkdir -p /opt/nvim
    mv nvim.appimage /opt/nvim/nvim
    ```

    And the following line to your shell config (`~/.bashrc`, `~/.zshrc`, ...):

    ```bash
    export PATH="$PATH:/opt/nvim/"
    ```

    If the `./nvim.appimage` command fails, try:

    ```bash
    ./nvim.appimage --appimage-extract
    ./squashfs-root/AppRun --version

    # Optional: exposing nvim globally.
    sudo mv squashfs-root /
    sudo ln -s /squashfs-root/AppRun /usr/bin/nvim
    nvim
    ```

- Python module

    - archlinux

        The Python module is available from the community repository:

        ```bash
        sudo pacman -S python-pynvim
        ```

    - ubuntu

        Python (`:python`) support is installable via the package manager on Debian unstable.

        ```bash
        sudo apt-get install python3-neovim
        ```

    - fedora

        Neovim is in [Fedora](https://src.fedoraproject.org/rpms/neovim) starting with Fedora 25:

        ```bash
        sudo dnf install -y neovim python3-neovim
        ```

        You can also get nightly builds of git master from the [Copr automated build system](https://copr.fedoraproject.org/coprs/agriffis/neovim-nightly/):

        ```bash
        dnf copr enable agriffis/neovim-nightly
        dnf install -y neovim python3-neovim
        ```

        See the [blog post](https://arongriffis.com/2019-03-02-neovim-nightly-builds) for information on how these are built.

- Ruby modules

    - archlinux

        (currently only supported in `neovim-git`) are available from the AUR as [`ruby-neovim`](https://aur.archlinux.org/packages/ruby-neovim).

- `/nvim/lazy/mason.nvim/lua/mason-core/installer/init.lua:249: Installation failed for Package(name=ruff ↪) error=spawn: python3 failed with exit code 1 and signal 0`

    ruff often relies on Python virtual environments for installation. If you are on an Ubuntu or Debian-based system, the python3-venv package might be missing. Install it using:

    ```bash
    sudo apt install python3-venv
    ```

- nvim 版本太低

    - archlinux: `yay -S neovim-git`
    - ubuntu
        ```bash
        sudo add-apt-repository ppa:neovim-ppa/stable
        sudo apt update
        sudo apt install neovim
        ```

## Zsh 提示符被输入覆盖

如果输入的命令盖住了 Starship 提示符里的用户名或图标，先运行 `locale charmap`。若输出 `ANSI_X3.4-1968`，当前会话使用的是 ASCII，Zsh 可能算错提示符中 Unicode 字符占用的列数。

在当前会话里设置：

```zsh
export LC_CTYPE=C.UTF-8
```

再次运行 `locale charmap`，预期输出 `UTF-8`。如果提示符恢复正常，把上面这行加入 `~/.zshenv`，让新开的 Zsh 会话也生效。若已设置 `LC_ALL`，它会优先于 `LC_CTYPE`。

# macOS

- macOS 上的 Option(Alt)快捷键不生效

    在我们的配置中, Mac 系统的 Option 键对应的是 Windows 系统的 Alt 键, 如果你的 Option 键没有反应, 通常需要设置一下你的终端, 将 Option 键设置为 Meta 键.
    - iTerm2: 设置方式为 Preference -> Profiles -> Default --> Keys --> Left Option key --> 选中 Esc+
    - alacritty: 设置 `[window]` 的 `option_as_alt` 为 `OnlyLeft`, 如下所示:
        ```toml
        [window]
        option_as_alt = "OnlyLeft"
        ```

## `<leader>tm` 预览公式报错: 缺少 `standalone.cls`

Snacks 会将公式单独编译成 PDF, 再转换成图片显示. 即使已安装 `pdflatex`, 缺少所需的 LaTeX 宏包也会导致预览失败.

在终端执行以下命令, 查看 Snacks 公式预览的编译错误:

```bash
rg -n -g '*.log' 'LaTeX Error|Emergency stop|Fatal error' ~/.cache/nvim/snacks/image/
```

输出包含日志路径, 行号和错误内容. 缓存中可能保留旧日志, 排查时注意文件的修改时间.

如果出现以下错误, 说明当前 LaTeX 环境缺少 `standalone` 文档类:

```text
! LaTeX Error: File `standalone.cls' not found.
```

安装 LaTeX 扩展宏包

```bash
sudo port install texlive-latex-extra
```

`texlive-latex-extra` 包含 `standalone` 和 `preview`, 用于生成独立的公式 PDF 并裁剪页面.

安装后执行以下命令, 确认两者均能输出文件路径:

```bash
kpsewhich standalone.cls
kpsewhich preview.sty
```

重新打开 Neovim, 按 `<leader>tm` 开启公式预览, 将光标移出公式所在行查看结果.

# Windows

- 缺失 `VCRUNTIME140.dll`
    1. If you are missing `VCRUNTIME140.dll`, install the [Visual Studio 2015 C++ redistributable](https://support.microsoft.com/en-us/kb/2977003) (choose x86_64 or x86 depending on your system).
    1. Choose a package (**nvim-winXX.zip**) from the [releases page](https://github.com/neovim/neovim/releases).
    1. Unzip the package. Any location is fine, administrator privileges are _not_ required.
    1. `$VIMRUNTIME` will be set to that location automatically.
    1. Run `nvim.exe` from a terminal.

- Windows 系统无法使用 `nvim` 编辑文件

    将 Neovim 的 `bin` 文件夹(例如 `C:\Program Files\nvim\bin`)添加到 `PATH` 环境变量中, 然后重新打开终端.

- 拼写检查无效

    If `:set spell` does not work, create the `C:/Users/foo/AppData/Local/nvim/site/spell` folder.

    You can then copy your spell files over (for English, located [here](https://github.com/vim/vim/blob/master/runtime/spell/en.utf-8.spl) and [here](https://github.com/vim/vim/blob/master/runtime/spell/en.utf-8.sug));

- For Python plugins you need the `pynvim` module. "Virtual envs" are recommended.

    1. After activating the virtual env do `pip install pynvim` (in _both_). Edit your `init.vim` so that it contains the path to the env's Python executable:

        ```vim
        let g:python3_host_prog='C:/Users/foo/Envs/neovim3/Scripts/python.exe'
        ```

    2. Run `:checkhealth` and read `:help provider-python`.

- Windows 的 Ubuntu 子系统(WSL)安装插件时提示 `could not find executable "unzip" in path`

    缺少压缩解压工具, 安装 `zip` 和 `unzip` 即可:

    ```bash
    sudo apt-get install zip unzip
    ```

## Ghostscript 已安装, 但 Snacks 找不到 `gs`

Ghostscript 的 64 位 Windows 命令行程序名是 `gswin64c.exe`, 安装后可能位于:

```text
C:\Program Files\gs\gs10.07.1\bin\gswin64c.exe
```

先检查:

```bat
where.exe gswin64c
```

如果输出类似下面的路径:

```text
C:\Program Files\gs\gs10.07.1\bin\gswin64c.exe
```

但执行以下命令时找不到文件:

```bat
where.exe gs
```

说明 Ghostscript 已经安装, 但 Snacks 找不到 `gs` 这个命令名. 可以创建一个包装命令, 例如新建:

```text
C:\Users\你的用户名\bin\gs.cmd
```

写入以下内容, 路径替换为实际安装路径:

```bat
@echo off
"C:\Program Files\gs\gs10.07.1\bin\gswin64c.exe" %*
```

将 `C:\Users\你的用户名\bin` 加入用户的 `PATH` 环境变量, 然后重新打开终端并重启 Neovim. 再次执行 `where.exe gs`, 确认能找到 `gs.cmd`.

# tricks

- 直接编辑服务器文件: `nvim scp:://user@hostname//path/to/file`

# 验证 proxy

通过 curl 查看它到底"听不听话"

使用 curl 的详细模式 (-v): `curl -v http://www.google.com`

观察输出中的前几行:

- 成功标志: 如果你看到类似下面的字样, 说明环境变量生效了
    ```bash
    * Uses proxy env variable http_proxy == 'http://127.0.0.1:7890' * Trying 127.0.0.1:7890... * Connected to 127.0.0.1 (127.0.0.1) port 7890
    ```
- 失败标志: 如果你看到它直接去连接 Google 的 IP, 说明代理没被识别, 或者被忽略了
    ```bash
    * Trying 142.250.x.x...
    ```

> **补充知识**
> - `http_proxy / https_proxy`: 绝大多数命令行工具(`curl`, `git`, `npm`)都认这两个.
> - `all_proxy`: 通常被 `curl` 和 `wget` 作为备选方案使用.
> - `socket_proxy`: 这个变量不是标准的 Windows 或 Linux 环境变量. 虽然您设置成功了, 但绝大多数软件 (如 Chrome, Git, Curl) 不会自动读取它. 除非使用的特定软件明确说明需要读取名为 `socket_proxy` 的变量, 否则它可能只是个摆设.

# 参考

- [neovim安装官方教程](https://github.com/neovim/neovim/blob/master/INSTALL.md)
- [neovim初始化官方教程](https://neovim.io/doc/user/starting.html#_initialization)
- [nvim.html](https://neovim.io/doc/user/nvim.html)
