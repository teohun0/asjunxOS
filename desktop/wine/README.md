# Windows programs on atomOS (Wine)

atomOS opens Windows programs through Wine: **Windows Apps** in the App
Library (`/usr/libexec/atomos-wine`) downloads Windows support the first time
(about 600 MB, so nobody carries it who does not use it), opens a `.exe` or
`.msi`, lists what was installed, and opens Wine's settings and uninstaller. A
Windows program in Files or the browser's downloads opens with it too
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
is a recipe for OrchardLinux/packages, `packages/wine-wow64-fex/arch/`: Wine
11.23 for aarch64 with the new WoW64 (`--enable-archs=aarch64,i386`, its
Windows side built with llvm-mingw 20261202), linked for 16K pages
(bugs.winehq.org 52715), and FEX 2612's `libwow64fex.dll` installed as
`/usr/lib/wine/aarch64-windows/xtajit.dll`, where Wine looks for its i386
translator. Packages are built there, through `orchard build`, and reach
tablets from `[orchard]`; this repository builds only the omarchy-a package,
so the recipe waits here for a pull request to OrchardLinux/packages.
Windows Apps installs `wine-wow64-fex`, or `wine` where a repository offers
that instead.

**Not built or run yet.** The recipe follows WineHQ's and FEX's build
instructions and what Asahi Linux found on 16K pages, but it has not been
through `orchard build`, and Wine has not run on an iPad. Expect the 16K
alignment and the Wayland driver to need work on the device.
