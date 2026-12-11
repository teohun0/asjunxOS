# Windows programs on atomOS (Wine)

atomOS opens Windows programs through Wine: **Windows Apps** in the App
Library (`/usr/libexec/atomos-wine`) downloads Windows support the first time
(about 600 MB, so nobody carries it who does not use it), opens a `.exe` or
`.msi`, lists what was installed, and opens Wine's settings and uninstaller. A
Windows program in Warehouse or the browser's downloads opens with it too
(`os.atom.wine-run.desktop`, the default for the Windows types in
`desktop/configuration/mimeapps.list`).

## What runs, on the A10X and the other Apple chips

Orchard runs Linux on Apple's A9 and later with 16K memory pages
(`platform = "apple-16k"` in orchard's `chips/*.toml`). That decides it:

| Windows program built for | How | On a 16K kernel |
|---|---|---|
| ARM64 | Wine, natively | runs |
| x86, 32-bit | Wine's WoW64 with FEX's translator (`xtajit.dll`) | runs (Windows hands programs 64K pages, so the 16K pages do not show; programs that assume 4K physical pages do not) |
| x64, 64-bit Intel/AMD | ARM64EC with FEX | does not run: FEX needs a 4K kernel; Asahi Linux runs it in a 4K microVM (muvm), which needs KVM, and the iPad has no hypervisor mode for Linux |

Windows Apps reads a program's PE header before it starts and says so for an
x64 program instead of failing without a word.

## The package

Arch Linux ARM has no Wine (Arch's own is x86_64 only), so `PKGBUILD` here
is the recipe: Wine 11.23 for aarch64 with the new WoW64
(`--enable-archs=aarch64,i386`, its Windows side built with llvm-mingw
20261202), linked for 16K pages (bugs.winehq.org 52715), and FEX 2612's
`libwow64fex.dll` installed as `/usr/lib/wine/aarch64-windows/xtajit.dll`,
where Wine looks for its i386 translator.

Its place is OrchardLinux/packages (`packages/wine-wow64-fex/arch/`), built
through `orchard build` and published in `[orchard]` like every other
package there. Until it is (no one with access to that repository has
taken it yet), atomOS builds it itself (atomOS 1.1.3, Jun's choice):
`.github/workflows/windows-support.yml` puts the recipe into a checkout of
OrchardLinux/packages and runs its own container build
(`ci/build-package arch wine-wow64-fex aarch64 VERSION`), as that
repository's CI builds a package, on GitHub's ARM64 runners. A pull request
that changes the recipe builds it to check; main publishes the package to
atomOS's channel, the `pacman-nightly` release (`[omarchy-a-nightly]`, above
`[orchard]` on every tablet), and adds it to that channel's database, which
each build of main carries over (`ci/nightly-repo`,
`ATOMOS_CHANNEL_PREVIOUS`). Once `[orchard]` offers it, the workflow and the
channel's copy can go.

Windows Apps' Download Windows Support runs `atomos-wine-install` through
pkexec (`os.atomos.wine.install`): it brings the package databases up to
date first (a tablet that last synced before the package was published
would not see it), then installs `wine-wow64-fex`, or `wine` where a
repository offers that instead, with the rest of the system (`pacman -Su`).

**First build.** The recipe follows WineHQ's and FEX's build instructions
and what Asahi Linux found on 16K pages; its pins (the wine-11.23 and
FEX-2612 tags, llvm-mingw 20261202 and its checksum) were checked to exist,
but it had not been built before 1.1.3's workflow, and Wine had not run on
an iPad. Expect the first build, the 16K alignment and the Wayland driver to
need work.
