<div align="center">

# AsciiDesk

### Give your Mac desktop a little terminal-window magic.

Turn an image into a live ASCII desktop scene, then work in a resizable terminal that sits right on top of it.

[![macOS 12+](https://img.shields.io/badge/macOS-12%2B-111827?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-supported-6E40C9?logo=apple&logoColor=white)](https://www.apple.com/mac/)
[![Swift 5.7+](https://img.shields.io/badge/Swift-5.7%2B-F05138?logo=swift&logoColor=white)](https://swift.org/)
[![Build with make](https://img.shields.io/badge/build-make-2D6A4F?logo=gnubash&logoColor=white)](#build)

[Quick start](#quick-start) · [Features](#features) · [Settings](#settings-at-a-glance) · [FAQ](#faq)

</div>

---

## Preview

<!-- Add the selected screenshots to docs/ using the filenames below. -->

| Desktop scene | Settings | Image → ASCII |
|:---:|:---:|:---:|
|<img width="1512" height="982" alt="a garder 3" src="https://github.com/user-attachments/assets/5ef56d29-eecf-4f00-8298-a31c915fe94b" />| <img width="1512" height="982" alt="Capture d’écran 2026-12-08 à 12 49 13" src="https://github.com/user-attachments/assets/dd8c1da4-6b7a-48fa-94a1-bcc55b66593e" />| <img width="1512" height="982" alt="a garder 2" src="https://github.com/user-attachments/assets/a2c86bb8-6f94-48a7-8b4a-6c8bee320293" />|
| **The desktop in action** | **Tune the look and behavior** | **From source image to character art** |



## What is AsciiDesk?

AsciiDesk is a macOS menu bar app that can display a chosen image as your desktop wallpaper or render it as ASCII art. A real shell runs in a movable, resizable terminal window layered over the desktop. The wallpaper is placed behind desktop icons and managed across connected displays and Spaces.

The terminal also acts as a colored filter over the ASCII scene beneath its client area. Its default filter tint is green; when the terminal is focused, an adjustable blur effect (with a dark readability veil) is applied where the system permits. The terminal frame/border remains visible and its color is configurable. Change the window title in Settings, and clear the terminal from the menu bar, Settings, or with **⌘K**.

## Quick start

### Requirements

- macOS 12 Monterey or later
- Apple Silicon Mac
- Swift 5.7 or newer (install the Xcode Command Line Tools if needed)

```sh
xcode-select --install
```

### Build and run from source

Clone the repository, then run:

```sh
git clone https://github.com/briac134/Ascii-Desk.git
cd Ascii-Desk
make run
```

`make run` builds the release executable and launches it. AsciiDesk appears in the menu bar; it does not add an icon to the Dock.

To create an app bundle instead:

```sh
make app
open AsciiDesk.app
```

For installation into `/Applications`:

```sh
make install
```

## Features

| Feature | What it does |
|---|---|
| Image or ASCII wallpaper | Choose a source image, crop it to the screen, then display it as-is or convert it to ASCII. |
| Multiple ASCII styles | Choose Classic, Silhouette, Dense, or Blocks; adjust font, size, contrast, inversion, and background. |
| Flexible color | Use a custom monochrome glyph color or sample original image colors per character cell. The terminal filter color is independent. |
| Optional subject detection | Use Apple's Vision image-analysis requests to isolate a subject when available; the generator also has a fallback mask path. This setting is optional. |
| Terminal over wallpaper | A shell-backed, pseudo-terminal session in a draggable and resizable window with Modern and Vintage appearances. |
| Terminal filter overlay | The area beneath the terminal displays the ASCII scene in the configured filter color (green by default). Focus adds adjustable blur where supported and a dark veil for legibility. |
| Customizable window chrome | Set a window title, border color, corner radius, header/button style and size; choose Modern or Vintage profile. |
| Motion and display effects | Select Static, Flicker, Glitch, or Mouse ripple animation; additional display effects are available in settings. |
| Multi-display desktop | Creates a wallpaper window for each connected screen, behind desktop icons and across Spaces. |
| Menu bar controls | Show or hide the terminal, open Settings, clear the terminal, or quit from the menu bar. |

## Settings at a glance

Open **Menu bar → Settings…**. Changes apply as you adjust them.

### Wallpaper

- Choose a source image and adjust its crop, zoom, and position.
- Toggle image-to-ASCII conversion, subject detection, and inversion.
- Pick an ASCII style, font, color mode, contrast, background level, and animation.
- Adjust the custom ASCII and wallpaper background colors.

### Terminal

- Select **Modern** or **Vintage** profile; tune each profile's available appearance controls.
- Customize the title, text and filter colors, opacity, border, corner radius, and focus blur.
- Adjust header/button appearance, font weight, line spacing, and character spacing.
- Use the clear-terminal control in Settings, or press **⌘K**.

### Behavior & Advanced

- Configure terminal visibility and remembered position.
- Toggle available display effects and review behavior notes.

## How it works

1. **Choose an image.** AsciiDesk loads a source image and lets you crop and position it for your display.
2. **Generate the character grid.** The image is sampled into cells and translated to glyphs using luminance, the chosen ASCII ramp, and appearance settings. Original-colors mode can color cells with sampled image colors.
3. **Optionally detect the subject.** When enabled, the generator attempts Apple's Vision foreground/person/saliency analysis as available, with a fallback segmentation path. Detection results are used to decide which grid cells are drawn; subject detection is not required for ASCII conversion.
4. **Place the wallpaper and terminal.** Wallpaper windows are created per screen behind desktop icons. The terminal draws the same generated grid through its content area in the filter color, while rendering the shell session over it.
5. **Respond to focus.** Focusing the terminal activates the adjustable blur where supported and a dark veil to improve contrast. The window frame remains visible, and title and border styling can be changed in Settings.

## Build targets

The project Makefile provides these targets:

```sh
make build                 # Release executable: .build/release/AsciiDesk
make run                   # Build and launch
make app                   # Build AsciiDesk.app (ad-hoc signed)
make install               # Copy AsciiDesk.app to /Applications
make dmg                   # Create dist/AsciiDesk-<version>.dmg
make dmg VERSION=1.2.0     # Set the disk-image version
make clean                 # Clean Swift build artifacts, app bundle, and dist/
```

The app bundle and disk image are ad-hoc signed, not notarized. For a versioned release, for example:

```sh
gh release create v1.2.0 dist/AsciiDesk-1.2.0.dmg
```

## Project structure

```text
Ascii-Desk/
├── Makefile
├── Package.swift
├── Resources/
│   └── Info.plist
└── Sources/
    └── AsciiDesk/
        ├── main.swift
        ├── AppDelegate.swift
        ├── Settings.swift
        ├── SettingsWindow.swift
        ├── WallpaperManager.swift
        ├── AsciiGenerator.swift
        ├── AsciiWallpaperView.swift
        ├── TerminalWindow.swift
        ├── TerminalView.swift
        └── PTYSession.swift
```

## Roadmap

- [ ] Fix small rendering bugs
- [ ] Broaden terminal-emulation compatibility
- [ ] Add more ASCII styles and animations
- [ ] Optimize to improve rendering speed and performances

## Contributing

Issues, ideas, and pull requests are welcome. For a change, please:

1. Open an issue or discussion for substantial proposals.
2. Keep changes focused and describe the user-visible behavior.
3. Build with `make build` and, where possible, try the relevant workflow on a Mac.
4. Include screenshots for visual changes and update this README if behavior or setup changes.

## License

Ascii Desk is released under the [MIT License](https://opensource.org/license/mit)

<details>
<summary>FAQ</summary>

### Does AsciiDesk replace the desktop wallpaper?

It draws a desktop-level window behind desktop icons. It can show the selected image directly or convert it to ASCII.

### Is the terminal a real shell?

Yes. A shell session is launched through a pseudo-terminal using `$SHELL` (with `/bin/sh` as a fallback). The visual terminal emulator implements common VT100/ANSI behavior; it is not a full terminal emulator.

### How do I clear the terminal?

Choose **Clear Terminal** from the menu bar, click the clear control in Settings, or press **⌘K**.

### Can I use more than one display?

The wallpaper manager creates a wallpaper window for each connected screen. Terminal positioning/display behavior can be adjusted in Settings.

### Is subject detection always on?

No. It is an optional Wallpaper setting. The available Vision request/fallback path depends on the macOS environment and image.

</details>

<details>
<summary>Troubleshooting</summary>

### The app is missing from the Dock

That is intentional: AsciiDesk is a menu bar app and uses the accessory activation policy. Look for its terminal icon in the menu bar.

### macOS warns when opening the app bundle

The Makefile creates an ad-hoc-signed app and does not notarize it. On first launch, Control-click the app and choose **Open**, or use **System Settings → Privacy & Security → Open Anyway** if macOS offers that option.

### The wallpaper or terminal filter does not look exactly like a standard wallpaper effect

Desktop-level windows and effects such as backdrop blur can vary with system behavior. The terminal uses an adjustable dark veil as a readability fallback when blur behind the window is unavailable.

### A full-screen terminal program looks wrong

The built-in emulator supports common VT100/ANSI sequences, but full-screen programs such as `vim` or `htop` may render imperfectly. It is not a drop-in replacement for a general-purpose terminal emulator.

### Scrollback is limited

Scrollback is retained on the primary screen only (up to 5,000 rows). Use the mouse wheel or **Shift+PageUp/PageDown** to navigate it.

</details>

<details>
<summary>Advanced notes</summary>

- Wallpaper glyph colors and terminal filter tint are independent. Original-colors mode uses sampled, quantized source colors cached with the generated grid; a filtered pass uses the configured filter tint.
- The terminal overlay reuses the generated wallpaper grid as it moves, rather than regenerating the ASCII image for each window movement.
- Terminal header buttons are decorative styling and do not perform window actions.
- ANSI colors are shown while the terminal is focused; while unfocused, terminal text uses the configured text color. Optional prompt highlighting targets the current `user@short-host` prefix when it begins a terminal row.
- Vision subject segmentation uses available image-analysis requests and a fallback; results can vary with the image and operating-system APIs available.

</details>
