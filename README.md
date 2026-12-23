# Resumo do Sistema

A panel widget that shows a system summary (CPU, memory, disk, temperatures and NVIDIA GPU) in a popup next to its icon.

A KDE Plasma 6 widget. It follows your system theme, colors, fonts, icons and locale.

<!-- pw:screenshots -->
| Light theme | Dark theme |
| --- | --- |
| ![Light theme](docs/screenshots/full-light.png) | ![Dark theme](docs/screenshots/full-dark.png) |

| In a panel | Settings |
| --- | --- |
| ![In a panel](docs/screenshots/panel.png) | ![Settings](docs/screenshots/config.png) |
<!-- /pw:screenshots -->

<!-- pw:features -->
## Features

- **CPU**: usage and 1/5/15-minute load average.
- **Memory**: RAM and swap usage.
- **Disk**: usage of `/` and `/home`. Btrfs subvolumes on the same pool are shown once.
- **Temperatures**: CPU package temperature (`coretemp`/`k10temp`), using the theme's warning and error colors above 75 °C and 90 °C.
- **NVIDIA GPU**: temperature, usage and VRAM. If the GPU is runtime-suspended, the widget reports it as sleeping and **does not wake it**. Calling `nvidia-smi` would power it up and drain the battery.
- Refreshes every 5 seconds (configurable). In horizontal panels it can show the CPU usage next to the icon.
- The UI is in Brazilian Portuguese.
<!-- /pw:features -->

## Requirements

- KDE Plasma 6
<!-- pw:requirements -->
- Python 3 (standard library only)
- Optional: `nvidia-smi` for NVIDIA GPU details
<!-- /pw:requirements -->

## Installation

From a release:

1. Download the latest `.plasmoid` file from [Releases](https://github.com/jillesmc/plasma-sysresumo/releases).
2. Install it:
   ```sh
   kpackagetool6 -t Plasma/Applet -i com.jilles.sysresumo-*.plasmoid
   ```
   Or use *Add Widgets… → Get New → Install Widget From Local File…*.
3. Right-click your panel or desktop → *Add Widgets…* → search for **Resumo do Sistema**.

From source:

```sh
git clone https://github.com/jillesmc/plasma-sysresumo.git
kpackagetool6 -t Plasma/Applet -i plasma-sysresumo
```

To upgrade, use `kpackagetool6 -t Plasma/Applet -u <path>`. Then run
`systemctl --user restart plasma-plasmashell` so running instances reload.

## Development

The widget is plain QML. The optional backend scripts in `contents/code` use
only the Python standard library, so there is nothing to compile.

```sh
plasmoidviewer -a .          # preview (from plasma-sdk)
journalctl --user -f -t plasmashell
```

Commits follow [Conventional Commits](https://www.conventionalcommits.org/).
[release-please](https://github.com/googleapis/release-please) opens a release
PR. Merging it tags the version, updates `CHANGELOG.md` and `metadata.json`,
and attaches the `.plasmoid` to the GitHub Release.

## License

GPL-2.0-or-later. See [LICENSE](LICENSE).
