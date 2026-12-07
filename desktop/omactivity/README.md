# Omactivity: GPU use and power in

Omactivity, the task manager, is OrchardLinux's (github.com/OrchardLinux/omactivity),
and tablets get it from the Orchard package repository, not from this one.
`0001-gpu-and-power-in.patch` (against its commit ee1093f) adds:

- the GPU's use to the CPU tab's figures, where the driver gives a reading
  (gpu_busy_percent, devfreq load, or the runtime-PM time awake, which is what
  the A10X's PowerVR offers);
- Power in (the charger's power, or the current it may draw) to the Energy tab.

`sampler.cpp` and `systeminfo.cpp` with it compile against Qt 6.4; the app
itself needs Qt 6.5 or newer, as Omactivity always has. To reach a tablet it
has to be merged upstream (a pull request to OrchardLinux/omactivity), or
built into atomOS's own channel. Until then the top bar, the widgets and
Settings › Battery show the GPU and the power in, and a tap on the GPU figure
opens Omactivity's CPU tab (`atomos-activity`).
