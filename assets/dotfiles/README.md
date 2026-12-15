
# 使用说明

## MacOS/Linux

- `make set_dotfiles`: 导入 Git、SSH 和 tmux 配置, 并将 dotfiles 链接到 `~/.config/pithy_configs`. 如有需要, 创建 `.zshenv`、`.zshrc` 和 `.bashrc` 并补齐加载入口. `.zshenv` 为交互式和非交互式 zsh 加载环境变量, `.zshrc` 加载交互配置, `.bashrc` 加载 Bash 配置.
- `make set_templates`: 将项目的 EditorConfig 模板链接到 `~/.editorconfig`.
- `make set_profiles`: 将项目的 Starship、Lazygit 和 Herdr 配置分别链接到 `~/.config/starship.toml`、`~/.config/lazygit/config.yml` 和 `~/.config/herdr/{config.toml,scripts,vendor}`.
- `make set_all`: 执行 `make set_dotfiles`、`make set_templates` 和 `make set_profiles` 的配置步骤.
- `make build`: 先执行 `make set_all` 的配置步骤, 再处理[软件包和字体安装](../../README.md#依赖项).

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

