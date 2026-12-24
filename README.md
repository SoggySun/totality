<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Totality app icon: a total solar eclipse">
</p>

<h1 align="center">Totality</h1>

<p align="center">
  <b>An eclipse for your menu bar.</b><br>
  One click hides every app's icon. Another click brings them back.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-27%2B-444?logo=apple" alt="macOS 27 or later">
  <img src="https://img.shields.io/badge/Swift-AppKit-F05138?logo=swift&logoColor=white" alt="Swift and AppKit">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-444" alt="MIT license"></a>
</p>

<p align="center">
  <a href="#features">Features</a> ·
  <a href="#install">Install</a> ·
  <a href="#how-it-works">How it works</a> ·
  <a href="#limitations">Limitations</a>
</p>

![The moon slides over the sun while the app icons in the menu bar disappear, then both come back](docs/totality.gif)

Every app wants a place in your menu bar. On a Mac with a notch, some of them end up behind it, where you can't reach them.

Totality puts one small eclipse up there instead. The moon covers the sun and the clutter is gone. Your battery, Wi-Fi, clock and other system icons stay where they are.

## Features

- **Click the eclipse** to hide or show your apps' icons, or press ⌃⌥⌘T from anywhere.
- **Keep the ones you need.** Right-click and untick an app, and its icon always stays visible.
- **Hide again after 10 seconds,** if you want. It waits while you're using the menu bar.
- **Open at Login,** so it's always there.
- **No permissions.** It doesn't ask for Screen Recording or Accessibility.
- **Nothing leaves your Mac.** There's no network code, no account and no tracking.
- VoiceOver labels, and no animation when Reduce Motion is on.

## Install

You need macOS 27 or later.

1. Download [Totality.zip](https://github.com/SoggySun/totality/releases/latest/download/Totality.zip) and open it.
2. Move Totality to your Applications folder. It has to run from there, or macOS won't show its icon.
3. Open it. macOS will block it the first time, because the app isn't notarized by Apple. Go to System Settings › Privacy & Security, scroll down and click **Open Anyway**.

### Build it yourself

If you'd rather not run a download, this builds the app and puts it in Applications. It needs [Xcode 27](https://developer.apple.com/xcode/) or its command line tools (`xcode-select --install`).

```bash
git clone https://github.com/SoggySun/totality.git && cd totality && ./build.sh
```

## How it works

macOS 27 has a private framework, `MenuBarClientCore`, that can limit the menu bar to a list of apps. Totality sends it that list: everything from Apple, itself, and the apps you keep. When you show your icons again, or quit Totality, the limit ends and everything returns.

The technique comes from [MenuBarHider](https://github.com/happy666End/MenuBarHider), also under the MIT license.

The whole app is one Swift file, [`Totality.swift`](Totality.swift), and a short bridge to the framework, [`bridge.h`](bridge.h). The icon in the menu bar is drawn in code, so the moon can slide.

## Limitations

- **A macOS update could break it.** Apple doesn't document the framework. If it's gone, Totality tells you and leaves your icons visible.
- **It can't be on the App Store,** for the same reason.
- **Your icons come back while the pointer is over the clock.** macOS blocks Notification Center while icons are hidden, so Totality shows them for that moment.
- It hides all of an app's icons or none of them.

## Uninstall

Turn off **Open at Login** in the right-click menu if you turned it on, quit Totality and move it to the Trash.

## Contributing

[Bug reports](https://github.com/SoggySun/totality/issues), ideas and pull requests are welcome. For a bug, please include your macOS version. `./build.sh` runs the app's self-check before it installs anything.

If Totality cleared up your menu bar, a star helps other people find it.

## License

[MIT](LICENSE). Mac and macOS are trademarks of Apple Inc. This project isn't affiliated with Apple.
