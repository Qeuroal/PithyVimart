#!/usr/bin/env bash
# No network, real package managers or user installations.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT
mkdir -p "$sandbox/project/assets"
cp -R Makefile scripts "$sandbox/project/"
cp -R assets/dotfiles "$sandbox/project/assets/"
cd "$sandbox/project"
for file in scripts/update_deps.sh scripts/install_tool_archive.sh assets/dotfiles/utils/gits; do bash -n "$file"; done

function stub() {
  local path="$commands/$1"
  [[ ! -e "$path" && ! -L "$path" ]]
  printf '#!/bin/bash\necho "%s $*" >> "$HOME/log"\n' "$1" > "$path"
  cat >> "$path"
  chmod +x "$path"
}

function binary() {
  printf '#!/bin/bash\necho "%s"\n' "$2" > "$1"
  chmod +x "$1"
}

function setup() {
  home="$sandbox/home $1"
  commands="$home/commands"
  bin="$home/.local/bin"
  opt="$home/.local/opt"
  mkdir -p "$commands" "$bin" "$opt" "$home/files"
  local utilities=(make bash mkdir dirname tr awk cat cp mv mktemp rm tar gzip chmod find ln jq stat)
  for name in "${utilities[@]}" readlink realpath unlink id sha256sum; do
    ln -s "$(command -v "$name")" "$commands/$name"
  done
  stub uname <<'EOF'
if [[ $1 == -s ]]; then echo Linux; elif [[ -f "$HOME/arch" ]]; then cat "$HOME/arch"; else echo x86_64; fi
EOF
  stub sudo <<'EOF'
exec "$@"
EOF
  stub curl <<'EOF'
case "${!#}" in
  --version) echo 'curl 7.80.0' ;;
  */SHASUMS256.txt)
    if [[ -f "$HOME/manifest-error" ]]; then exit 22; fi
    if [[ -f "$HOME/manifest" ]]; then cat "$HOME/manifest"; exit; fi
    echo "$(sha256sum < "$HOME/node.tar.gz" | awk '{print $1}')  node-v24.1.0-linux-x64.tar.gz" ;;
  */node-v24.1.0-linux-x64.tar.gz) cp "$HOME/node.tar.gz" "$4" ;;
  *tmux-builds/releases/latest)
    echo '{"tag_name":"v3.8a","assets":[{"name":"tmux-3.8a-linux-x86_64.tar.gz",'\
      '"browser_download_url":"https://github.com/test/tmux"}]}'
    echo 200 ;;
  https://github.com/test/tmux) cp "$HOME/tmux.tar.gz" "$4" ;;
  *sharkdp/bat/releases/latest)
    echo '{"tag_name":"v2.0.0","assets":[{"name":"bat-x86_64-linux.tar.gz",'\
      '"browser_download_url":"https://github.com/test/bat"}]}'
    echo 200 ;;
  */releases/latest) echo '{"tag_name":"v1.0","assets":[]}'; echo 200 ;;
  https://github.com/test/bat) cp "$HOME/bat.tar.gz" "$4" ;;
  *) exit 9 ;;
esac
EOF
  binary "$home/files/bat" "bat 2.0.0"
  tar czf "$home/bat.tar.gz" -C "$home/files" bat
}

function update() {
  local result=0
  printf '%s' "$1" | env -i HOME="$home" PATH="$commands" make update_deps > "$home/out" 2>&1 || result=$?
  if [[ $result != "${2:-0}" ]]; then cat "$home/out" "$home/log"; exit 1; fi
}

setup layout
mkdir "$opt/bat"
binary "$opt/bat/bat" 'bat 1.0'
ln -s ../opt/bat/bat "$bin/bat"
update $'y\n'
[[ $("$bin/bat" --version) == "bat 2.0.0" && $(readlink "$bin/bat") == ../opt/bat/bat ]]
update $'y\n'
[[ $(grep -c 'curl -fL' "$home/log") == 1 ]]
echo 'layout and idempotence OK'

setup external
binary "$commands/bat" 'bat 1.0'
update $'y\nn\n'
[[ -x "$commands/bat" && ! -e "$opt/bat" ]]
grep -Fq "$commands/bat" "$home/out"
update $'y\ny\n'
[[ ! -e "$commands/bat" && -L "$bin/bat" ]]
compgen -G "$commands/.bat.backup.*/bat" >/dev/null
echo 'external confirmation and backup OK'

setup symlink
binary "$home/original" 'bat 1.0'
ln -s "$home/original" "$bin/bat"
update $'y\ny\n'
[[ $("$home/original") == 'bat 1.0' && $("$bin/bat") == 'bat 2.0.0' ]]
echo 'symlink target preserved OK'

setup no-asset
binary "$bin/rg" 'ripgrep 14.0'
update $'y\ny\n'
grep -q 'rg: no matching prebuilt' "$home/out"
[[ -x "$bin/rg" && ! -e "$opt/rg" ]]
echo 'missing asset OK'

setup invalid
binary "$commands/bat" 'bat 1.0'
binary "$home/files/bat" 'bat 1.1'
tar czf "$home/bat.tar.gz" -C "$home/files" bat
update $'y\ny\n' 2
[[ -x "$commands/bat" && ! -e "$opt/bat" ]]
echo 'bad download preserved original OK'

setup rollback
binary "$bin/bat" 'bat 1.0'
echo '[[ $0 == *.update.* ]] || exit 1' >> "$home/files/bat"
tar czf "$home/bat.tar.gz" -C "$home/files" bat
update $'y\ny\n' 2
[[ $("$bin/bat") == 'bat 1.0' && ! -e "$opt/bat" ]]
grep -q 'Backup:' "$home/out"
echo 'rollback OK'

setup apt
binary "$commands/batcat" 'bat 1.0'
stub dpkg-query <<'EOF'
case "$1" in
-W) printf 'bat installed 1.0\ngit installed 1.0\nother installed 1.0\n' ;;
-S) case "$2" in */batcat) echo "bat: $2" ;; *) exit 1 ;; esac ;;
esac
EOF
stub apt-cache <<'EOF'
printf 'git:\n  Candidate: 2.0\nbat:\n  Candidate: 1.0\n'
EOF
stub dpkg <<'EOF'
[[ $2 != "$4" ]]
EOF
stub apt-get </dev/null
update $'y\ny\ny\n'
grep -q 'apt-get install --only-upgrade --no-remove git$' "$home/log"
[[ -x "$commands/batcat" && -L "$bin/bat" ]]
echo 'APT package upgrade and local fallback OK'

setup arch
binary "$commands/lazygit" 'lazygit 1.0'
stub pacman <<'EOF'
case "$1" in
-Q) printf 'git 1\nlazygit-bin 1\n' ;;
-Qmq) echo lazygit-bin ;;
-Qoq) case "$2" in */lazygit) echo lazygit-bin ;; *) exit 1 ;; esac ;;
-Qu) echo 'git 1 -> 2' ;;
esac
EOF
stub yay <<'EOF'
if [[ $1 == -Qua ]]; then echo 'lazygit-bin 1 -> 2'; fi
EOF
stub checkupdates <<'EOF'
echo 'git 1 -> 2'
EOF
update $'y\ny\n'
grep -q 'pacman -S --needed git$' "$home/log"
grep -q 'yay -S --needed --aur lazygit-bin$' "$home/log"
echo 'pacman and yay OK'

setup dnf
stub rpm <<'EOF'
if [[ $1 == -qa ]]; then printf 'gcc 1.0\nmake 1.0\nunrelated 1.0\n'; else exit 1; fi
EOF
stub dnf <<'EOF'
if [[ $1 == -q ]]; then
  for name in gcc make unrelated; do
    format=${!#}
    format=${format//'%{name}'/$name}
    printf '%b' "${format//'%{evr}'/2.0}"
    if [[ -e "$HOME/dnf4" ]]; then echo; fi
  done
fi
EOF
update $'y\n'
grep -q '^dnf upgrade gcc make$' "$home/log"
touch "$home/dnf4"
update $'y\n'
[[ $(grep -c '^dnf upgrade gcc make$' "$home/log") == 2 ]]
echo 'dnf4/5 selection OK'

setup brew
stub brew <<'EOF'
case "$1" in
  list) echo 'skim 1.0' ;;
  outdated) echo '{"formulae":[],"casks":[{"name":"skim","current_version":"2.0"}]}' ;;
esac
EOF
update $'y\n'
grep -q 'brew upgrade skim$' "$home/log"
echo 'brew cask OK'

setup conflict
binary "$bin/bat" 'bat 1.0'
mkdir -p "$opt/bat"
echo keep > "$opt/bat/file"
update $'y\ny\n' 2
[[ $(cat "$opt/bat/file") == keep && $("$bin/bat") == 'bat 1.0' ]]
echo 'unrelated directory preserved OK'

setup declined
binary "$commands/bat" 'bat 1.0'
stub pacman <<'EOF'
case "$1" in
-Q) echo 'bat 1.0' ;;
-Qoq) case "$2" in */bat) echo bat ;; *) exit 1 ;; esac ;;
-Qu) echo 'bat 1.0 -> 2.0' ;;
esac
EOF
stub checkupdates <<'EOF'
echo 'bat 1.0 -> 2.0'
EOF
update $'n\ny\ny\n'
if grep -Eq 'sharkdp/bat|pacman -S' "$home/log"; then exit 1; fi
echo 'declined package upgrade OK'

setup tmux
mkdir -p "$opt/tmux"
binary "$opt/tmux/tmux" 'tmux 3.8'
ln -s ../opt/tmux/tmux "$bin/tmux"
binary "$home/files/tmux" 'tmux 3.8a'
tar czf "$home/tmux.tar.gz" -C "$home/files" tmux
touch "$bin/tmux.bak"
update $'y\ny\n' 2
[[ $("$bin/tmux") == 'tmux 3.8' && -f "$bin/tmux.bak" ]]
mv "$bin/tmux.bak" "$home/old-backup"
update $'y\ny\n'
[[ $("$bin/tmux") == 'tmux 3.8a' && $("$opt/tmux/tmux.bak") == 'tmux 3.8' ]]
echo 'tmux lettered version and backup OK'

setup node
mkdir -p "$opt/node/bin" "$opt/node/lib/node_modules/demo" "$home/node/bin" "$home/node/lib/node_modules/npm"
binary "$opt/node/bin/node" v22.0.0
binary "$opt/node/lib/node_modules/demo/tool" demo
ln -s ../lib/node_modules/demo/tool "$opt/node/bin/demo"
ln -s ../opt/node/bin/node "$bin/node"
binary "$home/node/bin/node" v24.1.0
binary "$home/node/lib/node_modules/npm/npm-cli.js" 'npm 11.0.0'
ln -s ../lib/node_modules/npm/npm-cli.js "$home/node/bin/npm"
tar czf "$home/node.tar.gz" -C "$home" node
update $'y\n'
[[ $("$bin/node") == v24.1.0 && $("$bin/npm") == 'npm 11.0.0' && $("$opt/node/bin/demo") == demo ]]
echo 'Node.js checksum, npm and global commands OK'

setup newer
binary "$commands/bat" 'bat 3.0.0-dev+abc'
update $'y\ny\n'
grep -q 'bat 3.0.0-dev is up to date' "$home/out"
if grep -q 'curl -fL' "$home/log"; then exit 1; fi
echo 'newer prerelease retained OK'

setup continue
binary "$bin/bat" 'bat 1.0'
binary "$bin/tmux" 'tmux 3.7'
binary "$home/files/tmux" 'tmux 3.7'
tar czf "$home/tmux.tar.gz" -C "$home/files" tmux
update $'y\ny\ny\n' 2
[[ $("$bin/tmux") == 'tmux 3.7' && $("$bin/bat") == 'bat 2.0.0' ]]
grep -q 'Failed to update: tmux' "$home/out"
echo 'failure reported after remaining tools OK'

setup no-release
binary "$commands/bat" 'bat 1.0'
sed 's/echo 200/echo 404/g' "$commands/curl" > "$home/no-release"
cp "$home/no-release" "$commands/curl"
update $'y\ny\n'
grep -q 'bat: no matching prebuilt' "$home/out"
[[ -x "$commands/bat" && ! -e "$opt/bat" ]]
echo 'missing GitHub release OK'

function arch_fixture() {
  setup "$1"
  binary "$commands/bat" 'bat 1.0'
  binary "$commands/lazygit" 'lazygit 1.0'
  stub pacman <<'EOF'
case "$1" in
  -Q) printf 'bat 1\nlazygit-bin 1\nother 1\n' ;;
  -Qmq) echo lazygit-bin ;;
  -Qoq) case "$2" in */bat) echo bat ;; */lazygit) echo lazygit-bin ;; *) exit 1 ;; esac ;;
  -Qu) [[ ! -e "$HOME/pacman-error" ]] || exit 42; cat "$HOME/pending" ;;
esac
EOF
  stub checkupdates <<'EOF'
cat "$HOME/fresh"
EOF
  stub yay <<'EOF'
if [[ $1 == -Qua ]]; then
  [[ ! -e "$HOME/yay-error" ]] || exit 42
  echo 'lazygit-bin 1 -> 2'
fi
EOF
  echo 'bat 1 -> 2' > "$home/pending"
  cp "$home/pending" "$home/fresh"
}

for scenario in partial stale unknown; do
  arch_fixture "$scenario"
  case "$scenario" in
    partial) echo 'other 1 -> 2' >> "$home/pending"; cp "$home/pending" "$home/fresh" ;;
    stale) echo 'other 1 -> 2' >> "$home/fresh" ;;
    unknown) mv "$commands/checkupdates" "$home/off" ;;
  esac
  update $'y\ny\n'
  grep -q 'full system update' "$home/out"
  if grep -Eq 'pacman -S|sharkdp/bat' "$home/log"; then exit 1; fi
  echo "pacman $scenario guarded OK"
done

arch_fixture yay-failure
touch "$home/yay-error"
update $'y\n' 2
grep -q 'pacman -S --needed bat$' "$home/log"
grep -q 'Failed to update: yay$' "$home/out"
if grep -q 'jesseduffield/lazygit' "$home/log"; then exit 1; fi
echo 'yay failure isolated OK'

arch_fixture pacman-failure
touch "$home/pacman-error"
update $'y\n' 2
grep -q 'yay -S --needed --aur lazygit-bin$' "$home/log"
grep -q 'Failed to update: pacman$' "$home/out"
if grep -q 'sharkdp/bat' "$home/log"; then exit 1; fi
echo 'pacman failure isolated OK'

for scenario in architecture platform malformed network checksum; do
  setup "$scenario"
  binary "$bin/node" v22.0.0
  case "$scenario" in
    architecture) echo riscv64 > "$home/arch" ;;
    platform) printf '%064d  node-v24.1.0-linux-arm64.tar.gz\n' 1 > "$home/manifest" ;;
    malformed) echo 'not a manifest' > "$home/manifest" ;;
    network) touch "$home/manifest-error" ;;
    checksum)
      printf '%064d  node-v24.1.0-linux-x64.tar.gz\n' 1 > "$home/manifest"
      echo invalid > "$home/node.tar.gz" ;;
  esac
  if [[ $scenario == architecture || $scenario == platform ]]; then
    update $'y\ny\n'
    grep -q 'node: no matching prebuilt' "$home/out"
  else
    update $'y\ny\n' 2
    grep -q 'Failed to update: node' "$home/out"
  fi
  [[ $("$bin/node") == v22.0.0 ]]
  echo "node $scenario OK"
done

setup broken-version
binary "$bin/rg" 'not a version'
stub fd <<'EOF'
exit 1
EOF
binary "$bin/bat" 'bat 1.0'
update $'y\ny\n' 2
grep -q 'Failed to update: rg fd' "$home/out"
[[ -x "$bin/rg" && -x "$commands/fd" && $("$bin/bat") == 'bat 2.0.0' ]]
echo 'version failures reported independently OK'

for step in backup publish occupied; do
  setup "interrupt-$step"
  binary "$bin/bat" 'bat 1.0'
  echo "$step" > "$home/step"
  mv "$commands/mv" "$commands/real-mv"
  stub mv <<'EOF'
real-mv "$@" || exit 1
case "$(cat "$HOME/step"):$1" in
  backup:"$HOME/.local/bin/bat") kill -TERM "$PPID" ;;
  publish:*/.bat.update.*/opt/bat) kill -TERM "$PPID" ;;
  occupied:"$HOME/.local/bin/bat") echo keep > "$1"; kill -TERM "$PPID" ;;
esac
EOF
  update $'y\ny\n' 2
  if [[ $step == occupied ]]; then
    [[ $(cat "$bin/bat") == keep ]]
    grep -q 'restore manually' "$home/out"
    [[ $("$bin"/.bat.backup.*/bat) == 'bat 1.0' ]]
  else
    [[ $("$bin/bat") == 'bat 1.0' && ! -e "$opt/bat" ]]
  fi
  echo "interrupt $step OK"
done

# Single-instance rollback compares targets. Recreating an identical link is out of scope.
setup different-target
binary "$bin/bat" 'bat 1.0'
binary "$home/other" 'bat 1.5'
cat >> "$home/files/bat" <<'EOF'
if [[ $0 == "$HOME/.local/bin/bat" ]]; then
  ln -s "$HOME/other" "$HOME/replacement"
  mv "$HOME/replacement" "$0"
  exit 1
fi
EOF
tar czf "$home/bat.tar.gz" -C "$home/files" bat
update $'y\ny\n' 2
[[ -L "$bin/bat" && $(readlink "$bin/bat") == "$home/other" && $("$bin/bat") == 'bat 1.5' ]]
backup=("$bin"/.bat.backup.*/bat)
[[ $("${backup[0]}") == 'bat 1.0' ]]
grep -Fq "restore manually from ${backup[0]}" "$home/out"
echo 'rollback preserves link to different target OK'

setup interrupt-link
binary "$bin/bat" 'bat 1.0'
mv "$commands/stat" "$commands/unused-stat"
mv "$commands/ln" "$commands/real-ln"
stub ln <<'EOF'
real-ln "$@" || exit 1
if [[ ${!#} == "$HOME/.local/bin/" ]]; then
  echo linked > "$HOME/interrupted"
  kill -TERM "$PPID"
fi
EOF
update $'y\ny\n' 2
[[ -f "$home/interrupted" && ! -L "$bin/bat" && $("$bin/bat") == 'bat 1.0' && ! -e "$opt/bat" ]]
echo 'interrupt after link creation restores original without stat OK'

setup partial-links
mkdir -p "$opt/node/bin" "$home/node/bin"
binary "$opt/node/bin/node" v22.0.0
ln -s ../opt/node/bin/node "$bin/node"
binary "$home/node/bin/node" v24.1.0
binary "$home/node/bin/npm" 'npm 11.0.0'
binary "$home/node/bin/npx" 'npx 11.0.0'
tar czf "$home/node.tar.gz" -C "$home" node
mv "$commands/ln" "$commands/real-ln"
stub ln <<'EOF'
if [[ ${!#} == "$HOME/.local/bin/" && $2 == */npx ]]; then
  [[ -L "$HOME/.local/bin/npm" ]] || exit 1
  echo yes > "$HOME/second-link"
  exit 1
fi
exec real-ln "$@"
EOF
update $'y\n' 2
[[ $(cat "$home/second-link") == yes && ! -L "$bin/npm" && ! -L "$bin/npx" ]]
[[ -L "$bin/node" && $("$bin/node") == v22.0.0 ]]
echo 'partial link creation rolls back new entries and restores old directory OK'
