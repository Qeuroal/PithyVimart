
# 使用说明

## MacOS/Linux

- `make set_dotfiles`: 先将 dotfiles 链接到 `~/.config/pithy_configs`, 再导入 Git、SSH 和 tmux 配置. 如有需要, 创建 `.zshenv`、`.zshrc` 和 `.bashrc` 并补齐加载入口. `.zshenv` 为交互式和非交互式 zsh 加载环境变量, `.zshrc` 加载交互配置, `.bashrc` 加载 Bash 配置.
- `make set_templates`: 将项目的 EditorConfig 模板链接到 `~/.editorconfig`.
- `make set_profiles`: 将项目的 Starship、Lazygit 和 Herdr 配置分别链接到 `~/.config/starship.toml`、`~/.config/lazygit/config.yml` 和 `~/.config/herdr/{config.toml,scripts,vendor}`.
- `make set_all`: 执行 `make set_dotfiles`、`make set_templates` 和 `make set_profiles` 的配置步骤.
- `make build`: 先执行 `make set_all` 的配置步骤, 再处理[软件包和字体安装](../../README.md#依赖项).

Git 和 SSH 的导入内容写在 `~/.gitconfig` 和 `~/.ssh/config` 开头. 缺失或空文件无需备份, 已有导入标记时跳过.
如果配置文件是软链接 (包括失效链接), 脚本会显示手动导入内容并跳过, 保留链接及其目标. tmux 配置仍追加到文件末尾.

需要备份时, Starship 和 `pithy_configs` 使用同名的 `.bak`, Git 和 SSH 依次尝试 `.default.bak` 和 `.sed.bak`.
可用的备份名都被占用时, 脚本保留原配置和旧备份, 提示冲突路径并返回失败. 请先移走旧备份再重试.
`pithy_configs` 链接失败会停止后续导入, 其他冲突只跳过对应项.

```mermaid
flowchart TB
    Build["make build"] --> All["make set_all"]
    All --> Dotfiles["make set_dotfiles<br/>链接 dotfiles, 导入 Git、SSH、tmux 和 Shell 配置"]
    All --> Templates["make set_templates<br/>链接 EditorConfig 模板"]
    All --> Profiles["make set_profiles<br/>链接 Starship、Lazygit 和 Herdr 配置"]

    Dotfiles --> Done["配置完成"]
    Templates --> Done
    Profiles --> Done

    Done -->|从 make build 进入| Packages["分别询问是否安装必选包和可选包"]
    Packages --> Fonts{"本地有字体压缩包?"}
    Submodule["make gitsubmoduleupdate<br/>更新资源子模块"] -. 提供字体压缩包 .-> Fonts
    Fonts -->|有| Install["安装字体"]
    Fonts -->|无| Skip["跳过字体安装"]
```

> [!TIP]
> Make 命令的缩写见 [Makefile 的目标列表](../../Makefile:5).

### 交互确认

`tconda`、`fkill` 和 `tks` 提示 `[Y/n]` 时, 回车会同步环境、终止选中的进程或关闭指定的 tmux 会话. 输入 `n` 取消.

### Linux 磁盘巡检和清理

加载上述 dotfiles 后, 新开的 Bash 和 Zsh 交互终端可直接使用 `sysclean`. 也可以从仓库根目录执行
`./assets/dotfiles/bin/sysclean --list`. 使用系统的 `/usr/bin/python3` (3.9+) 和 GNU `du`, 无需安装 Python 包.

| 命令 | 用途 |
|---|---|
| `sysclean --list` | 只读查看磁盘、缓存、临时文件、日志、崩溃转储、孤立包和内核等 |
| `sysclean --large [目录]` | 只读列出占用最大的 20 个文件和一级目录大小, 默认扫描家目录 |
| `sysclean --dry-run` | 预览所有可维护项. 可加项目名缩小范围, 例如 `sysclean --dry-run yay pip` |
| `sysclean` | 用 fzf 选择项目, Tab 多选, Enter 查看, Esc 退出. 无 fzf 时输入项目名 |
| `sysclean yay pip` | 逐项询问 `[Y/n]`, 回车确认, 输入 `n` 跳过 |
| `sysclean --help` | 查看选项和项目名 |

清理仅限下列目录. `$XDG_CACHE_HOME` 未设置时使用 `~/.cache`. 工具会显式指定缓存路径,
不会自动追踪各包管理器的其他自定义目录. 不要在安装、更新或构建期间清理.

| 项目 | 路径 | 确认后的操作 |
|---|---|---|
| `yay` | `$XDG_CACHE_HOME/yay` | 用 `pacman` 和 `vercmp` 核对已安装包的版本. 永久删除清单内的旧构建包, 保留当前版本、较新版本和最近一个旧版 |
| `pip` | `$XDG_CACHE_HOME/pip` | `pip cache purge` 清空 HTTP 和 wheel 缓存, 共用缓存的环境可能需要重新下载或构建 |
| `npm` | `~/.npm/_cacache` | `npm cache verify` 校验并回收无用内容, 使用独立的临时日志目录 |
| `go` | `$XDG_CACHE_HOME/go-build` | `go clean -cache` 清理构建缓存, 保留下载的模块 |

yay 只检查软件包子目录中的 `.pkg.tar.zst`、`.pkg.tar.xz` 和 `.pkg.tar.gz`. 不删除源文件、未安装包或链接.
其他三项在交互时展示目录和具体操作, 用 `--dry-run` 查看完整命令.
npm 预览中的 `<临时目录>` 是占位符. 确认后才创建目录, 命令成功或失败后均移除, 避免清理已有日志.
完成后逐项显示清理前后的目录占用及差值. 差值按字节计算, 不代表分区即时释放的空间. 统计失败时显示变化未知.
操作不可撤销. 需要离线安装或回退到更早版本时, 请跳过对应项目.

清理要求普通用户和交互终端. 不自动提权, 不卸载软件包. 浏览器、Conda、uv、回收站和系统目录只报告占用或处理建议,
快照留给 Timeshift 管理. 某一项失败时, 其余独立项继续处理, 最后返回非零.
巡检时缺少可选命令会跳过, 查不到孤立包也属正常. 已安装的查询命令执行失败时, 混选的清理项仍会逐项询问.
`--large` 遇到目录遍历、文件属性读取或一级目录统计失败时, 保留已读结果, 提示扫描不完整并返回非零.

从仓库根目录运行 `/usr/bin/python3 -IB tests/test_sysclean.py -v` 可在临时 HOME 下使用模拟命令执行隔离测试.

## Windows

### 配置别名

命令提示符窗口下输入 `cmd /?` 打开 cmd 帮助, 向下翻, 会发现 cmd 启动的时候会搜索注册表的两个键值, 并执行这两个键值对应的命令.

- 对所有用户生效: `HKEY_LOCAL_MACHINE\Software\Microsoft\Command Processor\AutoRun`
- 对当前用户生效: `HKEY_CURRENT_USER\Software\Microsoft\Command Processor\AutoRun`

**配置步骤**:

1. 按 `Win + R`，输入 `regedit` 回车。
1. 找到路径：`HKEY_CURRENT_USER\Software\Microsoft\Command Processor`
1. 在右侧空白处右键 -> **新建** -> **字符串值**。
1. 名称命名为：`AutoRun`

   默认情况下是没有 AutoRun 这个键值的, 需要自己新建, 类型为字符串.

1. 双击它，数值数据填入你刚才创建的文件的**绝对路径** (如 `"%USERPROFILE%\pithyvimart\assets\dotfiles\.aliases.bat"`)

   若 AutoRun 已经存在, 则可以使用 `&` 连接 (如 `原有的命令 & "%USERPROFILE%\pithyvimart\assets\dotfiles\.aliases.bat"`)

