"""atomOS Hydrogen 1.1.3: the GPU figure found on the GPU, widgets that get
their figures, Rendering in Developers ONLY!! (web pages on the processor on
the PowerVR GPU), Warehouse, Windows support published by atomOS's own CI,
updates that install above 20 % (10 % while charging), and atomos-diagnose."""
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
SHELL = PROJECT / 'desktop/shell'
LIBEXEC = PROJECT / 'system/overlay/usr/libexec'
SHARE = PROJECT / 'system/overlay/usr/share/atomos'
LANGS = ('en', 'zh-CN', 'ms', 'ta')


def load(path, name):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    spec = importlib.util.spec_from_loader(name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


def strings(lang):
    return json.loads((SHELL / f'default/i18n/{lang}/shell.json').read_text(encoding='utf-8'))


class FakeSysfs:
    """A /sys with DRM nodes: name -> (device, driver) as the kernel links them."""

    def __init__(self, root):
        self.root = Path(root) / 'sys'

    def device(self, path, driver=None, runtime=None):
        target = self.root / 'devices' / path
        target.mkdir(parents=True, exist_ok=True)
        if driver:
            (target / 'driver-dir' / driver).mkdir(parents=True, exist_ok=True)
            (target / 'driver').symlink_to(target / 'driver-dir' / driver)
        if runtime:
            control, status, active, asleep = runtime
            (target / 'power').mkdir(exist_ok=True)
            (target / 'power/control').write_text(control + '\n')
            (target / 'power/runtime_status').write_text(status + '\n')
            (target / 'power/runtime_active_time').write_text(f'{active}\n')
            (target / 'power/runtime_suspended_time').write_text(f'{asleep}\n')
        return target

    def node(self, name, device):
        link = self.root / 'class/drm' / name
        link.mkdir(parents=True)
        (link / 'device').symlink_to(device)


class GpuFigure(unittest.TestCase):
    SOURCE = LIBEXEC / 'atomos-gpu-source'

    def find(self, sysfs):
        out = subprocess.run([str(self.SOURCE)], capture_output=True, text=True, check=True, timeout=10,
                             env={'PATH': os.environ['PATH'], 'ATOMOS_SYSFS': str(sysfs.root)})
        return out.stdout.split()

    def a10x(self, tmp, control='auto'):
        """The J120: simpledrm's card0 (with its connector, runtime PM off), the PowerVR's card1 and renderD128."""
        sysfs = FakeSysfs(tmp)
        display = sysfs.device('platform/simple-framebuffer', 'simpledrm')
        minor = sysfs.device('platform/simple-framebuffer/drm/card0', runtime=('auto', 'unsupported', 0, 0))
        sysfs.node('card0', display)
        sysfs.node('card0-Unknown-1', minor)
        gpu = sysfs.device('platform/gpu', 'powervr', runtime=(control, 'suspended', 1200, 5000))
        sysfs.node('card1', gpu)
        sysfs.node('renderD128', gpu)
        return sysfs, gpu

    def test_the_gpu_behind_the_render_node_not_the_displays_connector(self):
        with tempfile.TemporaryDirectory() as tmp:
            sysfs, gpu = self.a10x(tmp)
            self.assertEqual(self.find(sysfs), ['runtime', str(gpu / 'power')])
        # 1.1.2 looked at every card* in turn: the connector came first, and its times never move.
        for path in (SHELL / 'shell/atom/GpuLoad.qml', LIBEXEC / 'atomos-performance'):
            self.assertIn('atomos-gpu-source', path.read_text(), path)
            self.assertNotIn('card[0-9]*', path.read_text(), path)

    def test_a_gpu_held_awake_or_without_runtime_pm_gives_no_reading(self):
        with tempfile.TemporaryDirectory() as tmp:
            sysfs, _ = self.a10x(tmp, control='on')
            self.assertEqual(self.find(sysfs), [])
        with tempfile.TemporaryDirectory() as tmp:
            sysfs = FakeSysfs(tmp)
            sysfs.node('card0', sysfs.device('platform/simple-framebuffer', 'simpledrm'))
            self.assertEqual(self.find(sysfs), [])

    def test_a_driver_that_says_how_busy_it_is_comes_first(self):
        with tempfile.TemporaryDirectory() as tmp:
            sysfs = FakeSysfs(tmp)
            gpu = sysfs.device('pci/gpu', 'amdgpu', runtime=('auto', 'active', 1, 1))
            (gpu / 'gpu_busy_percent').write_text('37\n')
            sysfs.node('renderD128', gpu)
            self.assertEqual(self.find(sysfs), ['busy', str(gpu / 'gpu_busy_percent')])

    def test_performance_reads_the_same_source(self):
        with tempfile.TemporaryDirectory() as tmp:
            sysfs, gpu = self.a10x(tmp)
            os.environ['ATOMOS_SYSFS'] = str(sysfs.root)
            try:
                performance = load(LIBEXEC / 'atomos-performance', 'atomos_performance_v113')
                reader = performance.GpuReader()
                self.assertEqual((reader.kind, reader.path), ('runtime', str(gpu / 'power')))
                self.assertIsNone(reader.sample())
                (gpu / 'power/runtime_active_time').write_text('2200\n')
                (gpu / 'power/runtime_suspended_time').write_text('8000\n')
                self.assertAlmostEqual(reader.sample(), 25.0)
            finally:
                del os.environ['ATOMOS_SYSFS']


class HomeWidgets(unittest.TestCase):
    def test_no_binding_inside_a_window_finds_its_own_property_for_an_id(self):
        # `stats: stats` in the home screen's window bound WidgetGrid's own stats to itself (the delegate's
        # scope object comes before the file's ids), so every home-screen widget showed "–".
        for path in (SHELL / 'shell/atom').rglob('*.qml'):
            text = path.read_text()
            ids = set(re.findall(r'\bid:\s*([A-Za-z_]\w*)', text))
            for line in text.splitlines():
                m = re.match(r'\s*([A-Za-z_]\w*)\s*:\s*([A-Za-z_]\w*)\s*$', line)
                self.assertFalse(m and m.group(1) == m.group(2) and m.group(1) in ids, f'{path}: {line.strip()}')
        home = (SHELL / 'shell/atom/HomeWidgets.qml').read_text()
        self.assertIn('WidgetStats { id: homeStats;', home)
        self.assertIn('stats: homeStats', home)


@unittest.skipUnless(shutil.which('node'), 'node is required for the Settings layout')
class Rendering(unittest.TestCase):
    def test_developers_only_has_rendering(self):
        out = subprocess.run(['node', '-e', 'console.log(JSON.stringify(require(process.argv[1]).SECTIONS))',
                              str(SHELL / 'shell/settings/SettingsLayout.js')], capture_output=True, text=True)
        self.assertEqual(out.returncode, 0, out.stderr)
        rows = [r for s in json.loads(out.stdout) if s['id'] == 'developers' for g in s['groups'] for r in g['rows']]
        self.assertIn({'page': 'rendering', 'label': 'settings.rendering', 'icon': '󰢮'}, rows)
        window = (SHELL / 'shell/settings/SettingsWindow.qml').read_text()
        self.assertIn('win.nativePage === "rendering" ? renderingPage', window)
        page = (SHELL / 'shell/settings/RenderingPage.qml').read_text()
        for key in ('"desktop = "', '"\\nweb = "', '"\\napps = "', '"\\nsharp_shell = "'):
            self.assertIn(key, page)


class RenderingStrings(unittest.TestCase):
    KEYS = ('settings.rendering', 'settings.renderIntro', 'settings.renderSoftwareNow', 'settings.renderDesktop',
            'settings.renderWeb', 'settings.renderApps', 'settings.renderGpu', 'settings.renderGpuDetail',
            'settings.renderCpu', 'settings.renderCpuDetail', 'settings.renderDesktopCpuDetail',
            'settings.renderShellText', 'settings.renderCpuDesktop', 'auth.wineTitle', 'auth.wineBody')

    def test_every_new_string_in_every_language(self):
        for lang in LANGS:
            table = strings(lang)
            for key in self.KEYS:
                self.assertTrue(table.get(key), (lang, key))
            self.assertNotIn('settings.gpuText', table, lang)


class WebPagesOnTheProcessor(unittest.TestCase):
    def test_firefox_draws_in_software_when_web_pages_are_on_the_processor(self):
        cfg = (PROJECT / 'desktop/configuration/firefox.cfg').read_text()
        self.assertIn('if (getenv("ATOMOS_WEB_RENDERER") == "cpu") {\n  defaultPref("gfx.webrender.software", true);', cfg)

    def test_the_wallpaper_follows_the_choice(self):
        # asjunx-web needs GTK and WebKit to load: its source says it.
        text = (LIBEXEC / 'asjunx-web').read_text()
        self.assertIn("and os.environ.get('ATOMOS_WEB_RENDERER') != 'cpu')", text)


class Warehouse(unittest.TestCase):
    def test_files_is_called_warehouse_and_opens_on_pictures(self):
        entry = (SHARE / 'folio.desktop').read_text()
        for lang in ('', '[zh_CN]', '[ms]', '[ta]'):
            self.assertIn(f'Name{lang}=Warehouse\n', entry)
        self.assertIn('Exec=/usr/libexec/atomos-warehouse %U\n', entry)
        self.assertIn('StartupWMClass=folio\n', entry)
        self.assertIn('MimeType=inode/directory;\n', entry)
        autostart = (SHELL / 'default/labwc/autostart').read_text()
        self.assertIn('for _entry in foot folio; do', autostart)
        icon = (PROJECT / 'desktop/icons/material/folio.svg.tpl').read_text()
        self.assertIn('<title>Warehouse</title>', icon)
        self.assertNotIn('"Files"', (LIBEXEC / 'atomos-setup').read_text())

    def test_it_opens_pictures_with_a_screenshots_folder_or_what_it_is_given(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            (home / 'bin').mkdir()
            (home / 'bin/folio').write_text('#!/bin/sh\necho "$@" > "$HOME/opened"\n')
            (home / 'bin/folio').chmod(0o755)
            env = {'PATH': f'{home}/bin:/usr/bin:/bin', 'HOME': str(home)}
            subprocess.run([str(LIBEXEC / 'atomos-warehouse')], env=env, check=True, timeout=10)
            self.assertEqual((home / 'opened').read_text().strip(), f'{home}/Pictures')
            self.assertTrue((home / 'Pictures/Screenshots').is_dir())
            subprocess.run([str(LIBEXEC / 'atomos-warehouse'), '/tmp'], env=env, check=True, timeout=10)
            self.assertEqual((home / 'opened').read_text().strip(), '/tmp')


class WindowsSupport(unittest.TestCase):
    def test_atomos_ci_builds_it_with_orchards_container_build_and_lists_it(self):
        flow = (PROJECT / '.github/workflows/windows-support.yml').read_text()
        self.assertIn('repository: OrchardLinux/packages', flow)
        self.assertIn('.packages/ci/build-package arch wine-wow64-fex aarch64 "$version"', flow)
        self.assertIn('cp desktop/wine/PKGBUILD "$recipe/PKGBUILD"', flow)
        self.assertIn("if: github.event_name != 'pull_request' && github.ref == 'refs/heads/main'", flow)
        upload = flow.index('gh release upload pacman-nightly "$FILE"')
        self.assertLess(upload, flow.index('gh release upload pacman-nightly omarchy-a-nightly.db'))
        build = (PROJECT / '.github/workflows/build.yml').read_text()
        self.assertIn('ATOMOS_CHANNEL_PREVIOUS: out/channel-previous/omarchy-a-nightly', build)
        self.assertIn('startswith("omarchy-a-") and endswith(".pkg.tar.zst")', build)
        self.assertIn('ATOMOS_CHANNEL_PREVIOUS', (PROJECT / 'ci/nightly-repo').read_text())

    def test_windows_apps_brings_the_databases_up_to_date_first(self):
        install = (LIBEXEC / 'atomos-wine-install').read_text()
        self.assertLess(install.index('pacman -Sy --noconfirm'), install.index('pacman -Si "$name"'))
        self.assertIn('exit 3', install)
        wine = (LIBEXEC / 'atomos-wine').read_text()
        self.assertIn('subprocess.Popen(["pkexec", INSTALLER]', wine)
        self.assertNotIn('["pacman", "-Si", name]', wine)
        policy = (PROJECT / 'system/overlay/usr/share/polkit-1/actions/os.atomos.policy').read_text()
        self.assertIn('<annotate key="org.freedesktop.policykit.exec.path">/usr/libexec/atomos-wine-install</annotate>', policy)
        self.assertIn('"os.atomos.wine.install": ["auth.wineTitle", "auth.wineBody"]',
                      (SHELL / 'shell/plugins/polkit/PolkitModel.js').read_text())

    @unittest.skipUnless(shutil.which('bsdtar'), 'bsdtar is required')
    def test_the_channel_keeps_windows_support_when_main_rebuilds_it(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)

            def database(path, entries):
                work = root / ('db-' + path.name)
                for name, version in entries:
                    (work / f'{name}-{version}').mkdir(parents=True)
                    (work / f'{name}-{version}/desc').write_text(f'%NAME%\n{name}\n\n%VERSION%\n{version}\n')
                subprocess.run(['bsdtar', '-czf', str(path), *[f'{n}-{v}' for n, v in entries]], cwd=work, check=True)

            # repo-add: a fresh database with omarchy-a alone.
            fake = root / 'bin'
            fake.mkdir()
            (fake / 'repo-add').write_text('#!/bin/bash\nset -e\nw=$(mktemp -d)\nmkdir "$w/omarchy-a-1.1.3-1"\n'
                                           'printf "%%NAME%%\\nomarchy-a\\n" > "$w/omarchy-a-1.1.3-1/desc"\n'
                                           'db=$2; for k in db files; do (cd "$w" && bsdtar -czf "${db%.db.tar.gz}.$k.tar.gz" '
                                           'omarchy-a-1.1.3-1); done\n')
            (fake / 'repo-add').chmod(0o755)
            package = root / 'package'
            package.mkdir()
            (package / 'omarchy-a-1.1.3-1-aarch64.pkg.tar.zst').write_text('pkg')
            (package / 'package.json').write_text(json.dumps({'file': 'omarchy-a-1.1.3-1-aarch64.pkg.tar.zst'}))
            previous = root / 'previous'
            previous.mkdir()
            for kind in ('db', 'files'):
                database(previous / f'omarchy-a-nightly.{kind}', [('omarchy-a', '1.1.2-1'), ('wine-wow64-fex', '11.23.fex2612-1')])
            env = dict(os.environ, PATH=f'{fake}:{os.environ["PATH"]}', ATOMOS_CHANNEL_PREVIOUS=str(previous / 'omarchy-a-nightly'))
            out = root / 'out'
            subprocess.run([str(PROJECT / 'ci/nightly-repo'), str(package), str(out)], env=env, check=True,
                           capture_output=True, timeout=60)
            listed = subprocess.run(['bsdtar', '-tf', str(out / 'omarchy-a-nightly.db')], capture_output=True, text=True,
                                    check=True).stdout.split()
            self.assertIn('omarchy-a-1.1.3-1/desc', listed)
            self.assertIn('wine-wow64-fex-11.23.fex2612-1/desc', listed)
            self.assertNotIn('omarchy-a-1.1.2-1/desc', listed)
            self.assertFalse(any(name.startswith('./') for name in listed))


class InstallThreshold(unittest.TestCase):
    def test_twenty_percent_or_ten_while_charging(self):
        update = load(LIBEXEC / 'atomos-update', 'atomos_update_v113')
        self.assertEqual((update.MIN_BATTERY, update.MIN_BATTERY_CHARGING), (20, 10))
        self.assertFalse(update.charged_enough(20, False))
        self.assertTrue(update.charged_enough(21, False))
        self.assertFalse(update.charged_enough(10, True))
        self.assertTrue(update.charged_enough(11, True))
        self.assertTrue(update.charged_enough(None, False))
        page = (SHELL / 'shell/settings/SoftwareUpdatePage.qml').read_text()
        self.assertIn('battery <= (charging ? 10 : 20)', page)
        for lang in LANGS:
            table = strings(lang)
            for key in ('update.batteryDetail', 'update.waitingDetail', 'update.batteryLowInstall'):
                self.assertIn('20', table[key], (lang, key))
                self.assertNotIn('30', table[key], (lang, key))
        for name in ('tutorials/lessons.json', 'tutorials/read-more.json'):
            text = (SHARE / name).read_text(encoding='utf-8').replace(' ', ' ')
            self.assertNotRegex(text, r'30 ?%(?! ?Hz)', name)


class WhatsNew(unittest.TestCase):
    def test_113_comes_first_in_every_language(self):
        releases = json.loads((SHARE / 'whats-new.json').read_text(encoding='utf-8'))['releases']
        self.assertEqual(releases[0]['version'], '1.1.3')
        icons = [item['icon'] for item in releases[0]['items']]
        self.assertIn('warehouse', icons)
        for item in releases[0]['items']:
            for lang in LANGS:
                self.assertTrue(item[lang]['title'] and item[lang]['text'], (item['icon'], lang))


class Diagnose(unittest.TestCase):
    TOOL = LIBEXEC / 'atomos-diagnose'

    def run_tool(self, sysfs, *parts):
        return subprocess.run([sys.executable, str(self.TOOL), *parts], capture_output=True, text=True, timeout=60,
                              env=dict(os.environ, ATOMOS_SYSFS=str(sysfs))).stdout

    def test_it_says_whether_the_battery_is_read(self):
        with tempfile.TemporaryDirectory() as tmp:
            bat = Path(tmp, 'class/power_supply/bq27540-0')
            bat.mkdir(parents=True)
            for name, value in (('type', 'Battery'), ('capacity', '64'), ('status', 'Discharging'),
                                ('voltage_now', '3912000'), ('charge_full', '8100000'), ('charge_full_design', '10300000')):
                (bat / name).write_text(value + '\n')
            out = self.run_tool(tmp, 'battery')
            self.assertIn('capacity = 64', out)
            self.assertIn('MISSING current_now', out)
            self.assertIn('maximum capacity (Settings › Battery) = 79 %', out)
            self.assertIn('VERDICT battery: READ IN PART (missing: current_now)', out)
        with tempfile.TemporaryDirectory() as tmp:
            self.assertIn('VERDICT battery: NOT READ (no driver)', self.run_tool(tmp, 'battery'))

    def test_every_part_runs_without_the_hardware(self):
        with tempfile.TemporaryDirectory() as tmp:
            out = self.run_tool(tmp)
            for title in ('== Battery', '== GPU', '== Memory', '== Rotation', '== Web pages'):
                self.assertIn(title, out)
            self.assertNotIn('could not finish', out)


if __name__ == '__main__':
    unittest.main()


class SessionRendering(unittest.TestCase):
    """login-session: Settings › Developers ONLY!! › Rendering's choices (gpu.conf)."""

    def session(self, devices=None, **kw):
        sys.path.insert(0, str(PROJECT / 'tests'))
        try:
            from test_gpu_video_session import Session
        finally:
            sys.path.pop(0)
        case = Session()
        env = case.run_session(devices if devices is not None else Session.GPU, **kw)
        return env, case

    def test_web_pages_on_the_processor_by_default_on_the_powervr_gpu(self):
        env, _ = self.session()
        self.assertEqual((env['ATOMOS_WEB_RENDERER'], env['WEBKIT_SKIA_ENABLE_CPU_RENDERING']), ('cpu', '1'))
        env, _ = self.session(gpu_conf='web = gpu\n')
        self.assertEqual(env['ATOMOS_WEB_RENDERER'], 'gpu')
        self.assertNotIn('WEBKIT_SKIA_ENABLE_CPU_RENDERING', env)

    def test_app_windows_choice_and_the_old_switch(self):
        env, _ = self.session(gpu_conf='apps = gpu\n')
        self.assertEqual(env['GSK_RENDERER'], 'vulkan')
        self.assertNotIn('ATOMOS_GPU_GSK_RENDERER', env)
        env, _ = self.session(gpu_conf='cpu_apps = false\n')
        self.assertEqual(env['GSK_RENDERER'], 'vulkan')
        env, _ = self.session(gpu_conf='cpu_apps = false\napps = cpu\n')
        self.assertEqual(env['GSK_RENDERER'], 'cairo')

    def test_the_desktop_on_the_processor_is_the_software_desktop(self):
        from_settings = 'desktop = cpu\nweb = gpu\n'
        env, case = self.session(gpu_conf=from_settings)
        self.assertEqual(env, {'WLR_RENDERER': 'pixman', 'LIBGL_ALWAYS_SOFTWARE': '1'})
        self.assertIsNone(case.probe_args)
        self.assertIn('the processor was chosen in Settings', case.journal)

    def test_other_gpus_keep_web_pages_on_the_gpu_unless_chosen(self):
        a12 = {'drm/renderD128': ('soc/gpu', 'agx'), 'drm/card1': ('soc/gpu', 'agx'),
               'drm/card0': ('soc/framebuffer', 'simple-framebuffer')}
        probe = 'echo "GPU-PROBE PASS renderer=Apple A12 (G11P 11)"'
        env, _ = self.session(a12, probe=probe)
        self.assertEqual(env['ATOMOS_WEB_RENDERER'], 'gpu')
        self.assertNotIn('QML_DISABLE_DISTANCEFIELD', env)
        env, _ = self.session(a12, probe=probe, gpu_conf='web = cpu\n')
        self.assertEqual(env['ATOMOS_WEB_RENDERER'], 'cpu')
