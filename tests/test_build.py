import configparser
import importlib.util
import json
import os
import plistlib
import shutil
import subprocess
import tarfile
import tempfile
import zipfile
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('valley_build', Path(__file__).resolve().parents[1] / 'build.py')
build = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build)


class ArgumentTests(unittest.TestCase):
    def test_tests_are_off_unless_requested(self):
        parser = build.argument_parser()
        self.assertFalse(parser.parse_args([]).test)
        self.assertTrue(parser.parse_args(['--test']).test)
        self.assertTrue(parser.parse_args(['--no-launch']).no_launch)
        self.assertFalse(parser.parse_args([]).no_launch)

    def test_test_only_never_touches_the_installation(self):
        with patch.object(build.valley, 'find_godot', return_value='engine'), \
                patch.object(build.valley, 'prepare') as prepare, patch.object(build, 'install_path') as resolve:
            build.main(['--test-only'])
            prepare.assert_called_once_with('engine', build.valley.PROJECT, True)
            resolve.assert_not_called()

    def test_unsupported_os_fails_before_any_side_effect(self):
        with patch.object(build.sys, 'platform', 'unknown'), patch.object(build.valley, 'find_godot') as find:
            with self.assertRaisesRegex(RuntimeError, '不支持的系统'):
                build.main([])
            find.assert_not_called()


class ProcessScopeTests(unittest.TestCase):
    def test_mac_matches_only_the_exact_installed_executable(self):
        program = Path('/Applications/祥周镇.app/Contents/MacOS/祥周镇：右江河谷')
        snapshot = (f'1 {program}\n2 /bin/sh -c {program}\n3 /Applications/花园王国.app/Contents/MacOS/花园王国\n'
                    f'4 /Applications/Godot.app/Contents/MacOS/Godot\n5 {program}Tester\n6 /tmp{program}\n')
        with patch.object(build.subprocess, 'check_output', return_value=snapshot):
            self.assertEqual(build.running_pids(program, 'macOS'), {1})

    def test_windows_only_matches_the_exact_install_path(self):
        game = Path('/用户 A/Programs/FourBridges/FourBridges.exe')
        rows = [{'Id': 1, 'Path': str(game).lower()}, {'Id': 2, 'Path': '/other/FourBridges.exe'},
                {'Id': 3, 'Path': None}]
        with patch.object(build.subprocess, 'check_output', return_value=json.dumps(rows)) as output:
            self.assertEqual(build.running_pids(game, 'Windows'), {1})
            self.assertIn('OutputEncoding', output.call_args.args[0][-1])
        with patch.object(build, 'powershell', return_value=json.dumps(rows[0])):
            self.assertEqual(build.running_pids(game, 'Windows'), {1})


class HostTargetTests(unittest.TestCase):
    def test_rosetta_mac_uses_apple_silicon(self):
        with patch.object(build.sys, 'platform', 'darwin'), patch.object(build.platform, 'machine', return_value='x86_64'), patch.object(build.subprocess, 'check_output', return_value='1\n'):
            self.assertEqual(build.host_arch(), 'arm64')

    def test_intel_mac(self):
        with patch.object(build.sys, 'platform', 'darwin'), patch.object(build.platform, 'machine', return_value='x86_64'), patch.object(build.subprocess, 'check_output', side_effect=subprocess.CalledProcessError(1, 'sysctl')):
            self.assertEqual(build.host_arch(), 'x64')

    def test_native_arm_mac_does_not_ask_sysctl(self):
        with patch.object(build.sys, 'platform', 'darwin'), patch.object(build.platform, 'machine', return_value='arm64'), patch.object(build.subprocess, 'check_output') as output:
            self.assertEqual(build.host_arch(), 'arm64')
            output.assert_not_called()

    def test_windows_arm_from_emulated_python(self):
        with patch.object(build.sys, 'platform', 'win32'), patch.object(build.platform, 'machine', return_value='AMD64'), patch.dict(build.os.environ, {'PROCESSOR_ARCHITEW6432': 'ARM64'}):
            self.assertEqual(build.host_arch(), 'arm64')

    def test_windows_arm_from_os_architecture(self):
        env = {key: value for key, value in os.environ.items() if key not in ('PROCESSOR_ARCHITEW6432', 'PROCESSOR_ARCHITECTURE')}
        with patch.object(build.sys, 'platform', 'win32'), patch.object(build.platform, 'machine', return_value='AMD64'), patch.dict(build.os.environ, env, clear=True), patch.object(build.subprocess, 'check_output', return_value='Arm64\n'):
            self.assertEqual(build.host_arch(), 'arm64')

    def test_windows_x64(self):
        env = {key: value for key, value in os.environ.items() if key not in ('PROCESSOR_ARCHITEW6432', 'PROCESSOR_ARCHITECTURE')}
        with patch.object(build.sys, 'platform', 'win32'), patch.object(build.platform, 'machine', return_value='AMD64'), patch.dict(build.os.environ, env, clear=True), patch.object(build.subprocess, 'check_output', return_value='X64\n'):
            self.assertEqual(build.host_arch(), 'x64')


class GodotInvocationTests(unittest.TestCase):
    def test_missing_override_fails_instead_of_silently_using_another_engine(self):
        with tempfile.TemporaryDirectory() as tmp, patch.dict(os.environ, {'GODOT': str(Path(tmp) / 'missing')}):
            with self.assertRaisesRegex(RuntimeError, 'GODOT'):
                build.valley.find_godot()

    def test_zero_exit_with_export_error_is_not_success(self):
        result = subprocess.CompletedProcess([], 0, stdout='ERROR: Missing export templates')
        with patch.object(build.valley.subprocess, 'run', return_value=result):
            with self.assertRaisesRegex(RuntimeError, '导出模板'):
                build.valley.invoke('godot', Path.cwd(), '--export-release', 'macOS', 'test.app')

    def test_unfinished_or_wrong_suite_does_not_pass(self):
        for output in ('', 'Rooms: 5 checks, 0 failures', 'Combat: 0 checks, 0 failures', 'Combat: 5 checks, 1 failures'):
            result = subprocess.CompletedProcess([], 0, stdout=output)
            with self.subTest(output=output), patch.object(build.valley.subprocess, 'run', return_value=result):
                with self.assertRaisesRegex(RuntimeError, 'combat'):
                    build.valley.invoke('engine', Path.cwd(), '-s', 'test.gd', test='combat')

    def test_consoleless_engine_can_report_to_its_log(self):
        def run(args, **kwargs):
            log = args[args.index('--log-file') + 1]
            log.write_text('Combat: 1 checks, 0 failures\n', encoding='utf-8')
            return subprocess.CompletedProcess(args, 0, stdout='Godot Engine')
        with patch.object(build.valley.subprocess, 'run', side_effect=run):
            build.valley.invoke('engine', Path.cwd(), '-s', 'test.gd', test='combat')


class NativeBuildTests(unittest.TestCase):
    """用很小的导出样本验证所有分支。测试不调用引擎或系统安装程序。"""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name) / '四桥 河谷'
        self.project = self.root / 'godot'
        self.packages = self.root / 'release'
        self.install = self.root / 'installed' / 'FourBridges'
        art = self.project / 'art'
        art.mkdir(parents=True)
        for name in build.valley.LICENSES:
            (art / name).write_text('license', encoding='utf-8')
        shutil.copy2(build.valley.PROJECT / 'export_presets.cfg', self.project)
        self.original = (self.project / 'export_presets.cfg').read_bytes()
        self.exports = []

        def replace(obj, attribute, **kwargs):
            mock = patch.object(obj, attribute, **kwargs)
            self.addCleanup(mock.stop)
            return mock.start()

        replace(build.valley, 'PROJECT', new=self.project)
        replace(build.valley, 'OUT', new=self.packages)
        replace(build.valley, 'find_godot', return_value='godot')
        self.prepare = replace(build.valley, 'prepare')
        self.invoke = replace(build.valley, 'invoke', side_effect=self.fake_export)
        replace(build, 'install_path', return_value=self.install)
        self.launch = replace(build, 'launch')
        self.stop = replace(build, 'stop_running')

    def fake_export(self, engine, project, flag, target, path):
        self.assertEqual(flag, '--export-release')
        config = configparser.ConfigParser(interpolation=None)
        config.read(project / 'export_presets.cfg', encoding='utf-8')
        self.assertEqual(config.sections(), ['preset.0', 'preset.0.options'])
        self.assertEqual(config['preset.0']['name'], f'"{target}"')
        self.assertIn('art/atlas.json', config['preset.0']['include_filter'])
        self.assertIn('tests/*', config['preset.0']['exclude_filter'])
        self.exports.append((target, config['preset.0.options']['binary_format/architecture']))
        if target == 'macOS':
            contents = path / 'Contents'
            (contents / 'MacOS').mkdir(parents=True)
            (contents / 'Resources').mkdir()
            (contents / 'Info.plist').write_bytes(plistlib.dumps({
                'CFBundleIdentifier': build.APP_ID, 'CFBundleExecutable': 'Game',
            }))
            (contents / 'MacOS/Game').write_bytes(b'binary')
            (contents / 'Resources/Game.pck').write_bytes(b'pack')
        else:
            path.write_bytes(b'binary')
            path.with_suffix('.pck').write_bytes(b'pack')

    def run_build(self, os_name, arch, *args):
        with patch.object(build.sys, 'platform', os_name), patch.object(build, 'host_arch', return_value=arch):
            build.main(list(args))
        self.assertEqual((self.project / 'export_presets.cfg').read_bytes(), self.original)
        self.assertEqual(len(list(self.packages.iterdir())), 1)
        return next(self.packages.iterdir())

    def test_only_complete_current_hd_textures_are_staged(self):
        cache = self.project / '.godot/imported'
        cache.mkdir(parents=True)
        (cache / 'unrelated.ctex').write_bytes(b'other')
        (self.project / '.godot/editor').mkdir()
        expected = set()
        for name in ['room0', 'room1', 'room2', 'room3', 'homes-0']:
            image = self.project / 'art' / ('rooms' if name.startswith('room') else 'facades') / (name + '.webp')
            image.parent.mkdir(exist_ok=True)
            image.write_bytes(b'picture')
            stem = image.name + '-1234'
            files = [cache / (stem + ext) for ext in ['.bptc.ctex', '.astc.ctex', '.md5']]
            settings = image.with_suffix('.webp.import')
            settings.write_text('\n'.join(file.name for file in files[:2]), encoding='utf-8')
            for file in files:
                file.write_bytes(b'texture')
            after_import = files[-1].stat().st_mtime + 60
            if name == 'room1':
                os.utime(image, (after_import, after_import))
            elif name == 'room2':
                os.utime(settings, (after_import, after_import))
            elif name == 'room3':
                files[1].unlink()
            else:
                expected.update(file.name for file in files)
        staged = self.root / 'prepared'
        build.valley.stage_project(staged, 'macOS', 'arm64')
        self.assertEqual({f.name for f in (staged / '.godot/imported').iterdir()}, expected)
        self.assertFalse((staged / '.godot/editor').exists())

    def test_macos_exports_one_app_with_tests_then_launches(self):
        with patch.object(build.subprocess, 'run'), patch.object(build.subprocess, 'check_output', return_value='arm64'):
            archive = self.run_build('darwin', 'arm64', '--test')
        self.assertEqual(self.exports, [('macOS', '"arm64"')])
        self.assertTrue(self.prepare.call_args.args[-1])
        self.assertEqual(archive.name, 'FourBridges-macOS-arm64.zip')
        self.launch.assert_called_once_with(self.install / 'Contents/MacOS/Game', 'macOS')
        with zipfile.ZipFile(archive) as z:
            self.assertIn('祥周镇.app/Contents/Resources/Game.pck', z.namelist())
            self.assertIn('GODOT.txt', z.namelist())
            self.assertIn('OFL.txt', z.namelist())

    def test_macos_replaces_the_app_installed_under_the_old_name(self):
        old = self.install.with_name(build.OLD_MAC_APP)
        (old / 'Contents/MacOS').mkdir(parents=True)
        (old / 'Contents/Resources').mkdir()
        (old / 'Contents/Info.plist').write_bytes(plistlib.dumps({
            'CFBundleIdentifier': build.APP_ID, 'CFBundleExecutable': 'Game',
        }))
        (old / 'Contents/MacOS/Game').write_bytes(b'binary')
        (old / 'Contents/Resources/Game.pck').write_bytes(b'pack')
        with patch.object(build.subprocess, 'run'), patch.object(build.subprocess, 'check_output', return_value='arm64'):
            self.run_build('darwin', 'arm64')
        self.stop.assert_called_once_with(old / 'Contents/MacOS/Game', 'macOS')
        self.assertFalse(old.exists())
        self.assertTrue((self.install / 'Contents/MacOS/Game').is_file())

    def test_windows_default_installs_and_launches_only_windows(self):
        archive = self.run_build('win32', 'x64')
        self.assertEqual(self.exports, [('Windows', '"x86_64"')])
        self.assertFalse(self.prepare.call_args.args[-1])
        self.assertEqual(archive.name, 'FourBridges-Windows-x64.zip')
        self.launch.assert_called_once_with(self.install / 'FourBridges.exe', 'Windows')
        with zipfile.ZipFile(archive) as z:
            self.assertIn('FourBridges/FourBridges.exe', z.namelist())
            self.assertIn('FourBridges/FourBridges.pck', z.namelist())
            self.assertNotIn('project.godot', z.namelist())

    def test_arm_linux_no_launch_preserves_executable_permission(self):
        archive = self.run_build('linux', 'arm64', '--no-launch')
        self.assertEqual(self.exports, [('Linux', '"arm64"')])
        self.assertEqual(archive.name, 'FourBridges-Linux-arm64.tar.gz')
        with tarfile.open(archive) as bundle:
            binary = bundle.getmember('FourBridges/FourBridges.arm64')
            if os.name != 'nt':
                self.assertTrue(binary.mode & 0o111)
            self.assertIn('FourBridges/FourBridges.pck', bundle.getnames())
        self.launch.assert_not_called()

    def test_export_error_cannot_reuse_stale_files_or_stop_game(self):
        old = self.run_build('win32', 'arm64', '--no-launch')
        old_contents = old.read_bytes()
        self.invoke.side_effect = None  # 引擎返回成功却没有生成新文件。
        with self.assertRaisesRegex(RuntimeError, '游戏文件缺失'):
            self.run_build('win32', 'arm64')
        self.assertEqual(old.read_bytes(), old_contents)
        self.assertEqual((self.install / 'FourBridges.exe').read_bytes(), b'binary')
        self.stop.assert_not_called()
        self.launch.assert_not_called()

    def test_conflicting_directory_is_never_replaced(self):
        self.install.mkdir(parents=True)
        foreign = self.install / 'FourBridges.exe'
        foreign.write_bytes(b'other')
        with self.assertRaisesRegex(RuntimeError, '无法确认'):
            self.run_build('win32', 'x64')
        self.assertEqual(foreign.read_bytes(), b'other')
        self.stop.assert_not_called()
        self.launch.assert_not_called()

    def test_foreign_mac_app_is_not_updated_or_stopped(self):
        contents = self.install / 'Contents'
        contents.mkdir(parents=True)
        info = contents / 'Info.plist'
        data = plistlib.dumps({'CFBundleIdentifier': 'com.example.other', 'CFBundleExecutable': 'game'})
        info.write_bytes(data)
        with patch.object(build.subprocess, 'run'), patch.object(build.subprocess, 'check_output', return_value='x86_64'):
            with self.assertRaisesRegex(RuntimeError, '不属于祥周镇'):
                self.run_build('darwin', 'x64')
        self.assertEqual(info.read_bytes(), data)
        self.stop.assert_not_called()
        self.launch.assert_not_called()

    def test_failed_restart_restores_previous_install(self):
        self.run_build('win32', 'x64', '--no-launch')
        program = self.install / 'FourBridges.exe'
        program.write_bytes(b'previous')
        self.launch.side_effect = RuntimeError('launch failed')
        with self.assertRaisesRegex(RuntimeError, 'launch failed'):
            self.run_build('win32', 'x64')
        self.stop.assert_called_once_with(program, 'Windows')
        self.assertEqual(program.read_bytes(), b'previous')


if __name__ == '__main__':
    unittest.main()
