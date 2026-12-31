# 手动安装 Neovim

以下步骤适用于 Linux 和 macOS. 使用官方预编译包安装到当前用户的 `~/.local` 目录, 无需编译或管理员权限.

1. 从 [Neovim 稳定版发布页](https://github.com/neovim/neovim/releases/latest) 下载对应的 `.tar.gz` 文件. 用 `uname -m` 查看处理器架构.

    - Linux x86_64: `nvim-linux-x86_64.tar.gz`
    - Linux arm64 (`aarch64`): `nvim-linux-arm64.tar.gz`
    - macOS Intel: `nvim-macos-x86_64.tar.gz`
    - macOS Apple 芯片: `nvim-macos-arm64.tar.gz`

1. 在下载目录中执行以下命令. 以 Linux x86_64 为例, 其他平台请将 `archive` 改为对应的文件名. 将整个压缩包解压到 `~/.local/opt/nvim`, 保留 `bin/nvim` 依赖的运行时资源, 再从 `~/.local/bin/nvim` 创建相对软链接.

    ```bash
    archive=nvim-linux-x86_64.tar.gz
    dest="$HOME/.local/opt/nvim"
    entry="$HOME/.local/bin/nvim"
    if [[ -e "$dest" || -L "$dest" || -e "$entry" || -L "$entry" ]]; then
      echo "安装目录或命令入口已存在, 请先检查 $dest 和 $entry."
    elif [[ ! -f "$archive" || ! -r "$archive" ]]; then
      echo "无法读取 $archive, 请检查文件名和当前目录."
    else
      mkdir -p "$HOME/.local/opt" "$HOME/.local/bin" &&
        mkdir "$dest" &&
        tar -xzf "$archive" -C "$dest" --strip-components=1 &&
        "$dest/bin/nvim" --version &&
        ln -s ../opt/nvim/bin/nvim "$entry"
    fi
    ```

    遇到路径冲突时, 先确认已有安装的来源. 如果解压或版本检查失败, 请检查本次新建的目录后再重试.

1. 验证命令路径和版本. 预期路径为 `~/.local/bin/nvim`, 版本应与下载的发行版一致.

    ```bash
    command -v nvim
    nvim --version
    ```

    如果软链接已创建, 但找不到命令或仍选中旧版, 执行 `export PATH="$HOME/.local/bin:$PATH"` 后重新验证. 仅当新终端仍有相同问题时, 才将这行命令加入 `~/.bashrc` 或 `~/.zshrc`.

# 手动安装命令行增强工具

## 下载可执行文件

在发布页的 Assets 中选择与系统和 CPU 架构匹配的预编译压缩包. 用 `uname -m` 查看架构. `x86_64` 对应 Intel 和 AMD 的 64 位处理器, `aarch64` 或 `arm64` 对应 64 位 ARM.

| 工具 | 下载地址 | 解压后的可执行文件 |
| --- | --- | --- |
| eza | [eza Releases](https://github.com/eza-community/eza/releases/latest) | `eza` |
| Yazi | [Yazi Releases](https://github.com/sxyazi/yazi/releases/latest) | `yazi`、`ya` |
| dust | [dust Releases](https://github.com/bootandy/dust/releases/latest) | `dust` |
| Lazygit | [Lazygit Releases](https://github.com/jesseduffield/lazygit/releases/latest) | `lazygit` |
| bat | [bat Releases](https://github.com/sharkdp/bat/releases/latest) | `bat` |
| zoxide | [zoxide Releases](https://github.com/ajeetdsouza/zoxide/releases/latest) | `zoxide` |
| Starship | [Starship Releases](https://github.com/starship/starship/releases/latest) | `starship` |
| delta | [delta Releases](https://github.com/dandavison/delta/releases/latest) | `delta` |
| uv | [uv Releases](https://github.com/astral-sh/uv/releases/latest) | `uv`、`uvx` |

macOS 上也可以用 `brew install eza` 安装 eza. Yazi 的软件源和可选预览依赖见 [Yazi 官方安装说明](https://yazi-rs.github.io/docs/installation/).

## 安装到用户目录

1. 解压下载的压缩包, 进入可执行文件所在的目录. 如果文件位于解压目录的 `bin/` 下, 进入该子目录.

1. 将程序放入 `~/.local/opt/<工具名>/`, 在 `~/.local/bin/` 中创建相对软链接. 先确认目标目录和命令入口均未被占用. 以下以 eza 为例.

    ```bash
    mkdir -p "$HOME/.local/bin" "$HOME/.local/opt"
    mkdir "$HOME/.local/opt/eza" &&
      install -m 755 ./eza "$HOME/.local/opt/eza/" &&
      ln -s ../opt/eza/eza "$HOME/.local/bin/"
    ```

    安装 dust 时把所有 `eza` 换成 `dust`. Yazi 的压缩包包含两个命令, 可以一起安装.

    ```bash
    mkdir -p "$HOME/.local/bin" "$HOME/.local/opt"
    mkdir "$HOME/.local/opt/yazi" &&
      install -m 755 ./yazi ./ya "$HOME/.local/opt/yazi/" &&
      ln -s ../opt/yazi/yazi ../opt/yazi/ya "$HOME/.local/bin/"
    ```

1. 打开新终端, 运行 `command -v eza` 和 `eza --version` 验证安装. 如果找不到命令, 把下面这行加入 Bash 的 `~/.bashrc` 或 Zsh 的 `~/.zshrc`, 再打开一个新终端.

    ```bash
    export PATH="$HOME/.local/bin:$PATH"
    ```

# 手动安装 TeX Live (Arch Linux, 可选)

如果你长期用 LaTeX 写中英文论文, 希望减少因缺少宏包而中断编译的情况, 建议一次安装 [`texlive-meta`](https://archlinux.org/packages/extra/any/texlive-meta/) 和中英文语言包. 下面的命令会同时升级系统.

```bash
sudo pacman -Syu --needed texlive-meta texlive-langchinese texlive-langenglish
```

`texlive-meta` 会安装 XeTeX、LuaTeX、扩展宏包、字体和期刊模板等组件. 中英文支持由 `texlive-langchinese` 和 `texlive-langenglish` 分别提供. 如果已安装部分 TeX Live 组件, 无需先卸载.

按需安装以下工具和文档.

| 使用场景 | 安装命令 |
| --- | --- |
| 使用 BibLaTeX 并选择 Biber 作为参考文献后端 | `sudo pacman -S --needed biber` |
| 使用 Zathura 的 Poppler 后端阅读部分中日韩 PDF 时遇到字符编码问题 | `sudo pacman -S --needed poppler-data` |
| 离线查阅 TeX Live 文档 | `sudo pacman -S --needed texlive-doc` |

# 手动安装 Snacks.image 预览依赖 (Arch Linux, 可选)

执行 `:checkhealth snacks` 后, 如果 `Snacks.image` 报告以下工具缺失 (`ERROR`), 按需安装对应依赖.

## 安装图片和 PDF 转换工具

在终端执行以下命令, 同时升级系统并安装两个工具.

```bash
sudo pacman -Syu --needed imagemagick ghostscript
```

- [ImageMagick](https://archlinux.org/packages/extra/x86_64/imagemagick/) 提供 `magick`, 用于转换非 PNG 图片. 安装后无需另找 `convert`.
- Ghostscript 提供 `gs`, 用于渲染 PDF.

预览 LaTeX 公式也需要这一步, 因为 Snacks 会先将公式编译成 PDF.

## 安装 LaTeX 编译器

如果已经按上文[安装 TeX Live](#手动安装-tex-live-arch-linux-可选), 且 `command -v pdflatex` 能输出路径, 可以跳过这一步.

如果只需预览公式, 可以单独安装 [Tectonic](https://archlinux.org/packages/extra/x86_64/tectonic/). `tectonic` 和 `pdflatex` 任选其一即可.

```bash
sudo pacman -S --needed tectonic
```

## 安装 Mermaid CLI

需要预览 Mermaid 代码块时, 安装 Arch Linux 官方仓库的 [`mermaid-cli`](https://archlinux.org/packages/extra/any/mermaid-cli/) 软件包, 它提供 `mmdc` 命令.

```bash
sudo pacman -S --needed mermaid-cli
mmdc --version
```

安装后重新启动 Neovim, 执行 `:checkhealth snacks`, 确认对应的 `ERROR` 已消失.
