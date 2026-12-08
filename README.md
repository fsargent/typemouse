<img src="docs/images/icon.png" width="128" alt="TypeMouse icon: a cursor with a yellow FJ hint label">

# TypeMouse

TypeMouse lets you click buttons, links, and other controls in macOS apps by typing their labels.
Use the keyboard to move the pointer, scroll, and switch or arrange windows, too.

## Install

Homebrew is the recommended way to install TypeMouse.

```sh
brew tap fsargent/tap
brew trust --tap fsargent/tap
brew install --cask typemouse
```

Open TypeMouse and grant Accessibility permission when macOS asks.
On the first launch, Quick Start lets you choose whether Caps Lock acts as Hyper.
It then guides you through a click, a Mission Control window switch, and a Window List search.
Run `brew upgrade --cask typemouse` to update it.

### Download the ZIP

You can also download the universal app from [GitHub Releases](https://github.com/fsargent/typemouse/releases).
Use Homebrew for version 0.1.0.

1. Download and unzip `TypeMouse-<version>.zip`.
2. Move `TypeMouse.app` to `/Applications` or `~/Applications`.
3. Open TypeMouse and grant Accessibility permission when macOS asks.

## Why TypeMouse

I built TypeMouse to keep my hands on the keyboard when an app expects a mouse click.
Homerow, Vimium, and Vimium C shaped the click labels.
Witch and grid-based pointer tools inspired how TypeMouse switches windows and positions the pointer.

I used Spectacle and later Raycast to arrange windows.
TypeMouse adds shortcuts inspired by tiling window managers while keeping the flexibility of regular macOS windows.

With the default Hyper shortcuts, your right hand shows click labels, starts the pointer grid, and switches windows.
Your left hand arranges windows.
The window layout and pointer grid use three columns of keys, one each for your index, middle, and ring fingers.
The position of each key matches a position on the screen.

My experience with custom and ergonomic keyboards shaped the layout. The defaults work on a standard keyboard, and you can change the shortcuts in Settings.

## Modes

**Click mode** puts a label on every clickable element. Type the label to click it.

![Click mode: yellow labels on each button and link of a GitHub page in Chrome](docs/images/click-mode.png)

**Window mode** lists your windows. Each app keeps the same letter, so you can switch by muscle memory.

![Window mode: a list of windows, each with a one- or two-letter label](docs/images/window-mode.png)

| Hotkey | Mode | What it does |
|---|---|---|
| `hyper+j` | Click | Shows a label on each clickable element. Type the label to click it. |
| `hyper+k` | Mission Control picker | Opens Mission Control and labels its window previews. |
| `hyper+l` | Window | Shows a list of windows. Type a label to focus the window. |
| `hyper+h` | Grid | Refines a mouse target through smaller grids. Press `Enter` to scroll there. |
| `hyper+u` | Scroll | Labels scrollable areas in the focused window. Type a label to scroll there. |
| Hyper + layout key | Window management | Moves and resizes the focused window. |
| none | Window picker | Shows a label on each visible window. Open it from the TypeMouse menu or set a hotkey in Settings. |
| none | Search | Type part of an element's text. Press `Enter` to click the highlighted match. |

All default hotkeys use Hyper: Command (⌘) + Control (⌃) + Option (⌥) + Shift (⇧) together.
If your keyboard has no Hyper key, turn on **Use Caps Lock as Hyper** in Settings. See [Caps Lock as Hyper](#caps-lock-as-hyper).

Search has no hotkey by default. Press `/` or `Tab` in click mode to search, or add a hotkey in Settings.

### Click mode keys

| Key | Action |
|---|---|
| label | Click |
| Shift (⇧) + label | Chain click: click, wait 250 ms (`chainDelayMs`), then show new labels and stay in click mode |
| Control (⌃) + label | Right-click |
| Command (⌘) + label | Command-click (for example, open a link in a new tab) |
| Option (⌥) + label | Double-click |
| Control (⌃) + Option (⌥) + label | Move the mouse only (hover) |
| Up arrow / Down arrow in chain mode | Make the chain click delay 50 ms longer or shorter |
| `Space` or `Enter` | Reload the letters and stay in click mode |
| `/` or `Tab` | Switch to search |
| `Backspace` | Delete the last typed key |
| `Esc` or the hotkey again | Exit |

To use a modifier, hold it down while you type the label.
For a two-key label, you only need to hold it for the second key.
New installs start in chain mode. Select a text field to close the labels and start typing.
Change **Start in chain mode** in Settings to control how Click Mode starts.

Green labels mark text fields. All other click targets use yellow labels.

Checkboxes and radio buttons get the easiest labels first. Common actions like Next and Submit follow.
Other buttons, text fields, links, and other elements follow in that order.
A browser's own tabs, toolbar, and bookmarks come after the page, and the menu bar comes last.
Within each type, labels follow reading order.
To use reading order only, set `"prioritizeLabels": false` or turn it off in Settings.

Labels of the same length are spread out, so neighbors start with different keys (as in Vimium).
An icon inside a button, or a card around its link, gets no label of its own (as in Vimium C).

Shift combines with the other modifiers. For example, Shift (⇧) + Command (⌘) + label opens a link in a new tab and stays in click mode for the next link.

If a menu is open, click mode labels only the menu items.
Open a menu-bar menu with one label, then press the hotkey again to pick an item.

### Search mode keys

| Key | Action |
|---|---|
| text | Filter by title, description, value, or placeholder |
| `Tab`, Down arrow, or Control (⌃) + `N` | Next match |
| Shift (⇧) + `Tab`, Up arrow, or Control (⌃) + `P` | Previous match |
| `Enter` | Click the highlighted match. Hold the same modifiers as in click mode for the other click types. |
| `Backspace` on an empty query | Go back to labels |

### Window picker keys

The window picker labels each window that is at least partly visible on the current Space.
The label sits in the middle of the largest part of the window that shows. Its size is about half of that part, so big windows get big labels.
Labels come from app names, so they stay the same when windows move:

- An app with one visible window gets its first letter. Slack is `S`.
- Apps that share a first letter get two letters from their names. Slack and Safari are `SL` and `SA`.
- Several windows of one app get the app letter plus a hint character, oldest window first.
- `windowPins` in the config gives an app a letter and reserves it. Other apps skip that letter and use the next letter of their name.

| Key | Action |
|---|---|
| label | Focus that window, then start click mode in it |
| `Backspace` | Delete the last typed key |
| `Esc` or the hotkey again | Exit |

### Mission Control picker

Press Hyper + K to open Mission Control and label the window previews on each display's current Space.
The app name and window title appear above the label.
Type a label to focus its window. Labels stay visible when you hover over a preview.
Press Escape or the hotkey again to close Mission Control and its labels.

### Window mode keys

Window mode uses the same app prefixes as the window picker. The list shows on every monitor.
For each app, the top window gets the first available suffix from the configured hint keys.
The remaining windows get suffixes in list order. Filtering keeps the labels for the current sort order.
By default, the list shows the most recently used windows first. Each window shows its last-used age when known.

| Key | Action |
|---|---|
| label | Focus that window (or launch a pinned app) |
| `Enter` | Focus the highlighted row. In Last used order, `hyper+l` then `Enter` switches to the previous window. |
| Hotkey again, `Tab`, Down arrow, or Control (⌃) + `N` | Next row |
| Up arrow, Shift (⇧) + `Tab`, or Control (⌃) + `P` | Previous row |
| `/` or any key that is not a label | Fuzzy filter by app name and window title |
| Command (⌘) + `S` | Switch between Last used and Alphabetical order. Alphabetical order groups windows by the first letter of the app name. |
| Command (⌘) + `W` | Close the highlighted window |
| Command (⌘) + `M` | Minimize the highlighted window |
| Command (⌘) + `H` | Hide the highlighted window's app |
| Command (⌘) + `Q` | Quit the highlighted window's app |
| `Esc` | Exit |

To give an app a fixed letter, open **Settings → Window selection** and click **Pin an app…**.
Use the letter menu to change the pin, or click **×** to remove it.
A pinned app that is not running shows a "launch" row.

### Grid mode keys

Press Hyper + H to show a 3×3 grid over each display.
On one display, the grid uses the hand you choose in **Settings → Grid**.
The right-hand layout is the default:

```text
U I O
J K L
M , .
```

With two displays, the left display uses the left-hand keys, and the right display uses the right-hand keys:

```text
W E R      U I O
S D F      J K L
X C V      M , .
```

Each key replaces the grid with a smaller grid inside that cell.
After the first selection, the grid shows your preferred keys. Either hand can refine the target.
The blue marker shows the center of the selected cell.
Opening the grid leaves the pointer where it is.
Without a selection, Escape leaves the pointer alone. Space clicks there, and Enter starts scroll mode there.

| Key | Action |
|---|---|
| Grid key | Select that cell and subdivide it |
| `Backspace` | Undo one selection |
| `Esc` or the hotkey again | Move the cursor to the target and exit |
| `Space` | Click the target and exit, leaving the cursor there |
| `Enter` | Move the cursor to the target and start scroll mode |
| `Tab` | Restart display selection. With more than two displays, show the next pair. |

### Scroll mode keys

Press Hyper + U to label the scrollable areas in the focused window. Type a label to start scrolling there.
Some apps do not report every scrollable area through Accessibility. Press Enter in the picker to scroll at the pointer.
You can also press Enter from the grid to scroll at its selected point.
Hold a direction key to scroll continuously. Release it to stop.
Set the shortcut, letter keys, and speed under **Scroll mode** in **Settings → Grid**.

| Layout | Up | Left | Down | Right |
|---|---|---|---|---|
| Vim (default) | `K` | `H` | `J` | `L` |
| ESDF | `E` | `S` | `D` | `F` |
| WASD | `W` | `A` | `S` | `D` |
| IJKL | `I` | `J` | `K` | `L` |

Arrow keys always scroll, with every layout.
Hold Shift (⇧) for three times the configured speed.
Hold Command (⌘) + Shift (⇧) for six times the configured speed.
Press `Esc` to exit scroll mode.
The default speed is 600 points per second.

### Window management keys

Hold Hyper and press a key in this layout. The position of the key matches the position of the window.

```text
W  E  R
S  D  F
X  C  V
```

- **S, F, E, C** attach the window to the left, right, top, or bottom edge. Repeat the key to cycle through half, two-thirds, and one-third.
- **W, R, X, V** use the four corners. Each corner takes one quarter of the usable display area.
- **D** cycles through the full usable display, a centered half, and a centered third. The window stays in its current Space.
- **G** moves the window to the next display and keeps its relative size and position.

Change or clear shortcuts in **Settings → Window management**.

## Settings

Open **Settings…** from the menu-bar icon, or open TypeMouse again while it runs.

Select a mode in the sidebar to see what it does, how to open it, and what you can change.
Use the switch at the top of each mode page to enable or disable it. The switch keeps its saved hotkeys.
**Click** includes Search. **Grid** includes Scroll mode. **Window selection** includes all three window selectors.
Use **General** for Caps Lock as Hyper, launch at login, shared hint characters, and access to the config file.

Click a hotkey to record a new combination. Press `Esc` to cancel.
Use **Add** for a second hotkey or **×** to clear one. **Reset** restores the mode's default hotkeys.

The settings window writes the same config file described below.

## Caps Lock as Hyper

Turn on **Use Caps Lock as Hyper** in Settings, or set `"capsLockToHyper": true`.
Then hold Caps Lock and press a key to send Hyper + that key, for example Caps Lock + J for click mode.

- TypeMouse remaps Caps Lock to F18 with the macOS key remap service (the one `hidutil` uses). Other remaps stay.
- While you hold Caps Lock, TypeMouse adds the four Hyper modifiers to each key you press.
- Caps Lock no longer turns on capital letters, and its light stays off.
- TypeMouse removes the remap when you turn the setting off or quit the app.
- Leave this off if Karabiner, kanata, or a custom keyboard already gives you a Hyper key.

If TypeMouse stops without removing the remap, start TypeMouse again or restart the Mac.
To remove all remaps by hand, run `hidutil property --set '{"UserKeyMapping":[]}'`.

### Recommended: kanata and Kanata Bar

To customize your keyboard further, use [kanata](https://github.com/jtroo/kanata).
It remaps keys and adds layers, home-row modifiers, and tap-hold keys, such as Caps Lock as Escape when tapped and Hyper when held.
[Kanata Bar](https://github.com/not-in-stock/kanata-bar) is a menu-bar app that starts kanata and keeps it running on macOS.
If you use kanata, leave **Use Caps Lock as Hyper** off and make the Hyper key in kanata.


## Configuration

TypeMouse reads `~/.config/typemouse/config.json` and reloads it when the file changes.
TypeMouse writes the defaults on first launch. Every key is optional.

```json
{
  "hintCharacters": "fjdkslaghrueiwotyvmcxbn",
  "disabledModes": [],
  "hotkeys": { "click": "hyper+j", "picker": [], "missionControl": "hyper+k", "window": "hyper+l", "grid": "hyper+h", "scroll": "hyper+u", "search": [] },
  "windowPins": { "c": "com.google.Chrome", "s": "com.tinyspeck.slackmacgap", "t": "com.mitchellh.ghostty" },
  "clickStrategy": { "com.example.app": "mouse" },
  "restoreMousePosition": true,
  "clickAfterPicker": true,
  "chainDelayMs": 250,
  "chainModeByDefault": true,
  "capsLockToHyper": false,
  "prioritizeLabels": true,
  "labelFontSize": 12,
  "gridHand": "right",
  "scrollKeys": "vim",
  "scrollSpeed": 600,
  "enhancedUserInterfaceApps": ["com.google.Chrome", "com.brave.Browser", "…"]
}
```

- Hotkey modifiers: `cmd` (Command, ⌘), `ctrl` (Control, ⌃), `opt` (Option, ⌥), `shift` (Shift, ⇧).
  `hyper` means all four. `meh` means Control, Option, and Shift.
- A mode takes one hotkey or a list, for example `"search": ["hyper+o", "hyper+backspace"]`.
- `[]` or `""` means no hotkey. A missing key uses the default.
- `disabledModes`: choose from `click`, `search`, `windowSelection`, `windowList`, `windowPicker`, `missionControl`, `grid`, `scroll`, and `windowManagement`.
  Disabling Click mode also disables Search. Disabling Window selection disables all three window selectors.
  Scroll mode requires Grid mode.
- `hotkeys.windowManagement` overrides individual window shortcuts. For example, `{"center":"ctrl+opt+d","nextDisplay":""}` changes Center and clears Move to next display.
- `gridHand`: `left` or `right` (default). Sets the keys for one display and for refinements.
- `scrollKeys`: `vim` (default), `esdf`, `wasd`, or `ijkl`. Arrow keys always work.
- `scrollSpeed`: 50–5000 points per second, with a default of 600.
- `clickStrategy`: `auto` (default) uses AXPress, with a mouse click for web content and when AXPress fails. `press` never moves the mouse. `mouse` always sends a mouse click.
- `enhancedUserInterfaceApps`: apps that get the `AXEnhancedUserInterface` flag. Chromium browsers need it to show web page labels. The default lists Chrome, Brave, Edge, Arc, Vivaldi, and Opera. The flag can slow window moves by tools such as Rectangle or Raycast.
- To find a bundle identifier, run `osascript -e 'id of app "Slack"'`.

## Build and install from source

You do not need a paid Apple Developer account.

1. Create the signing identity (one time): `make cert`
2. Build, sign, and install in `~/Applications`: `make app`
3. Start it: `open ~/Applications/TypeMouse.app`
4. Grant Accessibility permission when macOS asks.
5. After a rebuild, run `make restart`. The permission stays because the signing identity stays the same.

TypeMouse turns on "Launch at login" on first launch. Use the menu-bar toggle to turn it off.

Run the unit tests with `make test`.

If Homerow is running, quit it or change its shortcuts. The two apps use the same default hotkeys.

## Diagnostics

The diagnostics run inside the app bundle, so they use the app's Accessibility permission.

- `make dump APPNAME=Slack`: list the click targets in Slack's focused window, with scan times.
- `make windows`: list windows with their window-mode labels.
- `TypeMouse --visible`: list the windows the window picker labels. Run it with `open` and `--out FILE`, like `make dump`.
- `TypeMouse --post-key hyper+j`: send a synthetic key press, to test a hotkey end to end.
- `TypeMouse --keylog 30`: print each key press and its modifiers for 30 seconds.

If a hotkey does nothing, another app can own it. macOS does not report a conflict when two apps register the same hotkey.
- The log is at `~/Library/Logs/TypeMouse/typemouse.log`. It records each scan time and each click.

## How it works

- **Hotkeys**: Carbon `RegisterEventHotKey`.
- **Key capture**: a `CGEventTap` on its own thread. It is on only while a mode is active. The target app keeps focus, so its menus and popovers stay open.
- **Element discovery**: an Accessibility tree walk of the focused window and menu bar. It uses batched attribute reads, off-screen pruning, parallel subtrees, and a 250 ms cap on each AX call. Web areas use one `AXUIElementsForSearchPredicate` query instead of a DOM walk.
- **Clicking**: `AXPress` when it works, a synthetic mouse event when it does not.
- **Windows**: AX window lists (no Screen Recording permission needed), MRU tracking through workspace and AX notifications, and focus through private SkyLight calls (the technique used by yabai and AltTab).

## Limits

- Window mode shows windows on the current Space only, plus minimized windows and windows of hidden apps.
- Secure Input (password fields) blocks key capture.

## Contribute

See [CONTRIBUTORS.md](CONTRIBUTORS.md) for development and release instructions.

## License

MIT. See [LICENSE](LICENSE).
