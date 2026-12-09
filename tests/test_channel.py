"""omarchy-channel: atomOS's one channel, main ([omarchy-a-nightly]), listed above [orchard]."""
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

PROJECT = Path(__file__).resolve().parents[1]
SCRIPT = PROJECT / 'desktop/shell/bin/omarchy-channel'

# pacman.conf as an image has it (system/assemble-rootfs), shortened.
CONF = '''[options]
Architecture = aarch64
SigLevel = Required DatabaseOptional

[orchard]
SigLevel = Optional TrustAll
Server = https://github.com/OrchardLinux/packages/releases/download/repo-$arch

[omarchy]
Server = https://pkgs.omarchy.org/stable/$arch

[core]
Include = /etc/pacman.d/mirrorlist
'''
NIGHTLY = '''[omarchy-a-nightly]
SigLevel = Optional TrustAll
Server = https://github.com/teohun0/asjunxOS/releases/download/pacman-nightly

'''


class Channel(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        self.conf, self.calls, bin = root / 'pacman.conf', root / 'calls', root / 'bin'
        self.conf.write_text(CONF)
        bin.mkdir()
        self.machine = 'aarch64'
        # The device's commands: sudo runs what it is given (and is recorded), pacman's wrapper only records.
        for name, body in (('sudo', 'echo "sudo $*" >> "$CALLS"\nexec "$@"'),
                           ('omarchy-update-pacman', 'echo "pacman $*" >> "$CALLS"'),
                           ('uname', 'echo "$MACHINE"')):
            (bin / name).write_text('#!/bin/sh\n' + body + '\n')
            (bin / name).chmod(0o755)
        self.env = {**os.environ, 'PATH': f'{bin}:{os.environ["PATH"]}', 'CALLS': str(self.calls),
                    'OMARCHY_PACMAN_CONF': str(self.conf)}

    def channel(self, *args):
        self.calls.write_text('')
        result = subprocess.run(['sh', str(SCRIPT), *args], env={**self.env, 'MACHINE': self.machine},
                                capture_output=True, text=True)
        return result.returncode, self.calls.read_text().splitlines()

    def pacman(self, calls):
        return [call for call in calls if call.startswith('pacman ')]

    def test_nightly_lists_the_channel_above_orchard_and_updates(self):
        code, calls = self.channel('nightly')
        self.assertEqual(code, 0)
        self.assertEqual(self.conf.read_text(), CONF.replace('[orchard]\n', NIGHTLY + '[orchard]\n'))
        self.assertEqual(self.pacman(calls), ['pacman -Syu'])
        self.assertTrue(any(call.startswith('sudo cp ') for call in calls))

    def test_nightly_twice_lists_it_once(self):
        self.channel('nightly')
        code, calls = self.channel('nightly')
        self.assertEqual(code, 0)
        self.assertEqual(self.conf.read_text().count('[omarchy-a-nightly]'), 1)
        # Nothing to change: no root write, only the update.
        self.assertEqual(calls, ['pacman -Syu'])

    def test_main_is_the_one_channel_and_the_old_names_lead_to_it(self):
        # atomOS has one channel, main ([omarchy-a-nightly]); "nightly",
        # "stable" and no name at all all list it, and nothing else.
        for args in ((), ('main',), ('nightly',), ('stable',)):
            with self.subTest(args=args):
                self.conf.write_text(CONF)
                code, calls = self.channel(*args)
                self.assertEqual(code, 0)
                self.assertEqual(self.conf.read_text(), CONF.replace('[orchard]\n', NIGHTLY + '[orchard]\n'))
                self.assertEqual(self.pacman(calls), ['pacman -Syu'])

    def test_a_tablet_on_releases_only_is_moved_to_main(self):
        stable = NIGHTLY.replace('omarchy-a-nightly', 'omarchy-a-stable').replace('pacman-nightly', 'pacman-stable')
        self.conf.write_text(CONF.replace('[orchard]\n', stable + '[orchard]\n'))
        code, calls = self.channel('main')
        self.assertEqual(code, 0)
        text = self.conf.read_text()
        self.assertNotIn('[omarchy-a-stable]', text)
        self.assertEqual(text, CONF.replace('[orchard]\n', NIGHTLY + '[orchard]\n'))

    def test_no_nightly_package_for_another_architecture(self):
        self.machine = 'armv7l'
        code, calls = self.channel('nightly')
        self.assertNotEqual(code, 0)
        self.assertEqual((calls, self.conf.read_text()), ([], CONF))

    def test_without_orchard_or_a_channel_nothing_changes(self):
        self.conf.write_text(CONF.replace('[orchard]', '[other]'))
        code, calls = self.channel('nightly')
        self.assertNotEqual(code, 0)
        self.assertEqual(calls, [])
        for args in (('beta',), ('main', 'stable')):
            with self.subTest(args=args):
                code, calls = self.channel(*args)
                self.assertEqual((code, calls), (2, []))

    def test_a_command_of_the_menu_s_kind(self):
        self.assertTrue(os.access(SCRIPT, os.X_OK))
        text = SCRIPT.read_text()
        self.assertTrue(text.startswith('#!/bin/sh\n'))
        self.assertRegex(text, r'(?m)^# omarchy:summary=')
        self.assertRegex(text, r'(?m)^# omarchy:requires-sudo=true$')


class PackageInstallMovesToMain(unittest.TestCase):
    # A tablet left on the releases-only channel is put on main by the
    # package's install script, in that channel's place.
    def run_install(self, conf, machine='aarch64'):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp, 'pacman.conf')
            path.write_text(conf)
            bin = Path(tmp, 'bin')
            bin.mkdir()
            (bin / 'uname').write_text(f'#!/bin/sh\necho {machine}\n')
            (bin / 'uname').chmod(0o755)
            script = (PROJECT / 'system/overlay/usr/lib/omarchy-a/package-install').read_text()
            # Only the channel's part: the rest needs a tablet.
            body = script[script.index('MAIN_SERVER='):script.index('post_install() {')]
            subprocess.run(['bash', '-c', body + '\none_channel'], check=True,
                           env={**os.environ, 'PATH': f'{bin}:{os.environ["PATH"]}', 'OMARCHY_PACMAN_CONF': str(path)})
            return path.read_text()

    def test_releases_only_becomes_main(self):
        stable = NIGHTLY.replace('omarchy-a-nightly', 'omarchy-a-stable').replace('pacman-nightly', 'pacman-stable')
        text = self.run_install(CONF.replace('[orchard]\n', stable + '[orchard]\n'))
        self.assertEqual(text, CONF.replace('[orchard]\n', NIGHTLY + '[orchard]\n'))

    def test_main_stays_as_it_is(self):
        conf = CONF.replace('[orchard]\n', NIGHTLY + '[orchard]\n')
        self.assertEqual(self.run_install(conf), conf)

    def test_a_32_bit_tablet_is_left_alone(self):
        stable = NIGHTLY.replace('omarchy-a-nightly', 'omarchy-a-stable').replace('pacman-nightly', 'pacman-stable')
        conf = CONF.replace('[orchard]\n', stable + '[orchard]\n')
        self.assertEqual(self.run_install(conf, 'armv7l'), conf)


if __name__ == '__main__':
    unittest.main()
