NVIM_CORE_PATH = ../pithyvim
SHELL := /bin/bash

.PHONY: i install \
	l local \
	ul unlocal

i install:
	@bash scripts/shared/safe_link.sh ./nvim "$$HOME/.config/nvim"
	@bash scripts/shared/safe_link.sh --unlink ./nvim/lua/pithyvim
	@rm -f ./nvim/lazy-lock.json

l local:
	@bash scripts/shared/safe_link.sh ./nvim "$$HOME/.config/nvim"
	@bash scripts/shared/safe_link.sh "$(NVIM_CORE_PATH)/lua/pithyvim" ./nvim/lua/pithyvim
	@rm -f ./nvim/lazy-lock.json

ul unlocal:
	@[ -L "./nvim/lua/pithyvim" ] && unlink "./nvim/lua/pithyvim" || true
	@git restore ./nvim/lua/config/lazy.lua

.PHONY: build \
	enhance \
	update_deps

build: set_all
	@bash scripts/install.sh

enhance:
	@bash scripts/install_enhancements.sh

update_deps:
	@bash scripts/update_deps.sh

.PHONY: sa set_all \
	sd set_dotfiles \
	st set_templates \
	sp set_profiles

sa set_all: set_dotfiles set_templates set_profiles

sd set_dotfiles:
	@bash scripts/set_dotfiles.sh

st set_templates:
	@bash scripts/shared/safe_link.sh ./assets/templates/.editorconfig "$$HOME/.editorconfig"

sp set_profiles:
	@bash scripts/link_profiles.sh

.PHONY: ccache cleancache \
	fr fresh \
	clean \
	call cleanall \
	clean_outdated_link

ccache cleancache:
	@rm -v ~/.local/state/nvim/shada/main.shada

fr fresh:
	@rm -rf ~/.local/share/nvim/
	@rm -rf ./nvim/lazy-lock.json

clean:
	@rm -rf ~/.config/nvim
	@rm -rf ~/.cache/nvim
	@rm -rf ~/.local/share/nvim
	@rm -rf ~/.local/state/nvim
	@rm -rf ./nvim/lazy-lock.json
	@rm -rf ./nvim/lua/pithyvim

call cleanall: clean
	@git restore . && git clean -fd
	@rm -rf ./nvim/pithyvim.json

clean_outdated_link:
	@bash -c '([[ -L ~/.aliases ]] && echo "unlinking ~/.aliases..." && unlink ~/.aliases) || echo "no ~/.aliases symlink to remove."'
	@bash -c '([[ -L ~/.tmux.conf ]] && echo "unlinking ~/.tmux.conf" && unlink ~/.tmux.conf) || echo "no ~/.tmux.conf symlink to remove."'
	@bash -c '([[ -L ~/.custom_gitconfig ]] && echo "unlinking ~/.custom_gitconfig" && unlink ~/.custom_gitconfig) || echo "no ~/.custom_gitconfig symlink to remove."'
	@bash -c '([[ -L ~/.ssh/.custom_sshconfig ]] && echo "unlinking ~/.ssh/.custom_sshconfig" && unlinking ~/.ssh/.custom_sshconfig) || echo "no ~/.ssh/.custom_sshconfig symlink to remove."'

.PHONY: gcf gitconfig \
	gm gitmerge \
	gsu gitsubmoduleupdate \
	gsr gitsubmoduleremote

gcf gitconfig:
	git config --global diff.tool nvimdiff
	git config --global difftool.prompt false
	git config --global alias.vd difftool
	git config --global difftool.trustExitCode true
	git config --global mergetool.trustExitCode true

GITMERGE_INFO ?=
MERGE_MSG = merge dev$(if $(GITMERGE_INFO), ($(GITMERGE_INFO)))
MASTER_WT = $(shell git worktree list --porcelain | awk '/^worktree / {p=substr($$0,10)} /^branch refs\/heads\/master$$/ {print p; exit}')
ifneq ($(filter gm gitmerge,$(MAKECMDGOALS)),)
gm gitmerge:
ifneq ($(MASTER_WT),)
	@git -C "$(MASTER_WT)" pull --ff-only
	@git -C "$(MASTER_WT)" merge --no-ff -m "$(MERGE_MSG)" dev
	@git -C "$(MASTER_WT)" push
else
	@git switch master && \
		git pull --ff-only && \
		git merge --no-ff -m "$(MERGE_MSG)" dev && \
		git push && \
		git switch dev
endif
endif

gsu gitsubmoduleupdate:
	git submodule init
	git submodule update

gsr gitsubmoduleremote:
	# `git submodule update` restores the submodule version in the remote repository
	git submodule update --remote

.PHONY: help

help:
	@printf '%s\n' '用法  make <目标> [变量=值]' \
		'  NOSAFELINK 非空时（包括 0）跳过软链接确认，自动备份已有目标'
	@printf '\n%s\n' '首次使用建议'
	@printf '%s\n' \
		'  1. 运行 make install 安装 Neovim 配置。已有配置会在确认后备份并替换。' \
		'  2. 按需运行 make build 配置 dotfiles 和安装依赖。如需项目字体，先运行 make gsu。' \
		'  3. 按需运行 make enhance 安装命令行增强工具。'
	@printf '\n%s\n' 'Neovim 配置'
	@printf '  %-28s %s\n' \
		'install (i)' '将 ~/.config/nvim 链接到项目的 nvim 目录，替换前询问确认' \
		'local (l)' '安装配置并链接本地 PithyVim 核心，可用 NVIM_CORE_PATH 指定路径' \
		'unlocal (ul)' '移除本地核心链接，并还原 lazy.lua'
	@printf '\n%s\n' '依赖管理'
	@printf '  %-28s %s\n' \
		'build' '配置 dotfiles、模板和 profiles，并交互式安装依赖' \
		'build LOCAL=1' '保留配置和字体步骤，仅安装可直接下载的工具到 ~/.local，跳过 sudo 和包管理器' \
		'enhance' '按需安装终端增强工具，如 tmux (≥ 3.8)、yazi 和 lazygit' \
		'enhance LOCAL=1' '跳过包管理器和 sudo，使用压缩包安装到用户目录（默认 ~/.local）' \
		'update_deps' '检查并升级已安装的项目依赖'
	@printf '\n%s\n' '环境配置'
	@printf '  %-28s %s\n' \
		'set_all (sa)' '配置 dotfiles、编辑器模板和 profiles' \
		'set_dotfiles (sd)' '配置 dotfiles' \
		'set_templates (st)' '将 ~/.editorconfig 链接到项目模板，替换前询问确认' \
		'set_profiles (sp)' '链接 profiles'
	@printf '\n%s\n' '清理'
	@printf '  %-28s %s\n' \
		'cleancache (ccache)' '删除 Neovim 的 main.shada 状态文件' \
		'fresh (fr)' '删除 Neovim 数据目录和插件锁文件' \
		'clean' '删除 Neovim 配置、缓存、数据和状态目录，以及项目中的锁文件和核心' \
		'cleanall (call)' '执行 clean，丢弃未暂存修改，删除未忽略的未跟踪文件、目录和 pithyvim.json' \
		'clean_outdated_link' '移除旧版 dotfiles 的符号链接'
	@printf '\n%s\n' 'Git'
	@printf '  %-28s %s\n' \
		'gitconfig (gcf)' '配置全局 nvimdiff 及 git vd 别名' \
		'gitmerge (gm)' '将 dev 合并到 master 并推送，可用 GITMERGE_INFO 补充合并说明' \
		'gitsubmoduleupdate (gsu)' '初始化子模块并检出仓库记录的版本' \
		'gitsubmoduleremote (gsr)' '将子模块更新到远程版本'
	@printf '\n%s\n' '帮助'
	@printf '  %-28s %s\n' 'help' '显示此帮助'

