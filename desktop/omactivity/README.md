# Omactivity: GPU use and power in

Omactivity, the task manager, is OrchardLinux's (github.com/OrchardLinux/omactivity),
and tablets get it from the Orchard package repository, not from this one.
Two patches against its commit ee1093f, one topic each, in Orchard's commit
style, for a pull request to OrchardLinux/omactivity
(`git am desktop/omactivity/*.patch` in an Omactivity checkout):

- `0001-Show-the-charger-s-power-on-the-Energy-tab.patch`: Power in (the
  charger's power, or the current it may draw) on the Energy tab. The first
  battery stays the one shown, as before chargers were read.
- `0002-Show-GPU-use-on-the-CPU-tab.patch`: the GPU's use among the CPU tab's
  figures, where the driver gives a reading (gpu_busy_percent, devfreq load,
  or the runtime-PM time awake, which is what the A10X's PowerVR offers). A
  GPU found but not yet measured shows a dash; without one the row is not
  there.

Each adds a unit test (`powerIn`, `gpuLoad`). With both, Omactivity's
`bin/test` passes against Qt 6.4 except `interface()`, which fails there
before the patches too: Qt 6.4 warns about Main.qml's window properties,
which newer Qt, the one Omactivity is built with, does not.

Once merged upstream, Orchard's package follows Omactivity's main branch and
tablets get it with an ordinary update; no atomOS release is needed. Until
then the top bar, the widgets and Settings › Battery show the GPU and the
power in, and a tap on the GPU figure opens Omactivity's CPU tab
(`atomos-activity`).
