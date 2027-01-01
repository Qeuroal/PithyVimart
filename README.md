# 支持

- Linux
- MacOS
- Windows

# 下载

## 安装 neovim

下载页面为 [Releases](https://github.com/neovim/neovim/releases).

- Latest [stable release](https://github.com/neovim/neovim/releases/latest)
    - [macOS x86](https://github.com/neovim/neovim/releases/latest/download/nvim-macos-x86_64.tar.gz)
    - [macOS arm](https://github.com/neovim/neovim/releases/latest/download/nvim-macos-arm64.tar.gz)
    - [Linux](https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz)
    - [Windows](https://github.com/neovim/neovim/releases/latest/download/nvim-win64.msi)
- Latest [development prerelease](https://github.com/neovim/neovim/releases/nightly)

## 下载 pithyvimart

1. 克隆仓库: `git clone https://github.com/Qeuroal/PithyVimart.git`
    - 完整克隆 `git clone https://github.com/Qeuroal/PithyVimart.git --recursive`
        > 如果只需要安装, 而不需要安装字体, 则无须 **完整克隆**
    - 克隆 dev 分支 (下面两个命令等价)
        - `git clone https://github.com/Qeuroal/PithyVimart.git --recursive --branch dev`
        - `git clone https://github.com/Qeuroal/PithyVimart.git --recursive -b dev`
1. 按需运行命令
    - 安装 PithyVimart: `make`
    - 配置 dotfiles 并安装依赖: `make build`. 如果需要随项目安装字体, 先运行 `make gsu` 下载字体.
    - 按需安装[命令行增强工具](#命令行增强工具): `make enhance`.
    - 检查并[升级已安装的依赖](#升级已安装的依赖): `make update_deps`.

`make install` 配置 `~/.config/nvim`, `make set_templates` (也由 `make build` 调用) 配置 `~/.editorconfig`. 目标不存在时直接创建软链接, 已正确链接时跳过.

- 已有普通文件或目录时, 确认后将其移到同目录下的 `原名.bak_YYYYMMDD_HHMMSS`, 再创建软链接. 例如 `~/.config/nvim.bak_20261212_203015`. 同名备份已存在时停止.
- 替换已有软链接时只替换链接, 保留原链接指向的内容.
- 所有建链确认均默认同意 `[Y/n]`, 包括先备份普通文件或目录再建链. 回车确认, 输入 `n` 取消. 单独移除 (`--unlink`) 仍默认取消 `[y/N]`. 建链失败时会尝试恢复原配置.

环境变量 `NOSAFELINK` 非空时 (包括 `0`), `safe_link.sh` 会跳过确认, 先备份已有目标 (包括旧软链接本身), 再替换或移除. 同名备份已存在时仍会停止. 将变量设为空字符串或执行 `unset NOSAFELINK` 可恢复确认. 如需仅对一次安装生效, 使用 `NOSAFELINK=1 make install`.

### 本地 PithyVim 核心

- `make install` 使用插件管理器提供的核心. 如果 `nvim/lua/pithyvim` 已存在, 确认后移除软链接或将普通文件、目录移到时间戳备份路径.
- `make local` 安装相同的 Neovim 配置, 并将 `nvim/lua/pithyvim` 链接到本地核心. 默认使用 `../pithyvim/lua/pithyvim`, 可用 `make local NVIM_CORE_PATH="/path/to/pithyvim"` 指定仓库.
- 两个命令都先配置 Neovim, 再处理本地核心. 默认逐项确认. 如果第二步取消或失败, 第一步的结果会保留. 两步都成功后才清除 `nvim/lazy-lock.json`.

## 清理

> [!WARNING]
> `make cleanall` (别名 `make call`) 会丢弃仓库中的未暂存修改并删除未被 Git 忽略的未跟踪文件和目录. 执行前请先备份本地工作.

- `make clean` 删除 `~/.config/nvim`、`~/.cache/nvim`、`~/.local/share/nvim`、`~/.local/state/nvim` 和项目中的 `nvim/lazy-lock.json`、`nvim/lua/pithyvim`. 即使配置路径是普通目录, 也会被删除.
- `make cleanall` 先执行 `make clean`, 再执行 `git restore .` 和 `git clean -fd`, 最后删除 `nvim/pithyvim.json`. 该命令会保留已写入 Shell、Git、SSH 和 tmux 配置的导入语句.

# 安装

**配置入口文件:**

- Unix: `~/.config/nvim/init.vim` (or `init.lua`)
- Windows: `~/AppData/Local/nvim/init.vim` (or `init.lua`)
- [\$XDG_CONFIG_HOME](https://neovim.io/doc/user/starting.html#%24XDG_CONFIG_HOME): `$XDG_CONFIG_HOME/nvim/init.vim` (or `init.lua`)

## Linux/MacOS

### 依赖项

本地安装和升级使用同级的 `bin/` 和 `opt/` 目录, `bin/` 本身须为普通目录. 默认将软件放在 `~/.local/opt/<工具名>/`, 在 `~/.local/bin/` 中创建相对软链接. 单文件程序 (如 jq) 和配套命令 (如 npm、npx、ya、uvx) 也遵循这一规则. 已安装的工具不会自动迁移.

运行 `make build LOCAL=1` 可在 Linux 或 macOS 上跳过 sudo 和系统包管理器, 只用预编译文件安装工具到 `~/.local`.
该命令仍会配置 dotfiles、模板和 profiles, 并按原流程处理字体.

- 第一组安装 jq、Neovim、ripgrep、fd 和 Node.js (含 npm). 第二组可选安装 fzf 和 lazygit, 下载时缺少 jq 会一并安装.
- 下载需要 curl, 解压需要 tar 和 gzip. jq 支持 x86_64 和 ARM64. 不编译源码, 不安装其余系统依赖.
- 再次运行 `make build LOCAL=1` 或普通 `make build` 都会检查 `~/.local/bin`, 已安装的工具不会重复安装.
  若本地版本过低, 脚本会保留原文件, 显示当前版本和最低要求, 并提示运行 `make update_deps`. 普通模式仍会处理其余系统依赖.

普通 `make build` 的依赖清单如下.

| 平台 | 必选包 | 可选包 |
| --- | --- | --- |
| Arch Linux / Manjaro | `neovim`, `git`, `ripgrep`, `fd`, `gcc`, `make`, `curl`, `jq`, `tar`, `gzip`, `zip`, `unzip`, `fontconfig`, `npm` | `fzf`, `lazygit`, `tmux`, `python` |
| Fedora | `neovim`, `git`, `ripgrep`, `fd-find`, `gcc`, `glibc-devel`, `make`, `curl`, `jq`, `tar`, `gzip`, `zip`, `unzip`, `fontconfig`, `npm` | `fzf`, `lazygit`, `tmux`, `python3` |
| Ubuntu | `git`, `gcc`, `make`, `curl`, `jq`, `tar`, `gzip`, `zip`, `unzip`, `fontconfig`, `neovim`, `ripgrep`, `fd-find`, `npm` | `fzf`, `lazygit`, `tmux`, `python3` |
| macOS | `neovim`, `git`, `ripgrep`, `fd`, `jq`, `gnu-sed`, `gnu-tar`, `zip`, `node` | `fzf`, `lazygit`, `tmux`, `python` |

- 普通命令行工具在 `PATH` 或 `~/.local/bin` 中可用时, 不再请求安装对应的软件包. `fontconfig` 和 `glibc-devel` 仍交给系统包管理器处理.
- 四个平台的可选 Python 依赖均为 **Python 3**. Arch Linux / Manjaro 使用包名 `python`, macOS 的 `python` 是 Homebrew 的 Python 3 公式别名, Fedora 和 Ubuntu 使用包名 `python3`.
- Ubuntu、Fedora、Arch Linux（含 Manjaro）和 macOS 会复用符合版本要求的 Neovim (≥ 0.11.3)、ripgrep (≥ 14)、fd (≥ 8.4) 和 Node.js (≥ 22, 且需有 `npm`). 包管理器无法提供兼容版本时, 会下载匹配系统和架构的官方预编译包并安装到 `~/.local`. 按提示将 `~/.local/bin` 放到 `PATH` 前面.
- Fedora 和 Ubuntu 会检查 `lazygit` 是否已安装或能从已启用的仓库安装. 仓库缺包时, 脚本会提示手动安装, 其他可选包照常处理.
- 字体独立安装, 详见 [Nerd Fonts 字体](docs/font.md).

配置步骤失败时, `make build` 会在安装依赖前停止. 进入安装阶段后, 跳过某组依赖或通过预编译包补装成功都不算失败.
若有步骤失败, 脚本会继续处理其余独立项目, 最后返回非零状态, 不显示安装完成提示.

> [!TIP]
> `make build` 可选择地安装依赖项. 其先显示依赖及用途, 然后分别询问是否安装必选包和整组可选包. 普通模式和 `LOCAL=1` 两组均默认跳过 `[y/N]`. Linux 安装需要 root 或 sudo 权限, macOS 使用 Homebrew, 安装必选包前需要 Xcode Command Line Tools.

> [!TIP]
> **proxy**
> Linux/MacOS: `export HTTP_PROXY=http://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} HTTPS_PROXY=http://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} FTP_PROXY=http://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} ALL_PROXY=socks://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} NO_PROXY=localhost,127.0.0.0/8,::1 http_proxy=http://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} https_proxy=http://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} ftp_proxy=http://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} all_proxy=socks://${PROXY_IP:-127.0.0.1}:${PROXY_PORT:-7890} no_proxy=localhost,127.0.0.0/8,::1`

### 命令行增强工具

运行 `make enhance` 可以批量确认安装 `yazi`、`dust`、`lazygit`、`eza`、`bat`、`zoxide`、`starship`、`delta`、`uv`、`tmux` 和 `go`. 普通模式和 `LOCAL=1` 均默认确认安装 `[Y/n]`, 重新下载并覆盖已有压缩包仍默认取消. 软件包安装支持 Arch Linux / Manjaro、Fedora、Ubuntu 和 macOS.

如果只想安装到用户目录, 运行 `make enhance LOCAL=1`. 该模式跳过系统包管理器和 sudo 检查, 支持上述工具中除 Go 外的 10 个工具. 安装目录默认为 `~/.local`, 可在提示时更改.

项目的 tmux 配置要求 3.8 及以上版本. 缺少 tmux 或版本过低时, 在仓库根目录运行 `make enhance`. 能解析配置的旧版服务会跳过项目配置并在状态栏提示更新. 部分早期版本可能在显示提示前报语法错误, 此时也可直接运行 `make enhance`. 升级后请在新服务中使用配置.

两种模式都复用 tmux 3.8 及以上版本 (包括 3.8a). 已装版本过低时直接从 [tmux/tmux-builds](https://github.com/tmux/tmux-builds/releases/latest) 下载匹配平台的稳定版.
未安装时, 默认模式优先使用系统包管理器. APT 候选低于 3.8、没有候选或安装后版本不达标时改用下载.
tmux 下载使用 curl、jq 和 tar, 不复用旧压缩包. 验证版本后安装到所选目录的 `opt/tmux/tmux`, 通过 `bin/tmux` 软链接调用.
替换本地 tmux 前会询问 `[Y/n]`. 回车确认, 输入 `n` 取消. 替换后不留新备份, 已有的 `tmux.bak` 保持不变. 请将该 bin 目录放在 PATH 前面.

其他支持压缩包安装的工具可复用 `~/Downloads` 中以工具名开头的 `.tar.gz` 或 `.zip` 文件. 从 GitHub 交互式下载需要 `curl`、`jq` 和 `fzf`. 下载时优先查找当前 `PATH`, 再查找 `~/.local/bin`. 缺少依赖时, 可按提示输入已下载压缩包的完整路径.

`make build` 和 `make enhance` 在安装压缩包前会执行包内主程序的版本命令. 请只使用可信来源的压缩包. 若程序无法启动, 脚本会报告失败, 不创建该工具的安装目录和命令入口.

`tmux-agent` 首次加载时使用 Go 编译. 如果软件源安装失败, 请按 [Go 官方安装说明](https://go.dev/doc/install) 安装完整工具链.

默认模式按平台安装 PDF 阅读器。Linux 使用 Zathura 和 Poppler PDF 后端，macOS 使用 Homebrew Cask 安装 Skim。`LOCAL=1` 跳过 PDF 阅读器。

两种模式都会同步 `~/.zsh/plugins` 下的 Zsh 语法高亮和自动建议插件. 缺失的插件会自动安装, 已有的插件仓库会通过 Git 快进更新.
创建插件目录失败或任一插件同步失败时, `make enhance` 返回非零状态. 一个插件同步失败不影响另一个插件的同步.

两种模式都会跳过已满足要求的工具. 默认模式还会提示当前软件源里缺少的包. 如需手动下载安装, 见[手动安装命令行增强工具](docs/manual.md#手动安装命令行增强工具).

### 升级已安装的依赖

在仓库根目录运行 `make update_deps`. 该命令用 Bash 检查 `make build` 和 `make enhance` 的软件依赖. 未安装的工具会跳过, 不同步配置、字体、Shell 插件或 Mason 包.

升级系统包、本地安装、替换及移除旧入口默认选择是 `[Y/n]`. 刷新 APT 索引默认选择否 `[y/N]`. 回车接受默认值, 输入结束时取消当前确认.

一次只运行一个升级实例. 升级期间请勿手动替换相关命令入口.

**本地升级先下载并验证新版, 再删除旧版并安装.** 取消、下载失败、下载包版本不符或发现入口冲突时, 不删除旧版.
删除后没有备份或自动回滚. 此时中断或安装失败可能需要重新安装.

1. **系统包**. 查询 APT、pacman、yay (AUR)、DNF 或 Homebrew, 列出已安装版本和候选版本, 按包管理器确认升级. APT 刷新索引前会单独询问. 在 Arch Linux 和 Manjaro 上, 仅当 `checkupdates` 与 `pacman -Qu` 的结果一致且全部待升级包都属于项目时, 才会询问是否升级这些官方包. 否则提示先完成系统更新, 本轮跳过官方包及其本地回退. yay 单独查询和确认.
1. **预编译包**. 检查 `~/.local/bin` 和 PATH 中的命令, 包括 `fdfind` 和 `batcat`. 对支持本地安装的工具, 比较 GitHub 最新稳定版与当前版本. Node.js 使用官方最新发行版, 可能跨主版本. 系统包升级后仍落后于上游时, 可确认在 `~/.local` 另装新版, 保留系统包. 拒绝系统包升级时, 本轮不再为该包下载新版.
1. **tmux**. APT 没有候选版本或候选低于 3.8 时, 不升级 APT 的 tmux 包, 直接检查 [tmux/tmux-builds](https://github.com/tmux/tmux-builds/releases/latest). 本地已是最新稳定版时跳过下载.
1. **本地程序**. 按项目布局安装的工具会整体替换 `opt/<工具名>/`, 其中的 `.bak` 和其他自存文件会随旧版删除. 目录外的历史备份不受影响. tmux 只替换程序本体, 保留已有 `tmux.bak`. Node.js 会保留 npm 全局包及其命令.
1. **外部程序**. 显示命令入口和真实路径. 同路径入口只确认一次. 旧入口位于其他可写用户目录时, 下载并验证新版后会另行询问是否删除旧入口. 拒绝会取消该项升级. 删除软链接时保留它指向的文件. 不会为删除旧入口调用 sudo.
1. **NVM**. 通过目录软链接访问 NVM 版本时也会保留原程序. 确认后将新版装到 `~/.local`. 用 `command -v node` 查看当前 Shell 实际选用的版本路径.

GitHub 查询需要 `curl` 和 `jq`. 找不到匹配平台的预编译包时会提示并跳过. 版本检查失败、下载失败、路径冲突或安装失败时会继续处理其他工具, 最后汇总失败项并返回非零状态. 使用本地版本时, 请将对应的 `bin` 目录放在 PATH 前面.

## Windows

### 依赖项

- 必选项
    - neovim ([官网](https://github.com/neovim/neovim/blob/master/INSTALL.md#install-from-download), [win64](https://github.com/neovim/neovim/releases/latest/download/nvim-win64.msi))
    - git
    - mingw ([官网](https://www.mingw-w64.org/downloads/), [github](https://github.com/niXman/mingw-builds-binaries))
    - npm (node.js) ([官网](https://nodejs.cn/download/))
    - rg (ripgrep) ([官网](https://github.com/BurntSushi/ripgrep/releases/))

### 安装步骤

Install the [PithyVimart](https://github.com/qeuroal/Pithyvimart) with [PowerShell](https://github.com/PowerShell/PowerShell)

- Make a backup of your current Neovim files:
    ```powershell
    # required
    Move-Item $env:LOCALAPPDATA\nvim $env:LOCALAPPDATA\nvim.bak

    # optional but recommended, which makes a backup
    Move-Item $env:LOCALAPPDATA\nvim-data $env:LOCALAPPDATA\nvim-data.bak
    ```
- Clone the starter
    ```powershell
    git clone https://github.com/qeuroal/pithyvimart.git $env:LOCALAPPDATA\nvim
    ```
- **(optional but not recommended)** Remove the `.git` folder, so you can add it to your own repo later
    ```powershell
    Remove-Item $env:LOCALAPPDATA\nvim\.git -Recurse -Force
    ```
- Start Neovim!
    ```powershell
    nvim
    ```

> [!TIP]
> **proxy**
> - POWERSHELL: `$Env:http_proxy="http://127.0.0.1:7890";$Env:https_proxy="http://127.0.0.1:7890";$Env:socket_proxy="http://127.0.0.1:7890";$Env:all_proxy="http://127.0.0.1:7890"`
> - CMD: `set "http_proxy=http://127.0.0.1:7890" & set "https_proxy=http://127.0.0.1:7890" & set "all_proxy=http://127.0.0.1:7890" & set "socket_proxy=http://127.0.0.1:7890"`

# 定制配置

## 项目自定义配置

### 使用 .lazy.lua 文件

通过本地配置功能，可以在项目根目录的 `.lazy.lua` 文件中编写项目配置。当你在 Neovim 中打开项目并允许加载该文件后，这些设置就会生效。

**项目特定配置**

在项目根目录中创建一个文件, 以下是一个示例 `.lazy.lua`:

```lua
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4
vim.g.autoformat = false

return {}
```

与 `~/.config/nvim/lua/plugins/` 中的插件配置一样，文件末尾必须返回一个表，即使是空表 `return {}`。

然后, 如果您关闭 NeoVim 并在项目目录中重新打开它, 您会看到一个提示, 询问您是否信任该 `.lazy.lua` 文件:

```text
~/my-project/.lazy.lua is not trusted.
   [i]gnore, (v)iew, (d)eny, (a)llow:
```

这是因为 `.lazy.lua` 是一个可以执行任意代码的 Lua 脚本。确认信任该文件后，可以按下 `a` 允许加载。
在上面的示例中，我们将 `tabstop` 和 `shiftwidth` 设置为 4，并禁用自动格式化。你可以根据需要添加更多设置。

**项目特定的插件配置**

还可以为插件设置不同的配置, 这些配置将合并到 `~/.config/nvim` 目录中的全局配置中, 以下是一个示例：

```lua
return {
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = {
        java = { "google-java-format" },
        vue = { " EsLintFixAll" },
      },
    },
  },
}
```

在配置中, 我们复制插件定义 `stevearc/conform.nvim` 并对 Java 和 Vue 文件类型设置不同的 `formatters_by_ft`, 将设置 `google-java-format` 为 Java 文件格式化程序, 将设置 `EsLintFixAll` 为 Vue 文件  `linter` , 这些设置将递归复制到全局插件配置中, 因此您不必担心会丢失某些全局配置.

**文件类型特定配置**

甚至可以在 `.lazy.lua` 文件中为项目特定的配置添加文件类型特定的配置, 以下是一个示例：

```lua
vim.api.nvim_create_autocmd("FileType", {
  pattern = "json",
  group = vim.api.nvim_create_augroup("json", { clear = true }),
  callback = function(opts)
    vim.opt.tabstop = 2
    vim.opt.shiftwidth = 2
    vim.g.autoformat = true
  end,
})

return {}
```

在这个例子中，我们为 JSON 文件类型创建了一个自动命令，将 `tabstop` 和 `shiftwidth` 设置为 2，并启用自动格式化，适用于使用 2 个空格缩进的 JSON 文件。

> 参考[这里](https://kezhenxu94.me/blog/lazyvim-project-specific-settings)

**设置项目级 snacks**

```lua
return {
  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        sources = {
          files = {
            follow = true, -- follow symlinks
            hidden = true, -- show hidden files
          },
          grep = {
            follow = true, -- follow symlinks
            hidden = true,
          },
          grep_word = {
            follow = true, -- follow symlinks
          },
          explorer = {
            hidden = true,
            -- ignored = true, -- show ignored files
            layout = {
              preset = "sidebar",
              preview = { main = true, enabled = false },
            },
          },
        },
      },
    },
  },
}
```

#### QAs

[重新信任 `.lazy.lua`](docs/QAs.md#重新信任-lazylua)

## 定制 SHELL config

默认导入路径为: `$HOME/.config/pithy_custom_config` 文件, **如果存在, 则默认导入**.

> [!TIP]
> 该文件为 **唯一** 的导入外部配置的文件.

## 使用 EditorConfig

在项目中创建 `.editorconfig` 文件.

- 总控文件: `$HOME/.editorconfig`

### help

- 查看当前文件读取到的全部 EditorConfig 属性
    ```vim
    :lua print(vim.inspect(vim.b.editorconfig))
    ```
- 查看向上所有可能找到的文件：
    ```vim
    :lua local p=vim.fs.dirname(vim.api.nvim_buf_get_name(0)); vim.print(vim.fs.find(".editorconfig", { path=p, upward=true, limit=math.huge }))
    ```

### refs

- [EditorConfig 官方网站](https://editorconfig.org/)

# 资料相关

- Nerd Fonts 字体: 字体下载与安装方法见 [Nerd Fonts 字体](docs/font.md)
- [手动安装 TeX Live (Arch Linux, 可选)](docs/manual.md#手动安装-tex-live-arch-linux-可选)
- [手动安装 Snacks.image 预览依赖 (Arch Linux, 可选)](docs/manual.md#手动安装-snacksimage-预览依赖-arch-linux-可选)

# QAs

常见问题与解决方法见 [QAs](./docs/QAs.md)。
