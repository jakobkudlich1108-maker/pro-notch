<p align="center"><img src="Icon/AppIcon.png" width="160" alt="Pro Notch icon"></p>

# Pro Notch

Turns the Dynamic Island on your Mac back into a classic notch.

- Switch the notch on and off.
- Adjust height, width and rounding, or set each corner individually
- Show or hide the notch from anywhere with a keyboard shortcut
- Match the menu bar automatically: same height, and never wider than the free space between menus and icons (beta)
- Open at login, and choose between a Dock icon and a menu bar icon
- Accent colors, and six languages: English, German, French, Italian, Spanish, Russian

## Requirements

- A Mac with Dynamic Island
- macOS 14 or later (developed and tested on macOS 27.3)

## Install

1. Download the `.dmg` file from **Releases** and open it.
2. Drag **Pro Notch** into **Applications** and open it from there.
3. This version is not notarized by Apple, so macOS blocks it the first time. If you trust this app, go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

## Good to know

- Music and other Live Activities are drawn by macOS and can still show up around the notch. The app explains how to turn them off.
- Hiding the pointer under the notch uses an unofficial macOS interface. A macOS update could stop that effect from working.
- The automatic width needs the **Accessibility** permission. The app only uses it to read the positions of menus and icons. Everything else works without it. If you update from 1.2 or older, you have to grant it once more.
- The app does not collect any data. It only goes online to look for a new version on GitHub, and only if you allow it or click "Check now".

## Build it yourself

You only need Apple's Command Line Tools:

```bash
./build.sh
```

---

## Deutsch

Pro Notch macht aus der Dynamic Island deines Macs wieder eine klassische Notch.

**Installieren:** Lade die `.dmg`-Datei unter **Releases** herunter, öffne sie und ziehe **Pro Notch** in **Programme**. Diese Version ist nicht von Apple notarisiert, deshalb blockiert macOS sie beim ersten Öffnen. Wenn du der App vertraust, klicke unter **Systemeinstellungen → Datenschutz & Sicherheit** auf **Dennoch öffnen**.

Pro Notch is not affiliated with Apple Inc.
