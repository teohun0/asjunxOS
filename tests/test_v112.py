"""atomOS Hydrogen 1.1.2: Settings' new places, CryoPreserve, Wi-Fi that
stays, free widget placement, Tutorials' previews and local Read more,
What's New, and what atomOS now ships itself (Material Symbols, app icons)."""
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
from unittest import mock

PROJECT = Path(__file__).resolve().parents[1]
SHELL = PROJECT / 'desktop/shell'
SHARE = PROJECT / 'system/overlay/usr/share/atomos'
LIBEXEC = PROJECT / 'system/overlay/usr/libexec'
LANGS = ('en', 'zh-CN', 'ms', 'ta')


def load(path, name):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    spec = importlib.util.spec_from_loader(name, loader)
    module = importlib.util.module_from_spec(spec)
    loader.exec_module(module)
    return module


@unittest.skipUnless(shutil.which('node'), 'node is required for the Settings layout')
class SettingsPlaces(unittest.TestCase):
    def sections(self):
        out = subprocess.run(['node', '-e', 'console.log(JSON.stringify(require(process.argv[1]).SECTIONS))',
                              str(SHELL / 'shell/settings/SettingsLayout.js')], capture_output=True, text=True)
        self.assertEqual(out.returncode, 0, out.stderr)
        return {s['id']: s for s in json.loads(out.stdout)}

    def rows(self, section):
        return [r for g in section['groups'] for r in g['rows']]

    def test_credits_are_in_about_and_troubleshooting_in_developers_only(self):
        sections = self.sections()
        self.assertTrue(any(r.get('page') == 'credits' for r in self.rows(sections['about'])))
        self.assertFalse(any(r.get('page') == 'credits' for r in self.rows(sections['update'])))
        developer = [g['label'] for g in sections['developers']['groups']]
        self.assertIn('settings.troubleshoot', developer)
        self.assertIn('settings.debug', developer)
        for sid, section in sections.items():
            if sid == 'developers':
                continue
            labels = [g['label'] for g in section['groups']]
            self.assertNotIn('settings.troubleshoot', labels, sid)
            self.assertNotIn('settings.debug', labels, sid)
        entries = [r.get('entry') for r in self.rows(sections['developers'])]
        for entry in ('update.process', 'update.config', 'update.hardware'):
            self.assertIn(entry, entries)
        toggles = [r.get('toggle', [None])[0] for r in self.rows(sections['developers'])]
        self.assertIn('trigger.toggle.verbose-errors-on', toggles)

    def test_no_channel_anywhere(self):
        # atomOS updates from main alone: no Channel row, no menu entry.
        sections = self.sections()
        for section in sections.values():
            for row in self.rows(section):
                self.assertNotIn('channel', json.dumps(row))
        self.assertNotIn('"update.channel"', (SHELL / 'default/omarchy/omarchy-menu.jsonc').read_text())

    def test_whats_new_opens_from_software_update(self):
        rows = self.rows(self.sections()['update'])
        self.assertTrue(any(r.get('run') == '/usr/libexec/atomos-whats-new' for r in rows))


class Strings(unittest.TestCase):
    KEYS = ('update.waiting', 'update.waitingDetail', 'update.downloaded', 'update.batteryLowInstall',
            'update.downloadNow', 'update.installNow', 'settings.aboutBuild', 'settings.verboseErrors',
            'settings.whatsNew', 'errors.reloadTitle', 'errors.reloadBody', 'cryo.charge', 'cryo.level') + tuple(
        'update.reason.' + r for r in ('network', 'space', 'conflict', 'dependency', 'damaged', 'busy', 'other'))

    def test_every_new_string_in_every_language(self):
        for lang in LANGS:
            words = json.loads((SHELL / f'default/i18n/{lang}/shell.json').read_text(encoding='utf-8'))
            for key in self.KEYS:
                self.assertTrue(words.get(key), f'{lang}: {key}')

    def test_cryopreserve_says_what_to_do(self):
        words = json.loads((SHELL / 'default/i18n/en/shell.json').read_text())
        self.assertEqual(words['cryo.charge'], 'Charge this iPad above 10% to disable CryoPreserve mode')

    def test_every_update_failure_reason_has_its_sentence(self):
        update = load(LIBEXEC / 'atomos-update', 'atomos_update_reasons')
        words = json.loads((SHELL / 'default/i18n/en/shell.json').read_text())
        for code, _ in update.REASONS:
            self.assertIn('update.reason.' + code, words)
        self.assertEqual(update.reason('error: failed retrieving file x from github.com'), 'network')
        self.assertEqual(update.reason('error: Partition / too full: not enough free disk space'), 'space')
        self.assertEqual(update.reason('something new'), 'other')


class SoftwareUpdateNames(unittest.TestCase):
    def test_no_build_numbers_on_screen(self):
        for path in ('shell/settings/OsCard.qml', 'shell/atom/Updates.qml'):
            self.assertNotIn('(build ', (SHELL / path).read_text(), path)

    def test_releases_are_named_by_their_element(self):
        workflow = (PROJECT / '.github/workflows/build.yml').read_text()
        self.assertIn('title="atomOS ${element:-Hydrogen} ${TAG#v}"', workflow)
        self.assertNotIn('--title "$TAG"', workflow)


class CryoPreserve(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.root = Path(self.temporary.name)
        battery = self.root / 'power/BAT0'
        battery.mkdir(parents=True)
        (battery / 'type').write_text('Battery\n')
        self.capacity = battery / 'capacity'
        self.capacity.write_text('50\n')
        env = {'ATOMOS_POWER_SUPPLY': str(self.root / 'power'), 'XDG_RUNTIME_DIR': str(self.root / 'run'),
               'ATOMOS_CRYO_DRY': '1'}
        with mock.patch.dict(os.environ, env):
            self.cryo = load(LIBEXEC / 'atomos-cryo', 'atomos_cryo_test')
        quiet = mock.patch.object(self.cryo, 'log')
        quiet.start()
        self.addCleanup(quiet.stop)

    def tearDown(self):
        self.temporary.cleanup()

    def test_on_at_five_percent_off_only_above_ten(self):
        decide = self.cryo.decide
        self.assertFalse(decide(6, False))
        self.assertTrue(decide(5, False))
        self.assertTrue(decide(10, True))
        self.assertFalse(decide(11, True))
        self.assertFalse(decide(None, False))

    def test_a_low_battery_freezes_and_a_charged_one_thaws(self):
        self.capacity.write_text('4\n')
        frozen, level = self.cryo.step(False)
        self.assertTrue(frozen)
        self.assertEqual(level, 4)
        self.assertTrue(self.cryo.MARKER.exists())
        self.assertEqual(self.cryo.CAP.read_text().strip(), '1')
        saved = json.loads(self.cryo.SAVED.read_text())
        self.assertIn('wifi', saved)
        self.capacity.write_text('10\n')
        self.assertTrue(self.cryo.step(True)[0])
        self.capacity.write_text('11\n')
        frozen, _ = self.cryo.step(True)
        self.assertFalse(frozen)
        self.assertFalse(self.cryo.MARKER.exists())
        self.assertFalse(self.cryo.SAVED.exists())
        self.assertFalse(self.cryo.CAP.exists())

    def test_the_session_starts_it_and_the_shell_draws_it(self):
        autostart = (SHELL / 'default/labwc/autostart').read_text()
        self.assertIn('/usr/libexec/atomos-cryo', autostart)
        view = (SHELL / 'shell/atom/Cryo.qml').read_text()
        self.assertIn('"ac_unit"', view)
        self.assertIn('WlrKeyboardFocus.Exclusive', view)
        self.assertIn('target: "atom.cryo"', view)
        self.assertIn('Cryo {}', (SHELL / 'shell/shell.qml').read_text())


class WifiThatStays(unittest.TestCase):
    def setUp(self):
        self.saver = load(LIBEXEC / 'atomos-wifi-saver', 'atomos_wifi_saver_test')

    def test_a_connection_on_its_way_is_not_lost(self):
        for line, state in (('wifi:connected', 'connected'), ('wifi:connecting (getting IP configuration)', 'connecting'),
                            ('wifi:disconnected', ''), ('wifi:unavailable', '')):
            with mock.patch.object(self.saver, 'nmcli', return_value='ethernet:unmanaged\n' + line + '\n'):
                self.assertEqual(self.saver.wifi_state(), state, line)

    def test_a_grace_before_the_radio_rests(self):
        self.assertGreaterEqual(self.saver.GRACE, 60)

    def test_networkmanager_keeps_power_saving_and_random_scans_off(self):
        conf = (PROJECT / 'system/overlay/etc/NetworkManager/conf.d/61-atomos-wifi.conf').read_text()
        self.assertRegex(conf, r'(?m)^wifi\.powersave = 2$')
        self.assertRegex(conf, r'(?m)^wifi\.scan-rand-mac-address = no$')


@unittest.skipUnless(shutil.which('node'), 'node is required for the widget placement')
class WidgetPlacement(unittest.TestCase):
    def run_node(self, body):
        script = ("const assert = require('node:assert/strict');"
                  "const P = require(process.argv[1]);" + body)
        out = subprocess.run(['node', '-e', script, str(SHELL / 'shell/atom/WidgetPlacement.js')],
                             capture_output=True, text=True)
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_widgets_stay_where_put_and_new_ones_take_a_free_spot(self):
        self.run_node(r'''
const spots = P.layout([{size: 'small'}, {size: 'medium'}, {size: 'small', x: 1, y: 1}], 1300, 900, 164, 16);
assert.deepEqual(spots[2], {x: 1136, y: 736, w: 164, h: 164});
const overlap = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
assert.ok(!overlap(spots[0], spots[1]) && !overlap(spots[0], spots[2]) && !overlap(spots[1], spots[2]));
// Kept as shares of the room: the same corner after a turn.
const at = P.share(1136, 736, 164, 164, 1300, 900);
assert.deepEqual(at, {x: 1, y: 1});
const turned = P.layout([{size: 'small', x: at.x, y: at.y}], 900, 1300, 164, 16)[0];
assert.deepEqual([turned.x, turned.y], [736, 1136]);
// Let go outside the room: kept inside it.
assert.deepEqual(P.share(-50, 5000, 164, 164, 1300, 900), {x: 0, y: 1});
''')

    def test_the_home_screen_places_freely(self):
        self.assertIn('free: true', (SHELL / 'shell/atom/HomeWidgets.qml').read_text())
        self.assertIn('function move(', (SHELL / 'shell/atom/Widgets.qml').read_text())


class WidgetFigures(unittest.TestCase):
    def test_proc_is_read_by_a_process_not_a_fileview(self):
        # A FileView read /proc's files as empty: the processor and memory stayed at "–".
        for path in SHELL.joinpath('shell').rglob('*.qml'):
            text = path.read_text()
            self.assertNotRegex(text, r'FileView\s*\{[^}]*path:\s*"/proc/', path.name)
        self.assertIn('ProcSample', (SHELL / 'shell/atom/widgets/WidgetStats.qml').read_text())
        self.assertIn('ProcSample', (SHELL / 'shell/plugins/atom-bar/Stats.qml').read_text())


class Tutorials(unittest.TestCase):
    def setUp(self):
        self.tutorials = load(LIBEXEC / 'atomos-tutorials', 'atomos_tutorials_test')
        self.lessons = json.loads((SHARE / 'tutorials/lessons.json').read_text(encoding='utf-8'))['lessons']
        self.articles = json.loads((SHARE / 'tutorials/read-more.json').read_text(encoding='utf-8'))['articles']

    def test_every_lesson_in_every_language_with_a_live_preview(self):
        self.assertGreaterEqual(len(self.lessons), 10)
        for lesson in self.lessons:
            for lang in LANGS:
                self.assertTrue(lesson[lang]['title'] and lesson[lang]['text'], f"{lesson['id']} {lang}")
            preview = lesson['preview']
            if 'clips' in preview:
                for clip in preview['clips']:
                    self.assertTrue((SHARE / 'gestures' / (clip + '.jpg')).is_file(), clip)
                    self.assertTrue((SHARE / 'gestures' / (clip + '.json')).is_file(), clip)
            else:
                self.assertIn(preview['draw'], self.tutorials.DRAW, lesson['id'])

    def test_lessons_say_what_atomos_does_now(self):
        english = ' '.join(lesson['en']['text'] for lesson in self.lessons)
        self.assertNotIn('Channel', english)
        self.assertNotIn('Settings › General', english)

    def test_read_more_is_on_the_ipad(self):
        self.assertGreaterEqual(len(self.articles), 3)
        for article in self.articles:
            for lang in LANGS:
                self.assertTrue(article[lang]['title'], f"{article['id']} {lang}")
                self.assertTrue(article[lang]['body'], f"{article['id']} {lang}")
        source = (LIBEXEC / 'atomos-tutorials').read_text()
        self.assertNotIn('xdg-open http', source)
        self.assertNotRegex(json.dumps(self.articles), r'https?://')

    def test_every_drawn_preview_draws(self):
        try:
            import cairo
        except ImportError:
            self.skipTest('pycairo is not installed here')
        surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, 320, 220)
        for name in self.tutorials.DRAW:
            for dark in (False, True):
                for t in (0.0, 0.15, 0.33, 0.5, 0.66, 0.8, 0.95, 0.999):
                    self.tutorials.draw_scene(cairo.Context(surface), name, 320, 220, t, dark)


class WhatsNew(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        with mock.patch.dict(os.environ, {'XDG_STATE_HOME': self.temporary.name, 'ATOMOS_SHARE': str(SHARE)}):
            self.app = load(LIBEXEC / 'atomos-whats-new', 'atomos_whats_new_test')

    def tearDown(self):
        self.temporary.cleanup()

    def test_each_release_in_every_language(self):
        releases = json.loads((SHARE / 'whats-new.json').read_text(encoding='utf-8'))['releases']
        self.assertIn('1.1.2', [release['version'] for release in releases])
        for release in releases:
            for item in release['items']:
                self.assertRegex(item['icon'], r'^[a-z0-9_]+$')
                for lang in LANGS:
                    self.assertTrue(item[lang]['title'] and item[lang]['text'])

    def test_after_an_update_once_from_settings_always(self):
        newest = json.loads((SHARE / 'whats-new.json').read_text(encoding='utf-8'))['releases'][0]['version']
        self.assertEqual(self.app.to_show(True)['version'], newest)
        self.app.mark_shown(newest)
        self.assertIsNone(self.app.to_show(True))
        self.assertEqual(self.app.to_show(False)['version'], newest)

    def test_an_update_in_use_opens_it(self):
        self.assertIn('/usr/libexec/atomos-whats-new --after-update', (SHELL / 'bin/atomos-update-apply').read_text())


class Shipped(unittest.TestCase):
    def test_material_symbols_ships_with_atomos(self):
        font = PROJECT / 'system/overlay/usr/share/fonts/atomos/MaterialSymbolsRounded-Regular.ttf'
        self.assertGreater(font.stat().st_size, 500000)
        data = font.read_bytes()
        self.assertIn('Material Symbols Rounded'.encode('utf-16-be'), data)
        self.assertIn('Apache License', (PROJECT / 'system/overlay/usr/share/licenses/atomos-material-symbols/LICENSE').read_text())

    def test_app_icons_ship_drawn(self):
        install = (PROJECT / 'desktop/install-tree').read_text()
        self.assertIn('usr/share/atomos/icons/$look', install)
        self.assertIn('usr/share/icons/hicolor/scalable/apps/$name', install)
        self.assertIn('shipped=${ATOMOS_SHIPPED_ICONS:-/usr/share/atomos/icons}',
                      (SHELL / 'bin/omarchy-theme-set-icons').read_text())
        # Every template's keys are colours both looks have.
        for theme in ('neo-brutal', 'neo-brutal-dark'):
            colours = set(re.findall(r'(?m)^([a-z_0-9]+)\s*=', (PROJECT / f'desktop/atom-themes/{theme}/colors.toml').read_text()))
            for template in (PROJECT / 'desktop/icons/material').glob('*.svg.tpl'):
                keys = set(re.findall(r'\{\{\s*([a-z_0-9]+)\s*\}\}', template.read_text()))
                self.assertLessEqual(keys, colours, f'{theme}: {template.name}')


class Screens(unittest.TestCase):
    def test_the_lock_screen_carries_no_name(self):
        view = (SHELL / 'shell/plugins/lock/LockView.qml').read_text()
        self.assertNotIn('wordmark', view)

    def test_credits_atomos_opens_atomprojects(self):
        credits = json.loads((SHARE / 'credits.json').read_text())
        self.assertEqual(credits[0]['group'], 'atomOS')
        self.assertEqual(credits[0]['link'], 'atomprojects.vercel.app/projects')
        self.assertEqual(credits[0]['items'][0]['link'], 'atomprojects.vercel.app/projects')

    def test_the_wallpaper_waits_for_the_screens_new_shape(self):
        web = (LIBEXEC / 'asjunx-web').read_text()
        self.assertIn('def follow_rotation(self):', web)
        self.assertIn('if not renderer.laid_out():', web)

    def test_apps_pop_up_from_their_icon(self):
        self.assertIn('LaunchZoom {', (SHELL / 'shell/shell.qml').read_text())
        self.assertIn('signal launched(', (SHELL / 'shell/services/AppLibrary.qml').read_text())


if __name__ == '__main__':
    unittest.main()
