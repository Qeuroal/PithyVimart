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
  local utilities=(make bash mkdir dirname tr awk cat cp mv mktemp rm tar gzip chmod find ln jq)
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
  */node-v24.1.0-linux-x64.tar.gz)
    [[ ! -f "$HOME/download-error" ]] || exit 22
    cp "$HOME/node.tar.gz" "$4" ;;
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
  printf '%s' "$1" | env -i HOME="$home" PATH="$commands" "${@:3}" make update_deps > "$home/out" 2>&1 || result=$?
  if [[ $result != "${2:-0}" ]]; then cat "$home/out" "$home/log"; exit 1; fi
}

function check_no_backup() (
  shopt -s nullglob
  local leftovers=("$1/.$2."{backup,rollback,update}.*)
  [[ ${#leftovers[@]} == 0 ]]
)

setup layout
mkdir "$opt/bat"
binary "$opt/bat/bat" 'bat 1.0'
ln -s ../opt/bat/bat "$bin/bat"
echo inside > "$opt/bat/bat.bak"
echo outside > "$opt/bat.bak"
echo 'echo "$*" >> "$HOME/bat-checks"' >> "$home/files/bat"
tar czf "$home/bat.tar.gz" -C "$home/files" bat
update $'n\n'
[[ $(cat "$opt/bat/bat.bak") == inside && $("$bin/bat") == 'bat 1.0' ]]
update $'\n'
# Check the new release once in staging and once after installation.
[[ $(cat "$home/bat-checks") == $'--version\n--version' ]]
[[ $("$bin/bat" --version) == "bat 2.0.0" && $(readlink "$bin/bat") == ../opt/bat/bat ]]
grep -Fq 'including .bak files' "$home/out"
grep -Fq '[Y/n]' "$home/out"
[[ ! -e "$opt/bat/bat.bak" && $(cat "$opt/bat.bak") == outside ]]
check_no_backup "$opt" bat
update $'y\n'
[[ $(grep -c 'curl -fL' "$home/log") == 1 ]]
echo 'layout and idempotence OK'

setup external
binary "$commands/bat" 'bat 1.0'
update $'y\nn\n'
[[ -x "$commands/bat" && ! -e "$opt/bat" ]]
grep -Fq "$commands/bat" "$home/out"
update $'\n\n'
[[ ! -e "$commands/bat" && -L "$bin/bat" ]]
check_no_backup "$commands" bat
echo 'external confirmation and cleanup OK'

setup symlink
binary "$home/original" 'bat 1.0'
ln -s "$home/original" "$bin/bat"
update ''
update $'n\n'
[[ $(readlink "$bin/bat") == "$home/original" && ! -e "$opt/bat" ]]
update $'\n'
[[ $("$home/original") == 'bat 1.0' && $("$bin/bat") == 'bat 2.0.0' ]]
[[ $(grep -Fc '[Y/n]' "$home/out") == 1 ]]
check_no_backup "$bin" bat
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

setup failed-download
mkdir "$opt/bat"
binary "$opt/bat/bat" 'bat 1.0'
ln -s ../opt/bat/bat "$bin/bat"
echo inside > "$opt/bat/bat.bak"
mv "$home/bat.tar.gz" "$home/unavailable"
update $'\n' 2
[[ $("$bin/bat") == 'bat 1.0' && $(cat "$opt/bat/bat.bak") == inside ]]
check_no_backup "$opt" bat
echo 'failed download keeps old directory OK'

setup failed-verification
binary "$bin/bat" 'bat 1.0'
echo '[[ $0 == *.update.* ]] || exit 1' >> "$home/files/bat"
tar czf "$home/bat.tar.gz" -C "$home/files" bat
update $'y\ny\n' 2
[[ -L "$bin/bat" && -f "$opt/bat/bat" ]]
grep -Fq 'Reinstall if needed' "$home/out"
grep -Fq 'Failed to update: bat' "$home/out"
check_no_backup "$bin" bat
check_no_backup "$opt" bat
echo 'post-install failure reported without rollback OK'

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
update $'\n' 2
[[ -L "$bin/bat" && $(readlink "$bin/bat") == "$home/other" && $("$bin/bat") == 'bat 1.5' ]]
check_no_backup "$bin" bat
echo 'post-install failure leaves unrelated link intact OK'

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
update $'y\n\ny\n'
grep -Fq 'Upgrade with apt-get: git? [Y/n]' "$home/out"
grep -q 'apt-get install --only-upgrade --no-remove git$' "$home/log"
[[ -x "$commands/batcat" && -L "$bin/bat" ]]
echo 'APT package upgrade and local fallback OK'

for scenario in old missing compatible local; do
  setup "apt-tmux-$scenario"
  binary "$commands/tmux" 'tmux 3.2a'
  binary "$home/files/tmux" 'tmux 3.8a'
  tar czf "$home/tmux.tar.gz" -C "$home/files" tmux
  case "$scenario" in
    missing) echo '(none)' > "$home/candidate" ;;
    compatible) echo '1:3.8a-1' > "$home/candidate" ;;
    local) echo '3.2a-4ubuntu0.4' > "$home/candidate"; binary "$bin/tmux" 'tmux 3.8a' ;;
    old) echo '1:3.2a-4ubuntu0.4' > "$home/candidate" ;;
  esac
  stub dpkg-query <<'EOF'
case "$1" in
  -W) echo 'tmux installed 3.2a-4ubuntu0.2' ;;
  -S) [[ $2 == "$HOME/commands/tmux" ]] || exit 1; echo "tmux: $2" ;;
esac
EOF
  stub apt-cache <<'EOF'
printf 'tmux:\n  Candidate: %s\n' "$(cat "$HOME/candidate")"
EOF
  stub dpkg <<'EOF'
case "$3" in
  ge) [[ $2 == 3.8a-1 && $4 == 3.8 ]] ;;
  gt) exit 0 ;;
esac
EOF
  stub apt-get <<'EOF'
[[ $1 == install ]] || exit 1
printf '#!/bin/bash\necho tmux 3.8a\n' > "$HOME/commands/tmux"
EOF
  if [[ $scenario == compatible ]]; then
    update $'\ny\n'
    grep -Fq 'apt-get install --only-upgrade --no-remove tmux' "$home/log"
    [[ ! -e "$bin/tmux" && $("$commands/tmux") == 'tmux 3.8a' ]]
  else
    update $'\n\n'
    if grep -Eq '^apt-get ' "$home/log" || grep -Fq 'Upgrade with apt-get' "$home/out"; then exit 1; fi
    [[ $("$commands/tmux") == 'tmux 3.2a' && $("$bin/tmux") == 'tmux 3.8a' ]]
    if [[ $scenario == local ]]; then
      if grep -q 'curl -fL' "$home/log"; then exit 1; fi
    else
      [[ -L "$bin/tmux" ]]
      grep -Fq 'tmux/tmux-builds/releases/latest' "$home/log"
    fi
  fi
  grep -Fq 'Refresh APT package lists before checking? [y/N]' "$home/out"
  echo "APT tmux $scenario OK"
done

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
update $'n\n'
[[ $("$bin/tmux") == 'tmux 3.8' ]]
update $'\n'
[[ $("$bin/tmux") == 'tmux 3.8a' && ! -e "$opt/tmux/tmux.bak" && ! -e "$bin/tmux.bak" ]]
[[ $(grep -Fc '[Y/n]' "$home/out") == 1 ]]
binary "$opt/tmux/tmux" 'tmux 3.8'
echo old > "$bin/tmux.bak"
echo older > "$opt/tmux/tmux.bak"
update $'\n'
[[ $("$bin/tmux") == 'tmux 3.8a' && $(cat "$bin/tmux.bak") == old && $(cat "$opt/tmux/tmux.bak") == older ]]
echo 'tmux lettered version and legacy backups preserved OK'

setup tmux-replace-failure
mkdir "$opt/tmux"
binary "$opt/tmux/tmux" 'tmux 3.7'
ln -s ../opt/tmux/tmux "$bin/tmux"
echo keep > "$opt/tmux/tmux.bak"
binary "$home/files/tmux" 'tmux 3.8a'
tar czf "$home/tmux.tar.gz" -C "$home/files" tmux
mv "$commands/mv" "$commands/real-mv"
stub mv <<'EOF'
if [[ $PWD == "$HOME/.local/opt/tmux" ]]; then
  echo failed > "$HOME/replace-failed"
  exit 1
fi
exec real-mv "$@"
EOF
update $'\n' 2
[[ -f "$home/replace-failed" && -L "$bin/tmux" && $("$bin/tmux") == 'tmux 3.7' ]]
[[ $(cat "$opt/tmux/tmux.bak") == keep && ! -e "$bin/tmux.bak" ]]
echo 'tmux failed replacement preserves previous executable and backup OK'

setup enhance-tmux
binary "$bin/tmux" 'tmux 3.7'
binary "$home/files/tmux" 'tmux 3.8a'
tar czf "$home/tmux.tar.gz" -C "$home/files" tmux
for name in yazi dust lazygit eza bat zoxide starship delta uv git; do binary "$commands/$name" mock; done
printf 'y\n\nn\n' | env -i HOME="$home" PATH="$commands" make enhance LOCAL=1 > "$home/out" 2>&1 && exit 1
[[ $("$bin/tmux") == 'tmux 3.7' && ! -e "$opt/tmux" ]]
printf 'y\n\n\n' | env -i HOME="$home" PATH="$commands" make enhance LOCAL=1 > "$home/out" 2>&1
grep -Fq 'without keeping a backup? [Y/n]' "$home/out"
[[ -L "$bin/tmux" && $("$bin/tmux") == 'tmux 3.8a' && ! -e "$opt/tmux/tmux.bak" && ! -e "$bin/tmux.bak" ]]
echo 'enhance tmux default replacement without backup OK'

setup enhance-broken
for name in yazi dust lazygit eza zoxide starship delta uv git; do binary "$commands/$name" mock; done
binary "$commands/tmux" 'tmux 3.8a'
mkdir "$home/Downloads"
echo 'exit 2' >> "$home/files/bat"
tar czf "$home/Downloads/bat.tar.gz" -C "$home/files" bat
printf 'y\nn\n\n' | env -i HOME="$home" PATH="$commands" make enhance LOCAL=1 > "$home/out" 2>&1 && exit 1
grep -Fq 'Cannot run bat --version' "$home/out"
[[ ! -e "$opt/bat" && ! -L "$bin/bat" ]]
echo 'enhance rejects a non-working executable before installation OK'

setup node
mkdir -p "$opt/node/bin" "$opt/node/lib/node_modules/demo" "$home/node/bin" "$home/node/lib/node_modules/npm"
mkdir -p "$opt/node/lib/node_modules/@scope/pkg"
mkdir -p "$opt/dev/demo" "$opt/dev/scoped"
binary "$opt/dev/demo/tool" linked
binary "$opt/dev/scoped/tool" linked-scoped
ln -s ../../../dev/demo "$opt/node/lib/node_modules/dev"
ln -s ../../../../dev/scoped "$opt/node/lib/node_modules/@scope/dev"
ln -s ../lib/node_modules/dev/tool "$opt/node/bin/dev"
ln -s ../lib/node_modules/@scope/dev/tool "$opt/node/bin/dev-scoped"
[[ $("$opt/node/bin/dev") == linked && $("$opt/node/bin/dev-scoped") == linked-scoped ]]
binary "$opt/node/bin/node" v22.0.0
binary "$opt/node/lib/node_modules/demo/tool" demo
binary "$opt/node/lib/node_modules/@scope/pkg/tool" scoped
binary "$opt/node/bin/node.old" obsolete
ln -s ../../bin "$opt/node/lib/node_modules/obsolete"
ln -s ../lib/node_modules/obsolete/node.old "$opt/node/bin/obsolete"
echo notes > "$opt/node/bin/notes.txt"
echo old > "$opt/node/bin/node.bak"
ln -s ../lib/node_modules/demo/tool "$opt/node/bin/demo"
ln -s "$opt/node/lib/node_modules/@scope/pkg/tool" "$opt/node/bin/scoped"
ln -s ../lib/node_modules/demo/tool "$opt/node/bin/npm"
ln -s ../lib/node_modules/demo/missing "$opt/node/bin/broken"
ln -s node "$opt/node/bin/alias"
ln -s ../lib/node_modules/../../bin/node "$opt/node/bin/escape"
ln -s ../opt/node/bin/node "$bin/node"
binary "$home/node/bin/node" v24.1.0
binary "$home/node/lib/node_modules/npm/npm-cli.js" 'npm 11.0.0'
ln -s ../lib/node_modules/npm/npm-cli.js "$home/node/bin/npm"
tar czf "$home/node.tar.gz" -C "$home" node
update $'n\n'
[[ $("$bin/node") == v22.0.0 && $("$opt/node/bin/node.old") == obsolete && $(cat "$opt/node/bin/notes.txt") == notes ]]
touch "$home/download-error"
update $'y\n' 2
grep -Fq '/node-v24.1.0-linux-x64.tar.gz' "$home/log"
[[ $("$bin/node") == v22.0.0 && $("$opt/node/bin/demo") == demo && $(cat "$opt/node/bin/notes.txt") == notes ]]
mv "$home/download-error" "$home/download-restored"
echo 'Node.js cancellation and download failure preserve old files OK'
update $'y\n'
[[ $("$bin/node") == v24.1.0 && $("$bin/npm") == 'npm 11.0.0' && $("$opt/node/bin/demo") == demo ]]
[[ -L "$opt/node/bin/demo" && -L "$opt/node/bin/scoped" && $("$opt/node/bin/scoped") == scoped ]]
[[ $(readlink "$opt/node/bin/scoped") == ../lib/node_modules/@scope/pkg/tool ]]
[[ $(readlink "$opt/node/lib/node_modules/dev") == ../../../dev/demo ]]
[[ $(readlink "$opt/node/lib/node_modules/@scope/dev") == ../../../../dev/scoped ]]
[[ "$opt/node/bin/dev" -ef "$opt/dev/demo/tool" && "$opt/node/bin/dev-scoped" -ef "$opt/dev/scoped/tool" ]]
[[ $("$opt/node/bin/dev") == linked && $("$opt/node/bin/dev-scoped") == linked-scoped ]]
echo 'relative npm link packages and scoped commands OK'
for name in node.bak node.old notes.txt broken alias escape obsolete; do
  [[ ! -e "$opt/node/bin/$name" && ! -L "$opt/node/bin/$name" ]]
done
echo 'Node.js checksum, npm and global commands OK'

for scenario in direct alias custom bin; do
  setup "nvm-$scenario"
  root="$home/.nvm"
  if [[ $scenario == custom || $scenario == bin ]]; then root="$home/node-manager"; fi
  nvm_bin="$root/versions/node/v22.0.0/bin"
  mkdir -p "$nvm_bin" "$home/node/bin"
  binary "$nvm_bin/node" v22.0.0
  binary "$home/node/bin/node" v24.1.0
  binary "$home/node/bin/npm" 'npm 11.0.0'
  tar czf "$home/node.tar.gz" -C "$home" node
  ln -s "${nvm_bin%/bin}" "$home/node-current"
  extra=()
  case $scenario in
    direct) commands="$nvm_bin:$commands" ;;
    custom) ln -s "$root" "$home/custom"; extra=("NVM_DIR=$home/custom") ;;
    bin) extra=("NVM_BIN=$nvm_bin") ;;
  esac
  if [[ $scenario != direct ]]; then commands="$home/node-current/bin:$commands"; fi
  update $'\n\n' 0 "${extra[@]}"
  [[ $("$nvm_bin/node") == v22.0.0 && $("$bin/node") == v24.1.0 ]]
  grep -Fq 'Keeping the NVM installation' "$home/out"
  echo "NVM $scenario executable preserved OK"
done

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

for step in before-delete after-delete publish link; do
  setup "interrupt-$step"
  binary "$bin/bat" 'bat 1.0'
  echo "$step" > "$home/step"
  mv "$commands/mv" "$commands/real-mv"
  stub mv <<'EOF'
real-mv "$@" || exit 1
if [[ $1 == */.bat.update.*/opt/bat && $(cat "$HOME/step") == publish ]]; then
  kill -TERM "$PPID"
fi
EOF
  mv "$commands/unlink" "$commands/real-unlink"
  stub unlink <<'EOF'
if [[ $(cat "$HOME/step") == before-delete ]]; then kill -TERM "$PPID"; exit 1; fi
real-unlink "$@" || exit 1
if [[ $(cat "$HOME/step") == after-delete ]]; then kill -TERM "$PPID"; fi
EOF
  mv "$commands/ln" "$commands/real-ln"
  stub ln <<'EOF'
real-ln "$@" || exit 1
if [[ ${!#} == "$HOME/.local/bin/" && $(cat "$HOME/step") == link ]]; then kill -TERM "$PPID"; fi
EOF
  update $'\n' 2
  case $step in
    before-delete) [[ $("$bin/bat") == 'bat 1.0' && ! -e "$opt/bat" ]] ;;
    after-delete) [[ ! -e "$bin/bat" && ! -e "$opt/bat" ]] ;;
    publish) [[ ! -e "$bin/bat" && $("$opt/bat/bat") == 'bat 2.0.0' ]] ;;
    link) [[ -L "$bin/bat" && $("$bin/bat") == 'bat 2.0.0' ]] ;;
  esac
  check_no_backup "$bin" bat
  check_no_backup "$opt" bat
  echo "interrupt $step without rollback OK"
done

setup nested-bin
mkdir -p "$opt/bat/bin"
binary "$opt/bat/bat" 'bat 1.0'
mv "$bin" "$home/empty"
ln -s "$opt/bat/bin" "$bin"
ln -s ../bat "$bin/bat"
echo keep > "$bin/other"
update $'\n' 2
[[ $("$bin/bat") == 'bat 1.0' && $(cat "$bin/other") == keep ]]
echo 'refuse removing directory containing bin OK'

setup partial-links
mkdir -p "$opt/node/bin" "$home/node/bin"
binary "$opt/node/bin/node" v22.0.0
ln -s ../opt/node/bin/node "$bin/node"
binary "$home/node/bin/node" v24.1.0
binary "$home/node/bin/npm" 'npm 11.0.0'
binary "$home/node/bin/npx" 'npx 11.0.0'
tar czf "$home/node.tar.gz" -C "$home" node
binary "$bin/npx" unrelated
update $'\n' 2
[[ $("$bin/npx") == unrelated && $("$bin/node") == v22.0.0 && ! -e "$bin/npm" ]]
grep -Fq "Unrelated command already exists: $bin/npx" "$home/out"
mv "$bin/npx" "$home/unrelated"
echo 'companion command conflict detected before removal OK'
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
[[ $(cat "$home/second-link") == yes && -L "$bin/npm" && ! -L "$bin/npx" ]]
[[ -L "$bin/node" && $("$bin/node") == v24.1.0 && $("$bin/npm") == 'npm 11.0.0' ]]
grep -Fq 'Reinstall if needed' "$home/out"
check_no_backup "$opt" node
echo 'partial link failure reported without restoring old version OK'
