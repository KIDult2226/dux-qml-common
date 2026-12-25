> [!IMPORTANT]
> **Y900 / 8E (SM8750) fork modifications** — maintained by [KIDult2226](https://github.com/KIDult2226) · part of the [Y900 / TB522FU Linux porting hub](https://github.com/KIDult2226/y900-porting).
>
> **通用 / Universal**
> - Shared Dux QML file-browser selection model: touch single-click/double-click/long-press multi-select, mouse/keyboard parity, background band-select pass-through, StateLayer touch synthetic-mouse rejection, Flickable ownership and stale sidebar ripple cancellation.
> - Long-press drag ghost preview, two-finger item menu, drag take-over from mouse/touchpad, sturdier touch scroll/selection arbitration, Chinese UI and QML regression tests.
>
> **Y900 / 8E (SM8750) 专用 / specific**
> - Y900 touchscreen reports synthetic mouse/TouchPad events; handlers accept both Mouse and TouchPad and avoid double-toggle on the Y900 3x display.
> - Consumed as QML submodule by Dux Shell and Dux Files; no standalone executable.
>
> **Branch**: `main`, rebased on `duxlabs-dev/dux-qml-common` `bf6906c` · pinned by the `desktop-env-forks` stack releases; old standalone snapshot releases were removed as superseded by the stack release. Upstream PR #81 (`pr/touch-scroll`, `2d14b9c`) is kept untouched for history.

---

## 总览 / Overview

![Y900 文件浏览器多选与双指菜单（复用本仓库共享 QML）](docs/assets/y900/overview.png)

实机：Lenovo Y900 13"（TB522FU / SM8750）· Arch Linux ARM64 · niri + Dux Shell 2.0 / Dux Files · 3840×2560 @120Hz 3× HiDPI。

### 一眼看懂有什么改变 / At a glance

| 功能 | 上游原版 | Y900 / 本 fork |
| --- | --- | --- |
| 选择模型 | 触屏合成鼠标/TouchPad 事件可能重复切换 | 统一 touch / mouse / keyboard 选择模型，兼容 Mouse 与 TouchPad 且避免重复切换 |
| 滚动与 StateLayer | 触屏拖动可能被当作点击或与 Flickable 争抢 | StateLayer 拒绝合成鼠标事件；Flickable 明确滚动所有权；背景 band-select 透传 |
| 长按 / 双击 | 长按弹菜单、双击语义分散 | 长按多选，单击/双击/右键由共享模型统一处理 |
| 使用方 | Dux Shell / Dux Files 各自实现 | 同一套 QML 组件被 Dux Files 与 Dux Shell 共用（无独立可执行文件），Y900 3× 实机验证 |

### GIF 演示 / Demos

| 功能 | 演示 |
| --- | --- |
| 触屏多选 + 列表惯性滚动 | ![Touch multi-select and scroll](docs/assets/y900/demo-scroll-select.gif) |

---

# dank-qml-common

Shared QML for DMS, Dux Calendar, Dux Files and the rest of the Dux Labs suite. Widgets, theming, a file browser and lock screen pieces, all following Material 3 Expressive.

In the [desktop fork](https://github.com/KIDult2226/desktop-env-forks), a finger press highlights a file once. A swipe cancels activation even at the end of the list. Long-press for selection, then tap to toggle individual files; mouse and keyboard input stay available.

```qml
import qs.DCommon.Widgets
import qs.DCommon.Common
import qs.DCommon.FileBrowser
import qs.DCommon.Session
import qs.DCommon.Settings
```

## What's in here

- **Widgets** (`DCommon/Widgets`): buttons, FABs, split buttons, button groups, toggles, sliders, chips, badges, tabs, dropdowns, text fields, steppers, tooltips, dialogs, bottom sheets, window headers, drag handles and drag areas, navigation bars and rails, cards, list rows, reorderable lists, carousels, color pickers, sparklines, ring gauges, clocks, a month grid, a time picker, Material shapes and the loading indicator. `DFlickable`, `DListView` and `DGridView` wrap the Qt views with our scrollbars and wheel handling; `DHorizontalList` is a sideways row that leaves vertical wheel scrolling to the enclosing view.
- **Common** (`DCommon/Common`): `Style` (every theme token, with fallbacks), `Fonts` (bundled faces), `I18n`, `Paths`, `Log` and `Host` bridges, `JsonStore` (one JSON file, debounced atomic writes), plus JS helpers for contrast, tonal colors, accents, HCT, shapes, wheel input, window layouts (`WindowLayout.js`) and the stock preset palettes (`StockTheme.js`).
- **FileBrowser** (`DCommon/FileBrowser`): the browser behind Dux Files and the DMS file picker. `FilePicker` is the dialog, `FileBrowserView` is the browser without dialog behavior, and the parts (list, grid and column views, path bar, preview pane, selection, history) work on their own too.
- **Session** (`DCommon/Session`): the power menu and on-screen keyboard shared by the DMS lock screen and [dms-greeter](https://github.com/duxlabs-dev/dux-greeter).
- **Settings** (`DCommon/Settings`): the settings page pieces shared by the apps. `SettingsPage`, `SettingsCard`, `SettingsGroup`, `SettingsSectionLabel`, `SettingsRow` and the toggle, slider, dropdown, button group and link rows built on it, `SettingsWindowLayoutPicker` for the Integrated, Handle and Hidden window layouts, and `SettingsWindowModeRow` for opening settings inline or in their own window. `SettingsTokens` holds their metrics; an app's own metrics singleton extends it.

[SHAPES.md](SHAPES.md) covers corner radius strength and the shape scale.

## Using it in an app

Add it as a submodule and symlink it into the quickshell config:

```sh
git submodule add https://github.com/duxlabs-dev/dux-qml-common.git dank-qml-common
ln -s ../dank-qml-common/DCommon quickshell/DCommon
```

Packaging that copies the quickshell tree has to follow the symlink (`cp -rL`). `go:embed` rejects symlinks.

## The contract

Shared code never imports app singletons. The app hands them over once at startup:

```qml
import qs.DCommon.Common as DC

DC.Style.theme = Theme
DC.Style.settings = SettingsData
DC.I18n.backend = I18n
DC.Paths.backend = Paths
DC.Log.backend = Log
DC.Host.session = SessionService
DC.Host.cache = CacheData
DC.Host.files = filesBackend
```

Settings rows read two optional hooks. A row with a `settingKey` shows a reset button when `DC.Style.settings` has `hasSetting(key)`, `isDefault(keys)` and `resetToDefault(keys)`. `DC.Host.settingsSearch` takes an app's settings search: rows and cards with a `settingKey` register with it and highlight while its `highlightSection` names them.

The stubs in `Common/` and `Services/` are the full list of what the library reads. `Services/FilesBackend.qml` implements the whole file browser backend over an in-memory tree. If a widget needs a new property, add it to the stub in the same change, or the gallery won't run.

A `Paths` backend builds the URL of a theme icon with `DC.Paths.themeIconUrl(name)`, or `themeIconUrl(name, fallbackName)`, instead of calling `Quickshell.iconPath` itself. On a dux-qt-runtime that has `Quickshell.iconThemeRevision` the URL carries that revision, so every binding that resolves an icon loads it again when the icon theme changes; on an older one it is the plain `image://icon/<name>`. A backend that memoizes what it resolved drops the memo when `DC.Paths.iconThemeRevision` changes.

The theme's `shapeMorph` and `pillControls` bools are false in the shell's Classic interface style; a theme without them reads as true. `Style.buttonRadius` follows both: no press morph, and one `cornerRadiusL` for every control instead of pills. `DButtonGroup` without pills spaces its segments by `spacingXS` and rounds every corner, so they read as separate buttons. `DButtonGroupSegment` is one of those segments on its own, for connected rows with custom content.

## Development

The repo root is a runnable quickshell config with the stubs and a widget gallery:

```sh
dms qs -p /path/to/dank-qml-common
```

For qmlls, run `dms qs tooling -p .` at the repo root (again after a reboot). With a dux-qt-runtime that predates the `tooling` command, `rm -f .qmlls.ini && touch .qmlls.ini` once and Quickshell fills it in on the next launch.

Run `node tests/run.mjs` for the tests. CI runs them through prek.

The submodule is a real worktree, so edit it in place from whichever app you're working on and the running app picks it up. Land the library change first, then bump the pointer in the app.

## Translations

Widget strings live here. `translations/extract_translations.py` pulls `I18n.tr()` calls from `DCommon/` into `translations/en.json`, and the DMS POEditor project syncs translations into `DCommon/translations/poexports/`. Apps keep their own catalogs app-only and merge both at runtime, app terms win.

## Credits

Google Sans Flex is bundled under the [SIL Open Font License](DCommon/assets/fonts/google-sans-flex/OFL.txt). `DMaterialShape` paths come from [AndroidX MaterialShapes](https://github.com/androidx/androidx/blob/androidx-main/compose/material3/material3/src/commonMain/kotlin/androidx/compose/material3/MaterialShapes.kt), see `MaterialShapes.NOTICE` next to the path data.
