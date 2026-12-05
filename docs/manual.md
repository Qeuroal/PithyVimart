# 手动安装 Neovim

以下步骤适用于 Linux 和 macOS. 安装到 `/usr/local` 需要管理员权限.

1. 从 [Neovim 稳定版发布页](https://github.com/neovim/neovim/releases/latest) 下载对应的 `.tar.gz` 文件. 用 `uname -m` 查看处理器架构.

    - Linux x86_64: `nvim-linux-x86_64.tar.gz`
    - Linux arm64 (`aarch64`): `nvim-linux-arm64.tar.gz`
    - macOS Intel: `nvim-macos-x86_64.tar.gz`
    - macOS Apple 芯片: `nvim-macos-arm64.tar.gz`

1. 进入下载目录并解压. 以下以 Linux x86_64 为例, 其他平台请将 `nvim_archive` 改为下载文件的名称, 省略 `.tar.gz` 后缀.

    ```bash
    nvim_archive=nvim-linux-x86_64
    tar -xzf "${nvim_archive}.tar.gz"
    ```

1. 将整个解压目录移到 `/usr/local/nvim`, 并把其中的 `bin/nvim` 链接到 `/usr/local/bin/nvim`. 如果这两个目标路径之一已存在, 先确认它属于哪套安装, 再决定如何替换.

    ```bash
    sudo mv "$nvim_archive" /usr/local/nvim
    sudo mkdir -p /usr/local/bin
    sudo ln -s /usr/local/nvim/bin/nvim /usr/local/bin/nvim
    ```

1. 打开新终端, 用以下命令确认调用的是预期的 Neovim.

    ```bash
    command -v nvim
    nvim --version
    ```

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

1. 把可执行文件安装到 `~/.local/bin`. 以下以 eza 为例.

    ```bash
    mkdir -p "$HOME/.local/bin"
    install -m 755 ./eza "$HOME/.local/bin/"
    ```

    安装 dust 时把 `./eza` 换成 `./dust`. Yazi 的压缩包包含两个命令, 可以一起安装.

    ```bash
    install -m 755 ./yazi ./ya "$HOME/.local/bin/"
    ```

1. 打开新终端, 运行 `command -v eza` 和 `eza --version` 验证安装. 如果找不到命令, 把下面这行加入 Bash 的 `~/.bashrc` 或 Zsh 的 `~/.zshrc`, 再打开一个新终端.

    ```bash
    export PATH="$HOME/.local/bin:$PATH"
    ```
