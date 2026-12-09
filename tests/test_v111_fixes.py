"""atomOS Hydrogen 1.1.1: Setup on an upright iPad and without NetworkManager,
Material Symbols in GTK apps, Performance's names, the bar's middle, the
date's order, and a notification's app."""
import ast
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET

PROJECT = Path(__file__).resolve().parents[1]
SETUP = PROJECT / 'system/overlay/usr/libexec/atomos-setup'
PERFORMANCE = PROJECT / 'system/overlay/usr/libexec/atomos-performance'
FONTS = PROJECT / 'desktop/shell/fontconfig/fonts.conf'
MIGRATION = PROJECT / 'desktop/shell/migrations/1796819822.sh'
BAR_MODEL = PROJECT / 'desktop/shell/shell/plugins/bar/BarModel.js'
LOCALES = PROJECT / 'desktop/shell/default/i18n/locales.json'
PERFORMANCE_DESKTOP = PROJECT / 'system/overlay/usr/share/applications/os.atom.performance.desktop'


def functions(path, *names, assigns=()):
    """NAMES (and module-level ASSIGNS) from a program that imports GTK at the
    top, which a test machine may not have: only those parts are run."""
    tree = ast.parse(path.read_text())

    def read(p):
        try:
            with open(p, encoding='utf-8') as f:
                return f.read()
        except OSError:
            return ''
    ns = {'os': os, 're': re, 'read': read}
    for node in tree.body:
        if isinstance(node, ast.Assign) and any(getattr(t, 'id', '') in assigns for t in node.targets):
            exec(compile(ast.Module([node], []), str(path), 'exec'), ns)
    for node in tree.body:
        if isinstance(node, ast.FunctionDef) and node.name in names:
            exec(compile(ast.Module([node], []), str(path), 'exec'), ns)
    return ns


class SetupNetworkTests(unittest.TestCase):
    # Without NetworkManager (atomos-lab, whose network is the PC's), setup
    # takes any default route as online, instead of waiting for ever.
    def route(self, ipv4='', ipv6=''):
        tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, tmp)
        os.makedirs(os.path.join(tmp, 'net'))
        Path(tmp, 'net/route').write_text(
            'Iface\tDestination\tGateway \tFlags\tRefCnt\tUse\tMetric\tMask\t\tMTU\tWindow\tIRTT\n' + ipv4)
        Path(tmp, 'net/ipv6_route').write_text(ipv6)
        return functions(SETUP, 'default_route')['default_route'](tmp)

    def test_an_ipv4_default_route_is_online(self):
        self.assertEqual(self.route('eth0\t00000000\t010200C0\t0003\t0\t0\t0\t00000000\t0\t0\t0\n'), 'eth0')

    def test_a_local_network_alone_is_not(self):
        self.assertEqual(self.route('eth0\t000200C0\t00000000\t0001\t0\t0\t0\t00FFFFFF\t0\t0\t0\n'), '')

    def test_a_default_route_that_is_down_is_not(self):
        self.assertEqual(self.route('eth0\t00000000\t010200C0\t0002\t0\t0\t0\t00000000\t0\t0\t0\n'), '')

    def test_an_ipv6_default_route_is_online(self):
        zero = '0' * 32
        line = f'{zero} 00 {zero} 00 fe800000000000000000000000000001 00000400 00000001 00000000 00000003 wlan0\n'
        self.assertEqual(self.route(ipv6=line), 'wlan0')

    def test_ipv6_unreachable_on_lo_is_not(self):
        zero = '0' * 32
        line = f'{zero} 00 {zero} 00 {zero} ffffffff 00000001 00000000 00200200 lo\n'
        self.assertEqual(self.route(ipv6=line), '')

    def test_online_asks_the_routes_when_networkmanager_is_not_running(self):
        source = SETUP.read_text()
        online = source[source.index('    def online(self):'):source.index('    def network_refresh(self):')]
        self.assertIn('get_nm_running()', online)
        self.assertIn('default_route()', online)


class SetupScopeTests(unittest.TestCase):
    # Setup runs in an app's own scope, so Performance's watch does not take
    # its drawing for a background activity.
    def test_an_app_scope_is_recognised(self):
        in_app_scope = functions(SETUP, 'in_app_scope')['in_app_scope']
        self.assertTrue(in_app_scope('0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-os.atom.setup-1a2b3c4d.scope\n'))
        self.assertFalse(in_app_scope('0::/user.slice/user-1000.slice/session-2.scope\n'))
        self.assertFalse(in_app_scope('0::/\n'))

    def test_setup_starts_itself_through_uwsm_app_once(self):
        source = SETUP.read_text()
        main = source[source.index('def main():'):]
        self.assertIn('ATOMOS_SETUP_SCOPED', main)
        self.assertIn('"uwsm-app", "-a", "os.atom.setup"', main)
        # Done setups are not given a scope just to stop.
        self.assertLess(main.index('os.path.exists(DONE)'), main.index('uwsm-app'))


class SetupFitsUprightTests(unittest.TestCase):
    # Upright, the iPad is 1024 points wide: setup's pages are 160 of padding
    # and what they hold. A fixed 460-point preview pair (and a stack sized to
    # its widest page) made every page wider than the screen.
    def test_pages_are_sized_one_by_one(self):
        source = SETUP.read_text()
        self.assertRegex(source, r'Gtk\.Stack\([^)]*hhomogeneous=False')

    def test_no_preview_is_held_wider_than_an_upright_screen_allows(self):
        source = SETUP.read_text()
        for width in re.findall(r'set_size_request\((\d+),', source):
            self.assertLessEqual(int(width), 280, 'a fixed width that keeps setup wide')
        for minimum in re.findall(r'Ratio\([^,]+, (\d+), \d+', source):
            self.assertLessEqual(int(minimum), 220)

    def test_the_language_card_says_it_is_sample_text(self):
        source = SETUP.read_text()
        self.assertIn('"sample": ["Sample text"', source)
        self.assertIn('label(self.w("sample")', source)

    def test_light_and_dark_fade(self):
        source = SETUP.read_text()
        look = source[source.index('    def pick_look(self, dark):'):source.index('    # ------------------------------------------------------- text size')]
        self.assertIn('self.crossfade(change)', look)
        self.assertIn('add_tick_callback', look)


class PerformanceNameTests(unittest.TestCase):
    # The kernel keeps 15 characters of a name: atomos-performance was
    # "atomos-performa", unexplained, and the watch did not know itself.
    def test_a_long_script_name_is_whole(self):
        full_name = functions(PERFORMANCE, 'full_name', assigns=('INTERPRETERS',))['full_name']
        with tempfile.TemporaryDirectory() as tmp:
            script = Path(tmp, 'atomos-performance-test')
            script.write_text('#!/bin/sh\nsleep 5\n')
            script.chmod(0o755)
            proc = subprocess.Popen([str(script)])
            try:
                for _ in range(50):
                    comm = Path(f'/proc/{proc.pid}/comm').read_text().strip()
                    if comm != 'python3' and comm.startswith('atomos'):
                        break
                    import time
                    time.sleep(0.05)
                self.assertEqual(full_name(proc.pid, comm), 'atomos-performance-test')
            finally:
                proc.kill()
                proc.wait()

    def test_a_kernel_thread_keeps_its_name(self):
        full_name = functions(PERFORMANCE, 'full_name', assigns=('INTERPRETERS',))['full_name']
        self.assertEqual(full_name(2, 'kthreadd'), 'kthreadd')

    def test_performance_uses_omactivitys_icon(self):
        self.assertIn('Icon=omactivity\n', PERFORMANCE_DESKTOP.read_text())


class FontTests(unittest.TestCase):
    # IBM Plex goes just ahead of sans-serif and serif, not ahead of the font
    # an app names: Material Symbols drew as words in Setup and Performance.
    def modes(self, text):
        root = ET.fromstring(text)
        out = {}
        for match in root.findall('match'):
            test = match.find('test')
            edit = match.find('edit')
            if test is not None and edit is not None and test.get('name') == 'family':
                out[test.findtext('string')] = edit.get('mode')
        return out

    def test_the_generic_families_prepend(self):
        modes = self.modes(FONTS.read_text())
        self.assertEqual(modes['sans-serif'], 'prepend')
        self.assertEqual(modes['serif'], 'prepend')

    def test_the_migration_fixes_an_old_file_and_keeps_the_rest(self):
        old = FONTS.read_text().replace('mode="prepend" binding="strong">\n      <string>IBM Plex Sans',
                                        'mode="prepend_first" binding="strong">\n      <string>IBM Plex Sans')
        old = old.replace('mode="prepend" binding="strong">\n      <string>IBM Plex Serif',
                          'mode="prepend_first" binding="strong">\n      <string>IBM Plex Serif')
        self.assertEqual(self.modes(old)['sans-serif'], 'prepend_first')
        with tempfile.TemporaryDirectory() as home:
            path = Path(home, '.config/fontconfig/fonts.conf')
            path.parent.mkdir(parents=True)
            path.write_text(old)
            env = dict(os.environ, HOME=home, PATH='/usr/bin:/bin')
            env.pop('XDG_CONFIG_HOME', None)
            for _ in range(2):  # twice: a second run changes nothing
                subprocess.run(['bash', str(MIGRATION)], env=env, check=True, capture_output=True)
            modes = self.modes(path.read_text())
            self.assertEqual((modes['sans-serif'], modes['serif']), ('prepend', 'prepend'))
            # Upstream's monospace rule is the user's file's own business.
            self.assertEqual(modes['monospace'], 'prepend_first')


@unittest.skipUnless(shutil.which('node'), 'node is required for the bar model')
class BarMiddleTests(unittest.TestCase):
    # The date and time stays clear of the sides: a wide right side (the
    # iPad's figures and status icons) ran into it.
    def clear_x(self, *args):
        out = subprocess.run(['node', '-e', 'const m = require(process.argv[1]); '
                              'console.log(m.centerClearX(...process.argv.slice(2).map(Number)))', str(BAR_MODEL),
                              *map(str, args)], capture_output=True, text=True, check=True).stdout
        return int(out)

    def test_centered_while_there_is_room(self):
        self.assertEqual(self.clear_x(1366, 230, 0, 0, 300, 1000), 568)

    def test_moved_clear_of_a_wide_right_side(self):
        # Centered it would end at 798, past the right side's start at 760.
        self.assertEqual(self.clear_x(1366, 230, 0, 0, 300, 760), 530)

    def test_moved_clear_of_a_long_title(self):
        self.assertEqual(self.clear_x(1366, 230, 0, 0, 620, 1100), 620)

    def test_centered_in_what_room_there_is(self):
        self.assertEqual(self.clear_x(700, 230, 0, 0, 270, 405), 223)

    def test_the_clock_shortens_when_the_whole_date_does_not_fit(self):
        clock = (PROJECT / 'desktop/shell/shell/plugins/atom-bar/Clock.qml').read_text()
        self.assertIn('bar.centerRoom', clock)
        self.assertIn('root.portrait || !root.longFits', clock)


class DateOrderTests(unittest.TestCase):
    # atomOS's languages are Singapore's: English writes 9/12/26 for
    # 9 December, as the clock's own comment says, not the US 12/9/26.
    def test_english_dates_are_in_singapores_order(self):
        self.assertEqual(json.loads(LOCALES.read_text())['en']['formatLocale'], 'en-SG')


class NotificationAppTests(unittest.TestCase):
    # A tap on a notification in the center opens the app it came from, found
    # by its icon or its name when no lookup by the name alone does.
    def test_the_center_finds_the_app_by_its_icon_or_name(self):
        service = (PROJECT / 'desktop/shell/shell/plugins/notifications/Service.qml').read_text()
        self.assertIn('function desktopEntryFor(entry)', service)
        open_app = service[service.index('function openApp(entry)'):]
        self.assertIn('library.launch(', open_app)
        open_entry = service[service.index('function openEntry(entry)'):service.index('function desktopEntryFor')]
        self.assertIn('openApp(entry)', open_entry)


if __name__ == '__main__':
    unittest.main()
