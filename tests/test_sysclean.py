"""sysclean 的隔离回归测试. 仅处理临时 HOME 和替身命令."""

import contextlib
import io
import os
from pathlib import Path
import pty
import runpy
import subprocess
import tempfile
import unittest
from unittest import mock


DOTFILES = Path(__file__).resolve().parents[1] / "assets/dotfiles"
TOOL = DOTFILES / "bin/sysclean"


class SyscleanTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="sysclean test ")
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.bin = self.home / "bin"
        self.bin.mkdir()
        self.log = self.home / "calls"
        self.cache = self.home / ".cache"
        self.yay = self.cache / "yay/demo"
        self.yay.mkdir(parents=True)
        (self.home / ".npm/_cacache").mkdir(parents=True)
        (self.cache / "pip").mkdir()
        (self.cache / "go-build").mkdir()
        self.env = {"PATH": str(self.bin), "HOME": str(self.home), "LC_ALL": "C.UTF-8", "TERM": "dumb"}
        self.env["TMPDIR"] = str(self.home)
        (self.bin / "du").symlink_to("/usr/bin/du")
        for name in ("pip", "npm", "go"):
            self.stub(name, 'printf "%s %s\\n" "$0" "$*" >> "$HOME/calls"')
        self.stub("pacman", """
case "$1" in
  -Q) echo "demo 12-1" ;;
  -Qp) /usr/bin/cat "$2" ;;
  -Qdtq) echo fixture-orphan ;;
  *) exit 2 ;;
esac""")
        self.stub("vercmp", 'echo "$(( ${1%-*} - ${2%-*} ))"')

    def stub(self, name, body):
        command = self.bin / name
        command.write_text("#!/bin/sh\nset -eu\n" + body + "\n")
        command.chmod(0o700)

    def package(self, version, name="demo"):
        path = self.yay / f"{name}-{version}-1-any.pkg.tar.zst"
        path.write_text(f"{name} {version}-1\n")
        return path

    def invoke(self, *args, keys=None, code=0, shell=None):
        cmd = [TOOL, *args]
        if shell:
            script = 'PITHY_DOTFILES_PATH="$1"; shift; source "$PITHY_DOTFILES_PATH/utils/setup"; sysclean "$@"'
            cmd = [shell, "-f", "-c", script, shell, DOTFILES, *args]
        opts = dict(cwd=self.home, env=self.env, stderr=subprocess.STDOUT)
        if keys is None:
            result = subprocess.run(cmd, input=b"yes\n", stdout=subprocess.PIPE, timeout=10, **opts)
            output = result.stdout.decode()
        else:
            master, slave = pty.openpty()
            try:
                with subprocess.Popen(cmd, stdin=slave, stdout=slave, **opts) as result:
                    try:
                        os.write(master, keys.encode())
                        result.wait(timeout=10)
                        output = os.read(master, 8192).decode()
                    finally:
                        if result.poll() is None:
                            result.kill()
            finally:
                os.close(slave)
                os.close(master)
        self.assertEqual(result.returncode, code, output)
        return output

    def test_shell_entry_points(self):
        for shell in ("/usr/bin/bash", "/usr/bin/zsh"):
            with self.subTest(shell=shell):
                self.assertIn("--large", self.invoke("--help", shell=shell))
                self.assertIn("pip cache purge", self.invoke("--dry-run", "pip", shell=shell))
        self.assertFalse(self.log.exists())

    def test_list_has_only_read_only_checks(self):
        self.stub("journalctl", 'test "$*" = "--disk-usage" && echo dummy-log')
        self.stub("mhwd-kernel", 'test "$*" = "-li" && echo dummy-kernel')
        with mock.patch.dict(os.environ, self.env, clear=True):
            app = runpy.run_path(str(TOOL))
            output = io.StringIO()
            with mock.patch.dict(app["main"].__globals__, usage=lambda path: "mock"):
                with mock.patch("sys.argv", ["sysclean", "--list"]), contextlib.redirect_stdout(output):
                    self.assertEqual(app["main"](), 0)
            self.assertIn("fixture-orphan", output.getvalue())
            self.assertIn("dummy-log", output.getvalue())
            self.assertIn("dummy-kernel", output.getvalue())
            self.assertIn("Timeshift", output.getvalue())
            self.assertFalse(self.log.exists())

    def run_overview(self, mixed=False):
        """隔离系统路径, 混选时保留真实的确认和清理流程, 仅使用替身命令."""
        output = io.StringIO()
        argv = ["sysclean"] if mixed else ["sysclean", "--list"]
        with contextlib.ExitStack() as stack:
            stack.enter_context(mock.patch.dict(os.environ, self.env, clear=True))
            stack.enter_context(mock.patch("sys.argv", argv))
            stack.enter_context(contextlib.redirect_stdout(output))
            app = runpy.run_path(str(TOOL))
            stack.enter_context(mock.patch.dict(app["main"].__globals__, usage=lambda path: "mock"))
            if mixed:
                stack.enter_context(mock.patch("sys.stdin.isatty", return_value=True))
                stack.enter_context(mock.patch.object(output, "isatty", return_value=True))
                stack.enter_context(mock.patch("builtins.input", side_effect=["list pip", "y"]))
            status = app["main"]()
        return status, output.getvalue()

    def test_missing_queries_and_empty_orphan_list_are_successful(self):
        for code in (0, 1):
            self.stub("pacman", f"exit {code}")
            status, text = self.run_overview()
            self.assertEqual(status, 0)
            self.assertRegex(text, r"孤立包\s+无")
        (self.bin / "pacman").unlink()
        status, text = self.run_overview()
        self.assertEqual(status, 0)
        self.assertNotIn("孤立包", text)

    def test_broken_pacman_does_not_skip_selected_cleanup(self):
        # 有执行位, 但解释器不存在. which 成功后启动仍会失败.
        (self.bin / "pacman").write_text("#!/dev/null/missing\n")
        for mixed in (False, True):
            status, text = self.run_overview(mixed)
            self.assertEqual(status, 1)
            self.assertRegex(text, r"孤立包\s+未知")
        self.assertIn("pip cache purge", self.log.read_text())
        self.assertIn(":: 清理完成", text)

    def test_query_failures_propagate_without_skipping_later_queries(self):
        for tool in ("journalctl", "mhwd-kernel"):
            with self.subTest(tool=tool):
                self.stub(tool, "exit 7")
                status, text = self.run_overview()
                self.assertEqual(status, 1)
                self.assertIn(tool, text)
                self.assertIn("fixture-orphan", text)
                (self.bin / tool).unlink()
        self.stub("pacman", "echo db-error >&2; exit 1")
        status, text = self.run_overview()
        self.assertEqual(status, 1)
        self.assertIn("db-error", text)

    def test_overview_columns_and_wrapping(self):
        self.stub("journalctl", 'echo "Archived and active journals take up 80M in the file system."')
        self.stub("mhwd-kernel", 'echo "Currently running: linux73\nInstalled kernels:\n   * linux73\n   * linux66"')
        self.stub("pacman", "echo 'gnome-common gobject-introspection google-glog hdparm lua54 python-pytz qpdf'")

        def footprint(path):
            return "未知" if path == Path("/tmp") else "6.13 GiB"

        with mock.patch.dict(os.environ, self.env, clear=True):
            app = runpy.run_path(str(TOOL))
            cells = app["cells"]
            self.assertEqual(cells("临时目录"), 8)
            self.assertEqual(cells("e\u0301"), 1)
            for width in (40, 60, 80, 110):
                output = io.StringIO()
                os.environ["COLUMNS"] = str(width)
                with mock.patch.dict(app["overview"].__globals__, usage=footprint), contextlib.redirect_stdout(output):
                    app["overview"]()
                text = output.getvalue()
                self.assertNotIn("Currently running", text)
                self.assertIn("linux73  linux66", text)
                self.assertIn("80 MiB", text)
                self.assertIn("~/.cache/yay", text)
                self.assertNotIn(str(self.home), text)
                self.assertIn("gobject-introspection", text)
                lines = text.splitlines()
                self.assertTrue(all(cells(line) <= width for line in lines), (width, text))
                if width >= 80:
                    for name, path in [("Chrome", "~/.cache"), ("临时目录", "/tmp"), ("回收站", "~/.local")]:
                        row = next(line for line in lines if line.strip().startswith(name))
                        self.assertEqual(cells(row[:row.index(path)]), 28)
                if width == 80:
                    self.assertRegex(text, r"孤立包 .*\n {16}\S")

    def test_no_writes_in_preview_or_pipe(self):
        old = self.package(2)
        previous = self.package(10)
        output = self.invoke("--dry-run")
        self.assertIn(old.name, output)
        self.assertNotIn("[y/N]", output)
        self.assertNotIn("[Y/n]", output)
        self.assertNotIn(":: 清理完成", output)
        self.assertNotIn(previous.name, output)
        self.assertTrue(old.exists())
        self.invoke("pip", code=2)
        self.invoke("pip", "bad", keys="yes\n", code=2)
        self.assertFalse(self.log.exists())

    def test_previous_current_newer_and_unknown_packages_survive(self):
        old = self.package(2)
        kept = [self.package(i) for i in (10, 12, 13)] + [self.package(2, "uninstalled")]
        source = self.yay / "original.deb"
        source.write_text("untouched")
        link = self.yay / "demo-1-1-any.pkg.tar.zst"
        link.symlink_to(source)
        output = self.invoke("yay", keys="yes\n")
        self.assertIn(":: 清理完成", output)
        self.assertNotIn("分区可用空间变化", output)
        self.assertFalse(old.exists())
        self.assertTrue(all(p.exists() for p in kept))
        self.assertTrue(link.is_symlink())
        self.assertEqual(source.read_text(), "untouched")

    def test_changed_snapshot_is_rejected(self):
        old = self.package(2)
        self.package(10)
        with mock.patch.dict(os.environ, self.env, clear=True):
            app = runpy.run_path(str(TOOL))
            target = app["TARGETS"]["yay"]
            confirmed = app["old_packages"](target.path)
            old.write_text("demo 2-1\n\n")
            with self.assertRaises(ValueError):
                app["clean"]("yay", target, confirmed)
        self.assertTrue(old.exists())

    def test_cancel_and_confirm(self):
        self.invoke("pip", keys="n\n")
        self.assertFalse(self.log.exists())
        self.invoke("pip", "pip", keys="yes\n")
        expected = f"{self.bin}/pip cache purge --cache-dir {self.cache}/pip"
        self.assertEqual(self.log.read_text().splitlines(), [expected])

    def test_eof_aborts_cleanup(self):
        self.invoke("pip", keys="\x04", code=1)
        self.assertFalse(self.log.exists())

    def test_compact_prompt_defaults_to_confirm(self):
        for keys in ("n\n", "invalid\n"):
            output = self.invoke("npm", keys=keys)
            self.assertIn("npm 缓存目录: ~/.npm/_cacache", output)
            self.assertIn(":: 校验 npm 缓存并回收无用条目? [Y/n] ", output)
            self.assertNotIn("已完成", output)
            self.assertNotIn(":: 清理完成", output)
            self.assertNotIn("--logs-max", output)
            self.assertFalse(self.log.exists())
        self.invoke("npm", "pip", keys="\nY\n")
        self.assertEqual(len(self.log.read_text().splitlines()), 2)

    def test_directory_summary_uses_unrounded_bytes_per_target(self):
        with mock.patch.dict(os.environ, self.env, clear=True):
            app = runpy.run_path(str(TOOL))
            before = 5798191104 + 789012480
            readings = mock.Mock(side_effect=[before, 5798191104, 1000, 1000, 0, 1024])
            output = io.StringIO()
            with mock.patch.dict(app["process"].__globals__, measure=readings):
                with mock.patch("builtins.input", return_value="y"), contextlib.redirect_stdout(output):
                    self.assertEqual(app["process"](["pip", "npm", "go"], False), 0)
            summary = output.getvalue().split(":: 清理完成")[-1]
            self.assertRegex(summary, r"pip +6\.13 GiB → +5\.40 GiB +减少 752\.46 MiB")
            self.assertRegex(summary, r"npm .*无变化")
            self.assertRegex(summary, r"go .*增加 1\.00 KiB")
            self.assertEqual(readings.call_count, 6)

    def test_missing_measurement_is_not_zero(self):
        (self.bin / "du").unlink()
        self.stub("du", "exit 1")
        output = self.invoke("npm", keys="y\n")
        self.assertIn("变化未知", output)
        self.assertNotIn("0.00 B", output)

    def test_npx_links_are_outside_the_npm_cache(self):
        (self.home / ".npm/_npx").symlink_to(self.home)
        self.invoke("npm", keys="yes\n")
        self.assertIn(f"npm cache verify --cache {self.home}/.npm", self.log.read_text())
        (self.home / ".npm/_cacache/link").symlink_to(self.home)
        self.invoke("npm", keys="yes\n", code=1)
        self.assertEqual(len(self.log.read_text().splitlines()), 1)

    def test_npm_uses_disposable_logs_even_on_failure(self):
        default = self.home / ".npm/_logs"
        custom = self.home / "other logs"
        filename = "2026-12-29T09_10_00_000Z-debug-0.log"
        for folder in (default, custom):
            folder.mkdir()
            (folder / filename).write_text("keep")
        self.stub("npm", """
logs=${npm_config_logs_dir:-"$HOME/.npm/_logs"}
while [ "$#" -gt 0 ]; do
  if [ "$1" = --logs-dir ]; then shift; logs=$1; fi
  shift
done
case "$logs" in "$HOME"/*) ;; *) exit 99 ;; esac
test -d "$logs"
printf '%s' "$logs" > "$HOME/calls"
for file in "$logs"/*-debug-0.log; do
  if [ -f "$file" ]; then /usr/bin/unlink "$file"; fi
done
echo new > "$logs/new.log"
exit "$NPM_RESULT"
""")
        for configured in (False, True):
            if configured:
                self.env["npm_config_logs_dir"] = str(custom)
            for code in (0, 1):
                with self.subTest(custom=configured, code=code):
                    self.env["NPM_RESULT"] = str(code)
                    self.invoke("npm", keys="y\n", code=code)
                    logs = Path(self.log.read_text())
                    self.assertEqual(logs.parent, self.home)
                    self.assertFalse(logs.exists())
                    for folder in (default, custom):
                        self.assertEqual(list(folder.iterdir()), [folder / filename])
                        self.assertEqual((folder / filename).read_text(), "keep")

    def test_npm_preview_and_cancel_do_not_create_logs(self):
        with mock.patch.dict(os.environ, self.env, clear=True):
            app = runpy.run_path(str(TOOL))
            output = io.StringIO()
            with mock.patch("tempfile.TemporaryDirectory") as temporary, contextlib.redirect_stdout(output):
                self.assertEqual(app["process"](["npm"], True), 0)
                with mock.patch("builtins.input", return_value="n"):
                    self.assertEqual(app["process"](["npm"], False), 0)
                temporary.assert_not_called()
            self.assertIn("--logs-dir", output.getvalue())
            self.assertFalse(self.log.exists())

    def test_missing_tool_and_missing_cache_are_different(self):
        (self.bin / "pip").unlink()
        self.assertIn("缺少命令", self.invoke("--dry-run", "pip", code=1))
        (self.cache / "pip").rmdir()
        self.assertIn("无缓存目录", self.invoke("--dry-run", "pip"))

    def test_symlinked_parent_is_rejected(self):
        self.env["XDG_CACHE_HOME"] = str(self.home / "link")
        (self.home / "link").symlink_to(self.cache)
        self.invoke("pip", keys="yes\n", code=1)
        self.assertFalse(self.log.exists())

    def test_link_is_rejected(self):
        (self.cache / "pip/http-v2").symlink_to(self.home)
        self.invoke("pip", keys="yes\n", code=1)
        self.assertFalse(self.log.exists())

    def test_failure_does_not_mask_other_results(self):
        self.stub("pip", "exit 7")
        output = self.invoke("pip", "npm", keys="yes\nyes\n", code=1)
        self.assertIn("npm cache verify", self.log.read_text())
        self.assertIn("失败: pip", output)
        self.assertRegex(output, r":: 清理完成\s+npm +")

    def test_fzf_and_text_fallback(self):
        self.env["FZF_DEFAULT_OPTS"] = "--select-1"
        self.stub("fzf", 'test -z "${FZF_DEFAULT_OPTS:-}" || exit 2\n/usr/bin/grep "^go "')
        self.invoke(keys="yes\n")
        self.assertIn("go clean -cache", self.log.read_text())
        self.stub("fzf", "exit 130")
        self.invoke(keys="yes\n")
        (self.bin / "fzf").unlink()
        self.invoke(keys="pip\nyes\n")
        self.assertEqual(len(self.log.read_text().splitlines()), 2)

    def test_large_file_is_never_removed(self):
        sample = self.home / "-file with spaces"
        sample.write_text("test")
        self.assertIn(sample.name, self.invoke("--large"))
        self.assertTrue(sample.is_file())

    def test_incomplete_scans_keep_readable_results(self):
        scan = self.home / "scan"
        scan.mkdir()
        (scan / "readable").write_text("keep")
        (scan / "good-dir").mkdir()
        blocked = scan / "blocked"
        blocked.mkdir()
        scandir = os.scandir
        lstat = Path.lstat

        def deny_scan(path):
            if Path(path) == blocked:
                raise PermissionError(str(blocked))
            return scandir(path)

        def deny_stat(path):
            if path == blocked:
                raise PermissionError(str(blocked))
            return lstat(path)

        argv = ["sysclean", "--large", str(scan)]
        with mock.patch.dict(os.environ, self.env, clear=True), mock.patch("sys.argv", argv):
            app = runpy.run_path(str(TOOL))
            measure = app["measure"]
            for failure in ("walk", "stat", "du"):
                with self.subTest(failure=failure), contextlib.ExitStack() as stack:
                    if failure == "walk":
                        stack.enter_context(mock.patch("os.scandir", deny_scan))
                    elif failure == "stat":
                        stack.enter_context(mock.patch.object(Path, "lstat", deny_stat))
                    else:
                        def partial_usage(path):
                            return "未知" if path == blocked else measure(path)
                        stack.enter_context(mock.patch.dict(app["main"].__globals__, measure=partial_usage))
                    output = stack.enter_context(contextlib.redirect_stdout(io.StringIO()))
                    errors = stack.enter_context(contextlib.redirect_stderr(io.StringIO()))
                    self.assertEqual(app["main"](), 1)
                    self.assertIn("readable", output.getvalue())
                    self.assertIn("good-dir", output.getvalue())
                    self.assertIn("blocked", errors.getvalue())
                    self.assertIn("扫描结果不完整", errors.getvalue())


if __name__ == "__main__":
    unittest.main()
