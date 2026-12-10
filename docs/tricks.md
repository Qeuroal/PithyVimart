# 命令行在已经打开的 Neovim 中打开文件

1. 在目标 Neovim 中查看 socket 地址: `:echo v:servername`
1. 在终端中打开文件:

   ```bash
   nvim --server 'socket地址' --remote '/文件的绝对路径'
   ```

   将 socket地址 替换为第一步输出的完整地址, 文件会在原来的 Neovim 中打开.

## refs

- [Neovim 远程控制：--server、--remote、--remote-expr](https://neovim.io/doc/user/remote/)
- [Neovim 变量：v:servername](https://neovim.io/doc/user/vvars/#v%3Aservername)
- [启动过程](https://neovim.io/doc/user/starting/#initialization)

# 在当前窗口重启 Neovim 并重新加载配置

在 Neovim 0.12 中, 保存所有改动后执行 `:restart`, 或在 Normal 模式按 `ZR`.
Neovim 会重新读取启动配置, 并在当前界面恢复打开的文件, 标签页和分屏.
具体恢复哪些内容由 `sessionoptions` 决定.

详见 `:help :restart` 和 `:help 'sessionoptions'`.

# 在 Snacks 终端里滚动输出

按 `Ctrl-/` 打开 Snacks 终端. 浏览之前的输出时, 先切到 Normal 模式. 有两种方法.

- **Snacks 快捷键**. 快速按两次 `Esc`.
- **Neovim 内置快捷键**. 先按 `Ctrl + \` (反斜杠), 松开后再按 `Ctrl + n`.

进入 Normal 模式后, 可以用这些键浏览输出.

- `j` / `k` 向下 / 向上移动一行.
- `Ctrl-u` / `Ctrl-d` 向上 / 向下滚半屏.
- `gg` / `G` 跳到可见终端历史的顶部 / 最新输出.

按 `i` 回到终端输入模式, 继续输入命令. 切换模式时, 终端里的程序会继续运行.

详见 `:help terminal-input`, `:help CTRL-U` 和 `:help CTRL-D`.
