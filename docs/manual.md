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

# 手动安装 eza

Linux 可从 [eza Releases](https://github.com/eza-community/eza/releases) 下载, macOS 可运行 `brew install eza`.
