"""atomOS Software Update (system/overlay/usr/libexec/atomos-update): checks
and installs with a stand-in pacman, saying how far it got in status.json."""
import json
import os
import subprocess
import sys
import tempfile
import textwrap
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[1]
HELPER = PROJECT / 'system/overlay/usr/libexec/atomos-update'

# A pacman that knows two packages to upgrade, downloads them into the cache
# and installs them, as pacman -Sy/-Sup/-Suw/-Su/-Q print it.
PACMAN = textwrap.dedent('''\
    #!/usr/bin/env python3
    import os, sys, time
    args = sys.argv[1:]
    cache = os.environ['ATOMOS_PACMAN_CACHE']
    calls = os.environ['CALLS']
    open(calls, 'a').write(' '.join(args) + '\\n')
    installed = os.environ.get('INSTALLED', '1.0.12-1')
    if args[:2] == ['-Q', 'omarchy-a']:
        state = os.path.join(os.path.dirname(calls), 'upgraded')
        print('omarchy-a', '1.0.13-1' if os.path.exists(state) else installed); sys.exit(0)
    if args[0] == '-Sy':
        sys.exit(int(os.environ.get('SYNC_FAILS', '0')))
    if args[0] in ('-Sup', '-Suup'):
        if os.environ.get('NOTHING'): sys.exit(0)
        print('omarchy-a\\t1.0.13-1\\thttps://x/omarchy-a-1.0.13-1-aarch64.pkg.tar.zst\\t3000')
        print('labwc\\t0.9.2-1\\thttps://x/labwc-0.9.2-1-aarch64.pkg.tar.zst\\t1000')
        sys.exit(0)
    if args[0] in ('-Suw', '-Suuw'):
        for name, size in (('omarchy-a-1.0.13-1-aarch64.pkg.tar.zst', 3000), ('labwc-0.9.2-1-aarch64.pkg.tar.zst', 1000)):
            open(os.path.join(cache, name), 'wb').write(b'x' * size)
        # A charger plugged in while it downloads.
        if os.environ.get('CHARGE_TO'):
            open(os.environ['CAPACITY'], 'w').write(os.environ['CHARGE_TO'] + '\\n')
        sys.exit(0)
    if args[0] in ('-Su', '-Suu'):
        print('upgrading omarchy-a...'); print('upgrading labwc...')
        print(':: Running post-transaction hooks...')
        if os.environ.get('INSTALL_FAILS'):
            print('error: failed to commit transaction (conflicting files)'); sys.exit(1)
        open(os.path.join(os.path.dirname(calls), 'upgraded'), 'w').close()
        sys.exit(0)
    sys.exit(3)
''')


class Update(unittest.TestCase):
    def run_helper(self, command, battery=80, state='Discharging', **env):
        root = Path(self.temporary.name)
        power = root / 'power/BAT0'
        power.mkdir(parents=True, exist_ok=True)
        (power / 'type').write_text('Battery\n')
        (power / 'capacity').write_text(f'{battery}\n')
        (power / 'status').write_text(state + '\n')
        environment = dict(os.environ, ATOMOS_UPDATE_RUN=str(root / 'run'), ATOMOS_UPDATE_DB=str(root / 'db'),
                           ATOMOS_UPDATE_LOG=str(root / 'log'), ATOMOS_PACMAN=str(self.pacman),
                           ATOMOS_PACMAN_CACHE=str(root / 'cache'), ATOMOS_PACMAN_DB=str(root / 'pacmandb'),
                           ATOMOS_POWER_SUPPLY=str(root / 'power'), ATOMOS_PACMAN_CONF=str(root / 'pacman.conf'),
                           ATOMOS_UPDATE_INHIBIT='0', ATOMOS_UPDATE_WAIT_POLL='0.2',
                           ATOMOS_ABOUT=str(root / 'about.json'), CAPACITY=str(power / 'capacity'),
                           CALLS=str(root / 'calls'), **env)
        result = subprocess.run([sys.executable, str(HELPER), command], capture_output=True, text=True,
                                env=environment, timeout=60)
        status = json.loads((root / 'run/status.json').read_text()) if (root / 'run/status.json').exists() else {}
        return result, status

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        root = Path(self.temporary.name)
        (root / 'cache').mkdir()
        (root / 'pacmandb/local').mkdir(parents=True)
        self.pacman = root / 'pacman'
        self.pacman.write_text(PACMAN)
        self.pacman.chmod(0o755)

    def tearDown(self):
        self.temporary.cleanup()

    def test_a_check_says_what_is_new_without_touching_the_systems_databases(self):
        result, status = self.run_helper('check')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(status['state'], 'available')
        self.assertEqual(status['installed'], '1.0.12-1')
        self.assertEqual(status['version'], '1.0.13-1')
        self.assertEqual((status['packages'], status['download']), (2, 4000))
        calls = Path(self.temporary.name, 'calls').read_text()
        self.assertIn('--dbpath', calls.splitlines()[0])

    def test_a_check_with_nothing_new_says_so(self):
        _, status = self.run_helper('check', NOTHING='1')
        self.assertEqual(status['state'], 'current')

    def test_no_network_is_said_not_failed(self):
        _, status = self.run_helper('check', SYNC_FAILS='1')
        self.assertEqual(status['state'], 'offline')

    def test_install_downloads_installs_and_says_what_comes_next(self):
        result, status = self.run_helper('install')
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertEqual(status['state'], 'installed')
        self.assertTrue(status['live'])
        # The compositor is from the next start; the desktop is applied live.
        self.assertEqual(status['nextStart'], ['labwc'])
        calls = Path(self.temporary.name, 'calls').read_text()
        self.assertIn('-Su --noconfirm --noprogressbar --overwrite /usr/share/omarchy/*', calls)

    def calls(self):
        path = Path(self.temporary.name, 'calls')
        return path.read_text() if path.exists() else ''

    def test_a_low_battery_downloads_then_waits_to_install(self):
        result, status = self.run_helper('install', battery=20, ATOMOS_UPDATE_WAIT_MAX='0.5')
        self.assertEqual(result.returncode, 0, result.stderr)
        # Downloaded (Settings' tick), not installed: Install goes on from here.
        self.assertEqual(status['state'], 'battery')
        self.assertTrue(status['ready'])
        self.assertIn('-Suw', self.calls())
        self.assertNotIn('-Su --noconfirm', self.calls())

    def test_a_downloaded_update_installs_once_the_charge_is_above_20_percent(self):
        result, status = self.run_helper('install', battery=12, CHARGE_TO='21', ATOMOS_UPDATE_WAIT_MAX='30')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(status['state'], 'installed')
        self.assertIn('-Su --noconfirm', self.calls())

    def test_while_charging_above_10_percent_is_enough(self):
        result, status = self.run_helper('install', battery=11, state='Charging', ATOMOS_UPDATE_WAIT_MAX='0.5')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(status['state'], 'installed')
        result, status = self.run_helper('install', battery=10, state='Charging', ATOMOS_UPDATE_WAIT_MAX='0.5')
        self.assertEqual(status['state'], 'battery')

    def test_a_name_is_the_release_never_a_build(self):
        import importlib.machinery, importlib.util
        loader = importlib.machinery.SourceFileLoader('atomos_update_names', str(HELPER))
        spec = importlib.util.spec_from_loader(loader.name, loader)
        update = importlib.util.module_from_spec(spec)
        loader.exec_module(update)
        about = {'name': 'Hydrogen'}
        self.assertEqual(update.base_version('1.1.0.r4.g1322c9b-1'), '1.1.0')
        # GitHub's own name for the release, when it has one.
        self.assertEqual(update.release_name('1.1.2-1', about, {'tag': 'v1.1.2', 'name': 'atomOS Hydrogen 1.1.2'}),
                         'atomOS Hydrogen 1.1.2')
        # A release named by its tag, an unpublished one, and a build of main.
        self.assertEqual(update.release_name('1.1.0-1', about, {'tag': 'v1.1.0', 'name': 'v1.1.0'}), 'atomOS Hydrogen 1.1.0')
        self.assertEqual(update.release_name('1.1.2-1', about, {'tag': 'v1.1.1', 'name': 'atomOS Hydrogen 1.1.1'}),
                         'atomOS Hydrogen 1.1.2')
        self.assertEqual(update.release_name('1.1.0.r4.g1322c9b-1', about, {'tag': 'v1.1.0', 'name': 'atomOS Hydrogen 1.1.0'}),
                         'atomOS Hydrogen 1.1.0')
        self.assertNotIn('build', update.release_name('1.1.0.r4.g1322c9b-1', about, {}))

    def test_a_failed_install_keeps_pacmans_words(self):
        result, status = self.run_helper('install', INSTALL_FAILS='1')
        self.assertEqual(result.returncode, 1)
        self.assertEqual(status['state'], 'failed')
        self.assertIn('conflicting files', status['message'])
        # Settings says it in a sentence; the words stay for Verbose Errors.
        self.assertEqual(status['reason'], 'conflict')


if __name__ == '__main__':
    unittest.main()
