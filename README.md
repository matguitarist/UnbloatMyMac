<img src="docs/screenshots/icon.webp" width="420" alt="UnbloatMyMac icon in its default, dark, tinted, and clear looks">

# UnbloatMyMac

> [Version française](README.fr.md)

A native Mac app that turns off what you don't use: Apple Intelligence, telemetry, slow animations, pop-ups, and background updaters. It can also make your Mac behave more like a Windows PC.

Every tweak is optional, shown to you before it applies, and can be undone.

![Overview](docs/screenshots/overview.webp)

## What it can change

| Category | Examples |
| --- | --- |
| **Apple Intelligence** | Writing Tools, Genmoji, Image Playground, Image Wand, ChatGPT, Mail, Notes and Safari summaries, inline predictions, Siri, and the background model services |
| **Privacy** | Mac Analytics, Siri and dictation sharing, personalized ads, ad services, Look Up and Spotlight web suggestions, Game Center, Screen Time tracking, Handoff, Chrome, Edge, and Firefox telemetry |
| **Security** | Firewall, stealth mode, Remote Login, Remote Apple Events, AirDrop for contacts only, guest user, wake for network access; a status check for FileVault, Gatekeeper, System Integrity Protection, security responses, and automatic login |
| **Performance** | Window, Quick Look and Finder animations, instant Dock reveal, faster Mission Control, photo analysis, App Nap, Power Nap, Spotlight indexing |
| **Annoyances** | Click wallpaper to show desktop, desktop widgets, crash report pop-ups, Time Machine disk prompt, Photos opening for iPhone, screenshot shadows and thumbnail |
| **Finder** | File extensions, hidden files, path and status bars, folders first, search this folder, no `.DS_Store` on network and USB drives, Library folder |
| **Dock & Windows** | Recent apps, bouncing icons, only open apps, scale effect, Spaces order, tiling without gaps |
| **Typing** | Autocorrect, automatic capitals, smart quotes and dashes, accent menu, fast key repeat |
| **Windows Mode** | Windows scroll direction, standard F-keys, Home and End keys, double-click to maximize, snap to edges, scroll bars always visible, Dock as a taskbar, drives on the desktop |

**Recommended Apps** suggests free apps and tools and installs them with [Homebrew](https://brew.sh) in one click. To keep apps current the pick is [macCurrent](https://maccurrent.com), which checks App Store, Homebrew, Sparkle, and directly downloaded apps in one place; Updatest, Latest, Applite, topgrade, and mas are listed too. To free space the pick is [Mole](https://mole.fit), one command that cleans caches and leftovers, removes apps completely, and shows what fills the disk; AppCleaner, Pearcleaner, Peel, OnyX, GrandPerspective, OmniDiskSweeper, Czkawka, and dust are listed too. On Apple silicon the all-in-one pick is [Vorssaint](https://github.com/vorssaint/vorssaint-utils), one menu bar app that covers a window switcher, snapping, clipboard history, mouse settings, a system monitor, and an uninstaller. Single-purpose apps stay listed: AltTab, Rectangle, and Maccy for Windows habits; Oh My Posh, eza, zoxide, fzf, bat, ripgrep, and btop for the terminal; Stats, Ice, Keka, IINA, and MonitorControl; local AI that runs offline (Ollama, LM Studio, oMLX, Osaurus, Jan, AnythingLLM, Draw Things, ComfyUI, DiffusionBee, VoiceInk, MacWhisper, llama.cpp, MLX LM, whisper.cpp); and the LuLu firewall. Tools like Oh My Posh can add their line to `~/.zshrc`, inside a block UnbloatMyMac marks and removes again. Nothing installs until you click.

**Command line:** `unbloatmymac list | status | apply | undo | preset | revert | export | import | storage | clean | apps | install | uninstall`. Install it from the app menu with **Install Command Line Tool…**. It shares the undo journal with the app.

**Search** (⌥⌘F) finds tweaks, Storage items, and recommended apps by what they do, or by the setting they change.

**Export and Import Tweaks** in the File menu save the tweaks that are on to a file, so you can apply the same set on another Mac.

The app is in English and French; pick its language in **Settings > General**.

The **Background Items** page stops third-party updaters and helpers. **Storage** clears caches (including Chrome and Electron app caches and package manager downloads), Xcode and Simulator data, old installers, Time Machine local snapshots, the download history, and Recent Items, and lists leftovers of deleted apps, old Xcode device support versions, installers left in Downloads and on the Desktop, and build folders in your projects (`node_modules`, `target`, `.build`, in ~/Developer and the like or folders you add) for you to review (the newest version of each device stays unless you pick it). Keychains, iCloud Drive, Mail, Messages, keys, and photo libraries are never moved. **History** has **Undo Everything**. The **Activity Log** lists every setting, service, command, file, and app the app or the command line tool changed, with the exact command, and exports it for a bug report. **Help > UnbloatMyMac Help** (⌘?) explains every page.

**Set Up for Me** asks six questions (Apple Intelligence, Siri, code, Windows habits, privacy, animations) and stages the changes and apps that fit, such as Terminal tools and Apple's Command Line Tools for developers. You review everything before it applies.

Presets: **Recommended**, **Maximum Privacy**, **Performance Boost**, and **Windows Mode**.

<p>
  <img src="docs/screenshots/intelligence.webp" width="49%" alt="Apple Intelligence page">
  <img src="docs/screenshots/review.webp" width="49%" alt="Review sheet">
</p>

## How changes work

- **Review first.** Switches only stage changes. **Review Changes** lists every change and what will happen: a password prompt, a profile to approve, a Dock or Finder restart, or a log out.
- **Exact undo.** Before changing a setting, the app saves its old value in `~/Library/Application Support/UnbloatMyMac/journal.json`. Undo puts back that value, not a guess.
- **Settings** are written with the same mechanism as `defaults write`.
- **Background services** are stopped with `launchctl disable` in your user session. They take full effect after you log out. System Integrity Protection stays on.
- **Apple Intelligence features** are turned off with a configuration profile (`com.apple.applicationaccess` restrictions). macOS asks you to approve it in System Settings → General → Device Management. Removing the profile turns the features back on.
- **Commands that need admin rights**, like Power Nap, Mac Analytics, and Spotlight indexing, run together under one password prompt.
- **Storage cleanup** moves files to the Trash. Simulators and local snapshots are deleted at once, and the app says so before.

Tweaks marked **Advanced** stop system services and can break features, such as Shortcuts suggestions or Photos search. Each one says what you lose. They stay hidden unless you turn them on in Settings.

## Requirements

macOS 26 or later. Built and tested on macOS 27.

## Install

Download the latest zip from [Releases](../../releases), unzip it, and move **UnbloatMyMac** to Applications.

## Build from source

```bash
git clone https://github.com/matguitarist/UnbloatMyMac.git
cd UnbloatMyMac
./build.sh --open        # builds, signs, installs to ~/Applications, opens
```

It needs Swift 6.2 or later (Xcode 26 or the matching command line tools). There is no Xcode project; the app is a Swift package.

```bash
swift test --scratch-path ~/Library/Developer/UnbloatMyMac/test-build   # engine unit tests
tools/selftest.sh                                                       # in-app checks on a pretend Mac
tools/snap.sh                                                           # light and dark screenshots of every page
```

Tests, snapshots, and the self-test run on a pretend Mac (`MockBackend`) and never change your system.

## Adding a tweak

Tweaks live in [`Sources/UnbloatMyMacKit/Catalog.swift`](Sources/UnbloatMyMacKit/Catalog.swift). A tweak is a list of actions:

- a `defaults` value
- a launch agent to disable
- a profile restriction
- a command with its revert and check
- a file

Two tweaks must never write the same key; a unit test checks this.

## Thanks

Inspired by [RemoveMacAI](https://github.com/omlahore/RemoveMacAI).

## License

MIT. See [LICENSE](LICENSE). Use it at your own risk: it changes system settings.
