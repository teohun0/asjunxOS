"""atomOS Hydrogen 1.1.4: Pholders, Home twice, the update's bar and password window, the battery
(powerd's backoff, busy devices, what sleep costs), the website wallpaper (turns, put away while
covered), Firefox's typed text, apps hibernating in the background, notifications that drop in,
the Light/Dark cross-fade, and Widgets gone."""
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import unittest

PROJECT = Path(__file__).resolve().parents[1]
SHELL = PROJECT / 'desktop/shell'
QML = SHELL / 'shell'
LIBEXEC = PROJECT / 'system/overlay/usr/libexec'
SHARE = PROJECT / 'system/overlay/usr/share/atomos'
LANGS = ('en', 'zh-CN', 'ms', 'ta')


def load(name, path):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(module)
    return module


def stub(folder, name, body):
    path = Path(folder) / name
    path.write_text('#!/bin/sh\n' + body)
    path.chmod(0o755)


class HomeTwice(unittest.TestCase):
    """Two presses by the button's own times, however late each copy of the script starts."""

    def press(self, env, at):
        return subprocess.Popen(['bash', str(SHELL / 'bin/omarchy-home-button')],
                                env={**env, 'ATOMOS_HOME_AT': str(at)}, stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL)

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        (root / 'bin').mkdir()
        (root / 'run').mkdir()
        self.calls = root / 'calls'
        stub(root / 'bin', 'omarchy-shell', 'case "$*" in "lock status") echo \'{"secure":false}\' ;; '
                                            '*) echo "shell $*" >> "$CALLS" ;; esac\n')
        stub(root / 'bin', 'labwc', 'echo "labwc $*" >> "$CALLS"\n')
        self.env = {'PATH': f'{root}/bin:/usr/bin:/bin', 'XDG_RUNTIME_DIR': str(root / 'run'),
                    'CALLS': str(self.calls), 'HOME': str(root)}

    def calls_made(self):
        return self.calls.read_text().splitlines() if self.calls.exists() else []

    def test_two_presses_close_together_open_the_overview_only(self):
        now = int(time.time() * 1000)
        first = self.press(self.env, now)
        time.sleep(0.05)
        second = self.press(self.env, now + 250)
        first.wait(10)
        second.wait(10)
        self.assertEqual(self.calls_made(), ['labwc --overview'])

    def test_one_press_goes_home(self):
        self.press(self.env, int(time.time() * 1000)).wait(10)
        self.assertEqual(self.calls_made(), ['shell omarchy.dock home'])

    def test_presses_far_apart_are_two_single_presses(self):
        now = int(time.time() * 1000)
        self.press(self.env, now).wait(10)
        self.press(self.env, now + 900).wait(10)
        self.assertEqual(self.calls_made(), ['shell omarchy.dock home'] * 2)

    def test_powerd_hands_over_when_the_button_came_up(self):
        powerd = (LIBEXEC / 'omarchy-powerd').read_text()
        self.assertIn("env = {'ATOMOS_HOME_AT':", powerd)
        self.assertIn('double_ms=400', (SHELL / 'bin/omarchy-home-button').read_text())


class Pholders(unittest.TestCase):
    def run_prepare(self, pictures):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            (home / 'bin').mkdir()
            stub(home / 'bin', 'xdg-user-dir', f'echo "{pictures(home)}"\n')
            stub(home / 'bin', 'xdg-user-dirs-update', 'echo "$*" >> "$HOME/set"\n')
            env = {'PATH': f'{home}/bin:/usr/bin:/bin', 'HOME': str(home)}
            subprocess.run([str(LIBEXEC / 'atomos-warehouse'), '--prepare'], env=env, check=True, timeout=10)
            self.assertTrue((home / 'Pictures/Pholders').is_dir())
            return (home / 'set').read_text().splitlines() if (home / 'set').exists() else [], home

    def test_pictures_and_videos_become_pholders_from_the_defaults(self):
        calls, home = self.run_prepare(lambda home: home / 'Pictures')
        self.assertEqual(calls, [f'--set PICTURES {home}/Pictures/Pholders', f'--set VIDEOS {home}/Pictures/Pholders'])

    def test_a_folder_the_user_chose_stays(self):
        calls, _ = self.run_prepare(lambda home: home / 'Photos')
        self.assertEqual(calls, [])

    def test_screenshots_go_there_and_old_ones_move(self):
        shot = (SHELL / 'bin/omarchy-capture-screenshot').read_text()
        self.assertIn('$HOME/Pictures/Pholders}}', shot)
        migration = (SHELL / 'migrations/1796990400.sh').read_text()
        self.assertIn('atomos-warehouse --prepare', migration)
        self.assertIn('Screenshots/screenshot-*.png', migration)
        self.assertIn('atomos-warehouse --prepare', (SHELL / 'default/labwc/autostart').read_text())


class SoftwareUpdate(unittest.TestCase):
    def test_install_goes_through_sudo_and_atomos_password_window(self):
        for path in (QML / 'settings/SoftwareUpdatePage.qml', QML / 'atom/Updates.qml'):
            text = path.read_text()
            self.assertNotIn('"pkexec"', text, path.name)
            self.assertIn('"SUDO_ASKPASS=/usr/libexec/atomos-askpass"', text, path.name)
            self.assertIn('"ATOMOS_AUTH_COMMAND=os.atomos.update.install"', text, path.name)
            self.assertIn('"sudo", "-A", "/usr/libexec/atomos-update-start"', text, path.name)
        agent = (QML / 'plugins/polkit/PolkitAgent.qml').read_text()
        self.assertIn('askCommand.indexOf("os.atomos.") === 0 ? askCommand : "atomos.sudo"', agent)

    def test_the_button_becomes_the_bar_with_the_time_left(self):
        page = (QML / 'settings/SoftwareUpdatePage.qml').read_text()
        self.assertIn('readonly property bool asBar: page.working', page)
        self.assertIn('width: asBar ? parent.width :', page)
        self.assertIn('page.etaText', page)
        self.assertNotIn('id: bar\n', page)
        for lang in LANGS:
            strings = json.loads((SHELL / f'default/i18n/{lang}/shell.json').read_text(encoding='utf-8'))
            for key in ('update.etaEstimating', 'update.etaLessMinute', 'update.etaMinutes', 'update.etaHours',
                        'update.notStarted'):
                self.assertTrue(strings.get(key), (lang, key))
            self.assertIn('%1', strings['update.etaMinutes'])
            self.assertIn('%2', strings['update.etaHours'])


class Battery(unittest.TestCase):
    def setUp(self):
        self.powerd = load('omarchy_powerd_114', LIBEXEC / 'omarchy-powerd')

    def test_the_backoff_starts_short_and_grows_to_ten_minutes(self):
        self.assertEqual([self.powerd.backoff_seconds(n) for n in range(1, 7)], [120, 240, 480, 600, 600, 600])

    def test_backoffs_count_and_end_with_a_sleep(self):
        from test_powerd import asleep, powerd as loaded
        machine = asleep()
        for _ in range(loaded.ABORTS_BEFORE_DARK):
            machine.handle('sleep-aborted')
            machine.handle('settle')
        self.assertEqual(machine.backoffs, 1)
        for _ in range(6):
            machine.handle('sleep-aborted')
            machine.handle('settle')
        self.assertEqual(machine.backoffs, loaded.BACKOFF_STEPS)
        machine.handle('sleep-ended')
        self.assertEqual(machine.backoffs, 0)

    def test_battery_level_and_busy_devices(self):
        with tempfile.TemporaryDirectory() as tmp:
            supplies = Path(tmp)
            for name, kind, level in (('ac', 'Mains', None), ('bq27540', 'Battery', '47')):
                (supplies / name).mkdir()
                (supplies / name / 'type').write_text(kind + '\n')
                if level:
                    (supplies / name / 'capacity').write_text(level + '\n')
            self.assertEqual(self.powerd.battery_level(supplies), 47)
            self.assertIsNone(self.powerd.battery_level(supplies / 'none'))
            self.assertEqual(self.powerd.device_holders('-'), [])
            self.assertEqual(self.powerd.device_holders('205a00000.isp', sysfs=Path(tmp) / 'nothing'), [])
        powerd = (LIBEXEC / 'omarchy-powerd').read_text()
        self.assertIn("charge = f' battery={before}->{after}'", powerd)
        self.assertIn("busy: held open by", powerd)

    def test_the_report_says_what_sleep_costs(self):
        report = load('atomos_battery_report_114', SHELL / 'bin/atomos-battery-report')
        text = ('sleep-ended result=slept seconds=7200.0 wakeup_irq=none end=logind awake=1.0 battery=96->88\n'
                'sleep-ended result=aborted seconds=2.7 wakeup_irq=none end=logind awake=2.7 battery=88->88\n'
                'sleep-ended result=slept seconds=3600.0 wakeup_irq=none end=logind awake=1.0 battery=88->84\n')
        self.assertEqual(report.sleep_charge(text), (12.0, 3.0, 2))
        self.assertIsNone(report.sleep_charge('sleep-ended result=slept seconds=5.0 wakeup_irq=none\n'))


class Wallpaper(unittest.TestCase):
    def test_turns_drop_the_old_frame_and_the_layout_is_never_seen(self):
        web = (LIBEXEC / 'asjunx-web').read_text()
        self.assertIn('self.page.view.set_opacity(0.0)', web)
        self.assertIn("window.asjunx-renderer { background: none; }", web)
        self.assertIn('on_turning=self.drop_frame', web)
        self.assertIn('picture.set_paintable(None)', web)

    def test_the_page_is_put_away_while_covered(self):
        web = (LIBEXEC / 'asjunx-web').read_text()
        self.assertIn('PARK_SECONDS = 30', web)
        self.assertIn('self.view.terminate_web_process()', web)
        self.assertIn('if self.parked:\n                return  # put away on purpose', web)
        self.assertIn('IDLE_FRAME_SECONDS = 600', web)


class Firefox(unittest.TestCase):
    def test_frames_are_handed_over_whole_on_the_processor(self):
        cfg = (PROJECT / 'desktop/configuration/firefox.cfg').read_text()
        block = cfg[cfg.index('if (getenv("ATOMOS_WEB_RENDERER") == "cpu")'):]
        block = block[:block.index('\n}\n')]
        self.assertIn('defaultPref("gfx.webrender.max-partial-present-rects", 0);', block)
        self.assertIn('defaultPref("gfx.webrender.software.opengl", false);', block)


class Hibernation(unittest.TestCase):
    TOOL = LIBEXEC / 'atomos-hibernate'

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        root = Path(self.tmp.name)
        (root / 'bin').mkdir()
        self.calls = root / 'calls'
        self.cgroup = root / 'cgroup'
        for unit, pid in (('app-firefox-1a2b3c4d.scope', 4001), ('app-atomos\\x2dmusic-0000beef.scope', 4002),
                          ('app-atomos\\x2dwarehouse-12345678.scope', 4003)):
            group = self.cgroup / 'user.slice/app.slice' / unit
            group.mkdir(parents=True)
            (group / 'cgroup.procs').write_text(f'{pid}\n')
            (group / 'memory.current').write_text('104857600\n')
            (group / 'memory.reclaim').write_text('')
        (root / 'units').write_text(''.join(f'{unit} loaded active running\n' for unit in
                                            ('app-firefox-1a2b3c4d.scope', 'app-atomos\\x2dmusic-0000beef.scope',
                                             'app-atomos\\x2dwarehouse-12345678.scope')))
        stub(root / 'bin', 'systemctl', f'''case "$*" in
  *list-units*) cat "{root}/units" ;;
  *"show -p ControlGroup"*) for a; do u=$a; done; echo "/user.slice/app.slice/$u" ;;
  *) echo "$*" >> "$CALLS" ;;
esac
''')
        stub(root / 'bin', 'pactl', 'echo \'[{"corked": false, "properties": {"application.process.id": "4002"}}]\'\n')
        self.env = {'PATH': f'{root}/bin:/usr/bin:/bin', 'CALLS': str(self.calls), 'XDG_RUNTIME_DIR': str(root),
                    'ATOMOS_CGROUP_ROOT': str(self.cgroup)}

    def run_tool(self, *args):
        subprocess.run([sys.executable, str(self.TOOL), *args], env=self.env, check=True, timeout=20)
        return self.calls.read_text().splitlines() if self.calls.exists() else []

    def test_a_background_app_is_frozen_and_its_memory_handed_over(self):
        self.assertEqual(self.run_tool('freeze', 'firefox.desktop', 'Firefox'),
                         ['--user freeze app-firefox-1a2b3c4d.scope'])
        reclaim = self.cgroup / 'user.slice/app.slice/app-firefox-1a2b3c4d.scope/memory.reclaim'
        self.assertEqual(reclaim.read_text(), '104857600')

    def test_its_command_finds_it_and_sound_keeps_an_app_running(self):
        self.assertEqual(self.run_tool('freeze', 'folio', 'atomos-warehouse'),
                         ['--user freeze app-atomos\\x2dwarehouse-12345678.scope'])
        self.calls.unlink()
        self.assertEqual(self.run_tool('freeze', 'atomos-music'), [])  # playing: left running

    def test_thaw_all_wakes_every_app(self):
        self.assertEqual(len(self.run_tool('thaw-all')), 3)

    def test_the_shell_keeps_three_awake(self):
        qml = (QML / 'atom/Hibernation.qml').read_text()
        self.assertIn('readonly property int awake: 3', qml)
        self.assertIn('"TerminalEmulator"', qml)
        self.assertIn('Hibernation { id: atomHibernation; dock: atomDock }', (QML / 'shell.qml').read_text())
        self.assertIn('shell.hibernation.wake(id)', (QML / 'atom/AtomDock.qml').read_text())
        self.assertTrue(os.access(self.TOOL, os.X_OK))


class Notifications(unittest.TestCase):
    def test_a_banner_arrives_as_a_drop_under_300_ms(self):
        toast = (QML / 'plugins/notifications/Toast.qml').read_text()
        self.assertIn('id: droplet', toast)
        self.assertIn('duration: Style.duration(290)', toast)
        self.assertIn('if (scene && String(scene.arriving) === String(row.key)) arrive()', toast)
        self.assertEqual(toast.count('onExitingChanged'), 1)
        service = (QML / 'plugins/notifications/Service.qml').read_text()
        self.assertIn('snap[key] = service.bannerLook', service)


class CrossFade(unittest.TestCase):
    def test_theme_switches_hold_a_still_and_release_it(self):
        manifest = json.loads((QML / 'plugins/fade/manifest.json').read_text())
        self.assertTrue(manifest['keepLoaded'])
        fade = (QML / 'plugins/fade/Fade.qml').read_text()
        self.assertIn('target: "fade"', fade)
        self.assertIn('ScreencopyView', fade)
        self.assertIn('mask: Region {}', fade)
        theme = (SHELL / 'bin/omarchy-theme-set').read_text()
        hold = theme.index('omarchy-shell -q fade hold')
        self.assertLess(hold, theme.index('omarchy-shell -q shell applyTheme'))
        self.assertIn('omarchy-shell -q fade release', theme[:hold])  # in the EXIT trap


class WidgetsGone(unittest.TestCase):
    def test_no_widget_is_left(self):
        for name in ('HomeWidgets.qml', 'Widgets.qml', 'WidgetGrid.qml', 'WidgetPlacement.js', 'widgets'):
            self.assertFalse((QML / 'atom' / name).exists(), name)
        for path in QML.rglob('*.qml'):
            text = path.read_text()
            for word in ('WidgetGrid', 'atom.widgets', 'shell.widgets', 'atom.addWidgets', 'HomeWidgets {'):
                self.assertNotIn(word, text, path)
        lessons = json.loads((SHARE / 'tutorials/lessons.json').read_text(encoding='utf-8'))['lessons']
        self.assertNotIn('widgets', [lesson['id'] for lesson in lessons])


class WhatsNew(unittest.TestCase):
    def test_114_comes_first_in_every_language(self):
        releases = json.loads((SHARE / 'whats-new.json').read_text(encoding='utf-8'))['releases']
        self.assertEqual(releases[0]['version'], '1.1.4')
        for item in releases[0]['items']:
            for lang in LANGS:
                self.assertTrue(item[lang]['title'] and item[lang]['text'], (item['icon'], lang))


if __name__ == '__main__':
    unittest.main()
