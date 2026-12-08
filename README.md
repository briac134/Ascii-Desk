# AsciiDesk

An interactive ASCII wallpaper for macOS. AsciiDesk replaces your desktop background with a
live, generated ASCII-art scene and floats a real, working terminal on it. The terminal acts as
a configurable-color filter over the ASCII art behind it. The wallpaper character color and
background level are adjustable independently in Settings. Choose **Monochrome** to use the custom ASCII color, or **Original colors** to color each glyph with the quantized average source-image color sampled for that ASCII cell. Sampled colors are cached with the generated grid; the terminal’s filter tint remains independent.

## Features

- Wallpaper can show imported images as-is or convert them to ASCII (conversion is enabled by default); image upload offers a screen-ratio crop picker with a live, draggable crop preview and zoom/position controls
- ASCII wallpaper generated from any source image, with aspect-correct rendering, contrast and invert; choose Monochrome (custom color) or Original colors (cached, quantized per-cell source colors); optional subject detection isolates the main subject while retaining its internal luminance detail in ASCII and leaving the background empty. It tries Apple's Vision foreground-instance mask on macOS 14+, person segmentation on macOS 12+, then attention saliency, with a border-color flood-fill fallback. Vision confidence is hard-thresholded at the sampled ASCII-cell centers without dilation or feathering to avoid edge halos; the raw mask is cached by source-image path.
- Sits behind desktop icons, on every screen and every Space
- Real shell (`$SHELL`, login mode) through a pseudo-terminal; primary-screen scrollback retains up to 5,000 rows, navigable with the mouse wheel or Shift+PageUp/PageDown
- Draggable, resizable terminal with selectable Modern and Vintage profiles. Modern retains the rounded translucent terminal styling; Vintage uses square Windows 95-style bevelled chrome with a configurable title bar and translucent client area; border color and corner radius (0–40 pt) are customizable in Settings. Header buttons are decorative (non-functional) and can use Classic ASCII, Mac traffic lights, Minimal, Square or Round Windows-like styling, or be hidden; their size is adjustable. Terminal font weight and line/character spacing are also adjustable live without changing the terminal grid alignment. Focus activates an adjustable compositor blur where available and a deterministic intensity-scaled dark veil for readability; the ASCII grid is cached and reused while moving the terminal.
- Several styles and animations: static, flicker, glitch, mouse ripple
- Menu bar app, hidden from the Dock
- Settings are organized into scrollable Wallpaper, Terminal, and Behavior & Advanced tabs, with labeled section groups. Wallpaper contains source image/crop preview, subject detection, color mode, style, font/density, contrast, background, and animation. Terminal separates Modern and Vintage profile controls and includes title/prompt highlighting, text/filter colors, opacity, blur, and profile-specific chrome. Behavior & Advanced contains visibility, position, and display effects. Existing preference keys remain compatible; the new color-mode preference defaults to Monochrome.
- "Clear terminal" from the menu bar, the settings window, or ⌘K

## Requirements

- macOS 12 Monterey or later (Apple Silicon)
- Swift 5.7+ toolchain (Xcode Command Line Tools: `xcode-select --install`)

## Build

```sh
make build     # release binary in .build/release/AsciiDesk
make run       # build and run
make app       # create AsciiDesk.app (no Dock icon, ad-hoc signed)
make install   # copy AsciiDesk.app to /Applications
make clean
```

## Releases / Building a DMG

Create a drag-and-drop disk image with:

```sh
make dmg
# or set a release version
make dmg VERSION=1.2.0
```

The image is written to `dist/AsciiDesk-<version>.dmg`. The app is ad-hoc signed and is not notarized. On first launch, macOS may block it; Control-click (right-click) the app and choose **Open**, or use **System Settings > Privacy & Security > Open Anyway**.

To publish a versioned image with GitHub CLI, for example:

```sh
gh release create v1.2.0 dist/AsciiDesk-1.2.0.dmg
```

## Usage

Launch the app; a `>_` icon appears in the menu bar.

| Action                  | How                                     |
|-------------------------|-----------------------------------------|
| Show / hide terminal    | Menu bar > Show / Hide Terminal         |
| Clear terminal          | Menu bar > Clear Terminal, or ⌘K        |
| Change image, style…    | Menu bar > Settings…                    |
| Quit                    | Menu bar > Quit AsciiDesk               |

## Limitations

- The built-in terminal emulator covers common VT100/ANSI sequences (cursor movement, colors,
  erase). Full-screen apps such as `vim` or `htop` may render imperfectly.
- The built-in emulator is not a full terminal implementation; scrollback is limited to the primary screen.
- ANSI colors are shown while the terminal is focused; while unfocused, text is shown in the configured terminal text color. The optional prompt highlight targets the current `user@short-host` prefix when it begins a terminal row.

## Roadmap

- Broader terminal-emulation compatibility
- More ASCII styles and animations

## License

MIT
