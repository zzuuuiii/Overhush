<p align="right">English | <a href="docs/README.de.md">Deutsch</a></p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="images/icon-dark.png">
    <img src="images/icon-light.png" width="128" alt="Overhush icon">
  </picture>
</p>

<h1 align="center">Overhush</h1>

<p align="center">
  Hides the blue “System &amp; App Protection Override” pill<br>
  in the menu bar of macOS 27.3 and later.
</p>

<p align="center">
  <a href="https://github.com/zzuuuiii/Overhush/releases/latest/download/Overhush.dmg"><b>Download Overhush</b></a> (DMG, macOS 27.3 or later)
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="images/menu-bar-dark.png">
    <img src="images/menu-bar-light.png" width="560" alt="The menu bar with the Live Activity, with the icon only, and with nothing">
  </picture>
</p>

Since macOS 27.3, the menu bar shows a blue icon with a number as long as an app may control your Mac. With a window manager or a keyboard tool running, that is all the time. You can turn the Live Activity off for each app in System Settings, but then a small icon takes its place, and macOS has no switch for that one.

Overhush gives you the choice: nothing, only the small icon, or the Live Activity as before. It also covers apps you install later.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="images/settings-dark.png">
    <img src="images/settings-light.png" width="420" alt="Overhush settings">
  </picture>
</p>

## Installing

1. Download `Overhush.dmg` and drag Overhush into the Applications folder.
2. Open Overhush. Because it is not notarized by Apple, macOS blocks the first launch. Then click “Open Anyway” under System Settings > Privacy & Security.
3. Click “Allow…” in Overhush and confirm the two windows that follow. Overhush gets access to exactly these two settings of macOS. It needs neither Full Disk Access nor the override permission itself.

Overhush then runs in the background without a Dock or menu bar icon and starts at login. Open it again to change something.

## Before you hide it

The indicator tells you when an app is controlling your Mac. If you hide it, you also won’t notice when an app does that you don’t trust. Overhush doesn’t change any app’s permissions. You can check them at any time under System Settings > Privacy & Security > System & App Protection Override.

## Questions

**Why does macOS block the first launch?** Overhush isn’t notarized, because Apple only does that for members of its developer program, which costs $99 a year. You only have to allow it once. The source code is all here, so you can check it or build the app yourself.

**The icon shows for a moment.** After you log in, it stays for a few seconds, because macOS starts Overhush only after the menu bar. When a new app uses the permission for the first time, it is gone within a second or two.

**It stopped working after a macOS update.** Apple has no official way to do this, so an update can break it. The settings window tells you if macOS refuses a change. Please open an issue with your macOS version.

**Does it hide the microphone or screen recording indicator?** No.

**How do I remove it?** Choose “Live Activity” first, so everything is back to how it was. Then close the window and move Overhush to the Trash.

## Privacy

Overhush collects nothing. Its only network request asks GitHub once a day for a new version, which it installs by itself. You can turn that off in the settings.

## Building

```sh
./build.sh                # build and install into /Applications
./build.sh --no-install   # build only, also creates Overhush.dmg
```

Needs Xcode 27.3. Without a certificate the app is signed ad hoc and doesn’t update itself. Releases are built and signed on GitHub (`.github/workflows/release.yml`).

## Thanks

How to hide the icon reliably was worked out by [Disbar](https://github.com/stuible/disbar) (MIT) and the people it credits. Disbar can do more, for example show the indicator only for apps you don’t trust.

## License

MIT
