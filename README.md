# Featherweight Local Wallpaper

A lightweight wallpaper plugin for Obsidian. Put an image behind your editor and another behind your file navigator, straight from your computer, with no local web server.

![Featherweight Local Wallpaper settings](assets/settings.png)

---

## Features

- **Separate backgrounds** for the editor and the file navigator.

- **Local and remote images:** drop or pick an image from your computer, point to one already in your vault, or paste a web URL (`https://...`).

- **Lightweight:** plain CSS custom properties (`var(--...)`), so rendering, scaling and opacity are handled by Chromium.

- **Visual fine-tuning:**

  | Setting | Editor | File navigator |
  | --- | :---: | :---: |
  | Opacity (0–100%) | ✓ | ✓ |
  | Gaussian blur (0–40 px) | ✓ | ✓ |
  | Contrast overlay for legibility | ✓ | |
  | Darkness overlay for bright images | ✓ | |
  | Text shadow | | ✓ |

---

## Usage

1. Open **Settings → Featherweight Local Wallpaper**.
2. Drop an image onto the box, or click the box to choose a file.
3. Adjust the sliders until your notes are comfortable to read.

Images added this way are copied into a `_wallpapers` folder in your vault. You can also type a vault path (e.g. `attachments/bg.png`) or a URL into **Image source**. Paths outside the vault, such as `~/Downloads/bg.png`, don't work when typed, so drop or pick the file instead.

---

## Installation

#### From Community Plugins (Recommended)

1. Open Obsidian **Settings** → **Community plugins**.
2. Turn off **Restricted mode**.
3. Search for **Featherweight Local Wallpaper** and click **Install**, then **Enable**.

#### Manual Installation

1. Download `manifest.json`, `main.js`, and `styles.css` from the latest [GitHub Release](https://github.com/MidoriNoHoshi/featherweight-local-wallpaper/releases).

2. Create a folder named `featherweight-local-wallpaper` inside your vault's plugin folder:

   ```text
   <your-vault>/.obsidian/plugins/featherweight-local-wallpaper/
   ```

3. Move the three downloaded files into that folder (manifest.json, styles.css, main.js)

4. Reload Obsidian and enable the plugin in **Community plugins**.
