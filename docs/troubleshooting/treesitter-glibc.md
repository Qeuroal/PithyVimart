# nvim-treesitter 安装解析器失败, 提示 `GLIBC_x.y not found`

多个语言解析器在 `tree-sitter build` 阶段失败, 并出现类似报错:

```text
[nvim-treesitter/install/bash] error: Error during "tree-sitter build":
tree-sitter: /lib/aarch64-linux-gnu/libc.so.6: version `GLIBC_2.39' not found (required by tree-sitter)
```

如果报错末尾是 `required by tree-sitter`, 先检查各语言共用的 Tree-sitter CLI. 同一版本的 CLI 在不同环境中编译, 对 glibc 的要求可能不同. 例如, 在 glibc 2.35 的 ARM64 主机上, Mason 安装的 0.26.8 要求 glibc 2.39, 换用 conda-forge 的同版本构建后即可运行. 无需替换系统 glibc.

## 1. 检查系统环境

```bash
uname -m
getconf GNU_LIBC_VERSION
```

下文以 `aarch64` 和 `glibc 2.35` 为例. 在首次启动 Neovim 前, 将兼容的 CLI 独立安装到 `~/.local/bin/tree-sitter`, 无需 sudo 或修改 PithyVimart 源码.

PithyVim 在 PATH 中找到可执行的 `tree-sitter` 后, 就会跳过 Mason 的 CLI 安装步骤. 还需用 `--version` 确认程序能正常启动.

## 2. 下载并解压兼容的 Tree-sitter CLI

以下安装包仅适用于 ARM64 Linux. 其他平台请从 [conda-forge](https://anaconda.org/conda-forge/tree-sitter-cli/files) 选择匹配的构建, 并确认版本满足 [nvim-treesitter 的要求](https://github.com/nvim-treesitter/nvim-treesitter#requirements).

示例使用 Anaconda 中的 `conda_package_handling` 解压. 如果 Anaconda 安装在其他位置, 请调整 Python 路径. 在同一终端中完成下载、解压和安装.

```bash
package=tree-sitter-cli-0.26.8-h4f14f73_0.conda
workdir=$(mktemp -d /tmp/pithy-treesitter.XXXXXXXX) &&
  curl -fL -o "$workdir/$package" "https://conda.anaconda.org/conda-forge/linux-aarch64/$package" &&
  "$HOME/anaconda3/bin/python" - "$workdir/$package" "$workdir/pithy-cli" <<'PY'
import sys

import conda_package_handling.api as api

api.extract(sys.argv[1], dest_dir=sys.argv[2])
PY
```

## 3. 独立安装并验证 CLI

先确认解压出的程序能正常启动. 如果这一步失败, 保留原程序并换用兼容的构建.

```bash
"${workdir:?}/pithy-cli/bin/tree-sitter" --version
```

**仅在已有入口不兼容时备份.** 如果 `~/.local/bin/tree-sitter` 已存在, 用 `ls -l ~/.local/bin/tree-sitter` 检查来源. 已有兼容的独立程序可直接复用. 如果由其他工具管理, 优先用原管理器处理. 确认要替换自己管理的旧入口后, 才执行下面的命令. 它只移动入口本身, 保留软链接目标和已有备份.

```bash
cli="$HOME/.local/bin/tree-sitter"
if [[ ( -f "$cli" || -L "$cli" ) && ! -e "$cli.bak" && ! -L "$cli.bak" ]]; then
  mv -nT -- "$cli" "$cli.bak"
fi
```

如果原入口仍在, 先处理冲突. 安装命令会跳过任何已有文件和软链接.

```bash
cli="$HOME/.local/bin/tree-sitter"
if [[ ! -e "$cli" && ! -L "$cli" ]]; then
  mkdir -p "$HOME/.local/bin" &&
    install -m 755 "${workdir:?}/pithy-cli/bin/tree-sitter" "$cli"
fi

command -v tree-sitter
tree-sitter --version
```

预期输出示例:

```text
/home/用户名/.local/bin/tree-sitter
tree-sitter 0.26.8
```

路径和版本正确后, 按下文检查并清理本次临时目录, 再进入第 4 步. 如果找不到命令或路径不符, 参见[可选排障](#可选排障-检查-tree-sitter-路径). 如果路径正确但仍有 glibc 报错, 请换用兼容的构建后再继续.

如果安装失败且原入口为空, 可用 `mv -nT -- "$cli.bak" "$cli"` 恢复本次备份. 若新文件已生成, 先确认并移走本次安装的文件再恢复.

验证成功后, 在同一终端中检查临时目录. 确认其中只有第 2 步下载和解压的文件后, 再执行清理命令. 保留独立安装的 CLI 和已有备份.

```bash
ls -la -- "${workdir:?}"
```

```bash
if [[ ${workdir:-} =~ ^/tmp/pithy-treesitter[.][[:alnum:]]{8}$ ]]; then
  rm -rI -- "$workdir"
  unset workdir
fi
```

## 4. 安装或重装 PithyVimart

关闭 Neovim, 进入项目目录. 将示例路径换成本机的仓库位置.

```bash
cd ~/projects/pithyvimart
```

首次安装直接执行:

```bash
make && nvim
```

已有旧环境且希望完全清空后重装时, 才使用下面的命令.

> [!WARNING]
> [`make call`](../../Makefile#L64-L74) 会删除 `~/.config/nvim`、`~/.cache/nvim`、`~/.local/share/nvim` 和 `~/.local/state/nvim`, 包括插件和 Mason 安装的工具. 它还会丢弃仓库内未暂存的修改, 删除未被 Git 忽略的未跟踪文件和目录, 并清理项目中的 Neovim 本地配置. 请先将需要保留的内容备份到仓库和上述目录之外.

```bash
make call && make && nvim
```

等待插件和 Tree-sitter 解析器自动安装完成.

## 5. 验证 Neovim 使用的 CLI 和解析器

在 Neovim 中检查实际路径:

```vim
:echo exepath('tree-sitter')
```

如果路径为空或指向其他程序, 参见[可选排障](#可选排障-检查-tree-sitter-路径). 确认路径指向 `~/.local/bin/tree-sitter` 后, 直接运行该程序, 检查 `code` 为 `0` 且 `stdout` 显示预期版本.

```vim
:lua vim.print(vim.system({ vim.fn.exepath('tree-sitter'), '--version' }, { text = true }):wait())
:checkhealth nvim-treesitter
```

按需用 `:TSUpdate` 更新解析器. 如果仍有失败项, 按实际安装状态重试, 将示例语言名换成失败的解析器名称.

- 尚未安装的解析器使用 `:TSInstall bash typescript markdown_inline`.
- 已安装但需要重新构建的解析器使用 `:TSInstall! bash`. 不加 `!` 会跳过已安装的解析器.

等待安装结束, 在重启前用 `:TSLog` 确认本次构建成功. 重启后检查对应解析器能否加载:

```vim
:lua for _, lang in ipairs({ 'bash', 'typescript', 'markdown_inline' }) do print(lang, vim.treesitter.language.add(lang)) end
```

## 6. 以后重装时是否需要重新安装 CLI?

| 安装位置 | 执行 `make call` 后 |
| --- | --- |
| `~/.local/share/nvim/mason/bin/tree-sitter` | 随 Neovim 数据目录删除 |
| `~/.local/bin/tree-sitter` (独立文件) | 保留 |

只要独立安装的 CLI 仍可运行、版本满足要求且 PATH 配置生效, 以后重装只需按第 4 步操作并验证结果. 如果入口是指向 Mason 目录的软链接, 清理后链接会失效.

## 可选排障: 检查 Tree-sitter 路径

**终端找不到命令或选中了其他版本**

先运行 `~/.local/bin/tree-sitter --version` 确认独立安装的程序可以启动. 如果 `~/.local/bin` 不在 PATH 中或排在其他版本之后, 在当前终端执行:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

重复第 3 步的路径和版本检查. 仅当新终端仍找不到独立安装的 CLI 时, 才将上面的命令加入 `~/.bashrc` 或 `~/.zshrc`. 如果 Neovim 中的路径为空, 从验证通过的终端重新启动 Neovim.

**终端路径正确, 但 Neovim 仍指向 Mason 的旧版本**

Mason 默认将自己的 `bin` 目录放在 PATH 最前面. 可以在当前 Neovim 会话中临时调整顺序, 无需执行 `make call`.

```vim
:lua vim.env.PATH = vim.fn.expand('~/.local/bin') .. ':' .. vim.env.PATH
:echo exepath('tree-sitter')
```

确认路径后, 回到第 5 步验证版本并重试安装解析器. 这项调整仅对当前会话生效. 重启后若再次指向 Mason, 请在安装或更新解析器前重复上述操作.
