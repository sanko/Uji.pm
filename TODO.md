# Uji.pm Project Roadmap

A modern, declarative, asynchronous GUI toolkit for Perl 5.40+ using The Elm Architecture (TEA),
native FFI via Affix. This is a testbed for cooperative fibers via Acme::Parataxis.

## Widget Set

- [x] `Window` (Top-level application window with title, dimensions & menu bar)
  - [ ] Modal dialog windows and child window parenting
  - [ ] Taskbar progress bar integration (`ITaskbarList3`)
- [x] `Text` (Static text label)
- [x] `Button` (Clickable push button with `on_click` event)
- [x] `TextInput` / `Password` (Single-line input with two-way `on_input` binding)
  - [x] Core functionality
  - [ ] Placeholder text / prompt hint banners (Win32: `EM_SETCUEBANNER`)
  - [ ] Clear-text button utility (`clearable => 1`)
- [x] `Slider` (Range slider with `on_change` event)
  - [x] Core functionality
  - [ ] Live drag tracking (`on_slide` for live updates vs `on_change` for final commit)
  - [ ] Step increment snapping
- [x] `Checkbox` / `ToggleSwitch` (Toggle boxes with `on_toggle` event)
- [x] `RadioGroup` / `Radio` (Exclusive selection, `first` marks the group start)
- [x] `MultilineText` (Wrapping/scrollable text area)
- [x] `ComboBox` (Editable/dropdown selection with `options`)
  - [x] Core functionality
  - [ ] Dynamic auto-complete filtering as the user types
- [x] `ListBox` (Scrollable list of options)
- [x] `SpinBox` (Numeric stepper with buddy up-down control)
  - [x] Core functionality
  - [ ] Live drag tracking (`on_slide` for live updates vs `on_change` for final commit)
  - [ ] Step increment snapping
- [x] `DatePicker` (Calendar-based date entry)
  - [x] Core functionality
  - [ ] Date range constraints (`min_date`, `max_date`)
  - [ ] Nullable / blank dates (`allow_none => 1`)
- [x] `ProgressBar` (Determinate & animated marquee modes)
- [x] `Spacer` (Flexible or fixed whitespace primitive)
- [x] `GroupBox` (Etched frame with label, custom padding, and child nesting)
- [x] `ScrollView` (Hardware-clipped scrollable viewport with native scrollbars)
  - [x] Core functionality
  - [ ] Programmatic scroll positioning API
- [x] `TabPanel` / `Tab` (Multi-page tabbed container with dynamic VDOM switching)
  - [x] Core functionality
  - [ ] Dynamic tab management (`on_close` / dynamic tab addition & removal)
  - [ ] Closable tabs with close cross buttons (`closable => 1`)
  - [ ] Icon support per tab (`icon => ...`)
  - [ ] Individual tab disabled states (`enabled => 0`)
- [x] `SplitView` (Horizontal and vertical resizable split panes with draggable divider)
  - [x] Core functionality
  - [ ] Collapsible / expandable panes (drawer collapse/expand toggle)
  - [ ] Absolute pixel width/height for sidebars (e.g. `sidebar_width => 250`)
  - [ ] Double-click splitter handle to reset split ratio to default (e.g. `0.5`)
  - [ ] Multi-pane nested split layout propagation
  - [ ] Smoother drag: batch child moves with `DeferWindowPos`, avoid intermediate synchronous repaints
- [x] `ListView` (Multi-column native data table with sorting, multi-select, cell widgets, virtual rows, and in-place editing)
- [x] `Canvas` (Raw 2D drawing surface; `on_draw` callback)
  - [x] Portable pointer events (`on_pointer_down`/`move`/`up`, surface-local coordinates)
- [x] `StatusText` (Subtle footer/hint text)
- [x] `Overlay` (Stack children on top of previous; e.g. badge on image)
- [x] `Calendar` (Composed month grid built from Row/Button/Text/Spacer)
- [x] `Separator` (Horizontal/vertical etched rule)
- [ ] `ToggleButton` (Sticky push style, `checked` state)
- [ ] `LinkButton` (Hyperlink styling, `on_click`)
- [ ] `Image` (Loads/displays static raster from data or path)
- [ ] `SearchInput` (Search field with clear affordance and `on_search`)
- [ ] `Spinner` (Activity indicator, no value)
- [ ] `StatusBar` (Multi-panel footer bar)
- [x] `TreeView` (Hierarchical tree data; `nodes =>`, `on_select`; native on Win32)
- [ ] `Toolbar` (Row of icon/text actions)
- [x] `Menu` / `MenuBar` (Application-level menus, accelerators, context menus)
- [x] `FileOpenDialog` (`GetOpenFileNameW` as Elm `Cmd`)
- [x] `FileSaveDialog` (`GetSaveFileNameW` as Elm `Cmd`)
- [x] `MessageBox` (`MessageBoxW` as Elm `Cmd`)
- [ ] `PromptDialog` (Ask for a string value)
- [ ] `ColorPicker` / `ColorButton`

## Drawing (`Uji::Draw`)

Portable vocabulary defined in `lib/Uji/Draw.pm`; backends implement the `_...` contract.

- [x] `clear`, `line`, `rect`, `fill_rect`
- [x] `ellipse`, `fill_ellipse`, `arc`, `fill_pie`
- [x] `polyline`, `polygon`, `fill_polygon`
- [x] `rounded_rect`, `fill_rounded_rect`
- [x] `text`, `measure_text` (font, size, bold/italic/underline, align)
- [x] `image`, `image_size` (file path and `data:image/...;base64,` URI)
- [x] `fill_linear_gradient` (two colours + angle)
- [x] `save`, `restore`, `translate`, `rotate`, `scale`
- [x] `alpha` state and `#RGB`/`#RRGGBB` colour parsing
- [ ] `gradient` radial / path brush variants
- [ ] `draw_path` for user-supplied path objects
- [ ] Line cap / join styles, dash patterns
- [ ] Clipping regions (`clip_rect` / `clip_path`)
- [ ] `measure_text` wrapping / multi-line layout options

### Backends

- [x] `Uji::Draw::Win32` (GDI+)
- [x] `Uji::Draw::GTK4` (Cairo)
- [ ] `Uji::Draw::Cocoa` (Quartz / Core Graphics)

## Generic API

Keep node descriptors behavioural; native concepts belong in drivers only.

- [x] Platform driver registry in `Uji::Driver` with correct `Uji::Driver::Cocoa` class name
- [x] Platform-neutral drawing vocabulary (no GDI+/Cairo/Quartz concepts exposed)
- [x] `Radio::is_group_start` behavioural alias for `first`
- [x] `ListView` behavioural aliases (`virtual_rows`, `row_checkboxes`, `can_reorder_columns`, `can_select_multiple`)
- [x] Accept generic constructor aliases: `group_start`, `virtual_rows`, `row_checkboxes`, `can_reorder_columns`, `can_select_multiple`
- [x] Audit remaining node fields and POD for native-style names (`WS_*`, `LVS_*`, `HWND`)
- [x] Define `TreeView` node API in behavioural terms (no native flag arguments)
- [ ] Define `Toolbar` node API in behavioural terms (no native flag arguments)
- [x] Introduce a driver capability interface so `ListView.virtual` need not imply a native mechanism
- [x] Declare capabilities per driver (Win32/GTK4 opt in; Cocoa opts into nothing)
- [ ] Document required vs optional driver capabilities per node type

## Platform Drivers

### Windows

- [x] Window class registration & `PeekMessageW` loop
- [x] Standard controls (`STATIC`, `BUTTON`, `EDIT`, `LISTBOX`, `COMBOBOX`)
- [x] Common controls (`TRACKBAR`, `UPDOWN`, `DATETIMEPICK`, `PROGRESS`, `TAB`, `LISTVIEW`, `TREEVIEW`)
- [x] Dynamic control destruction (`DestroyWindow`)
- [x] Event routing via `WM_COMMAND` + `WM_NOTIFY` + `WM_HSCROLL` + `WM_VSCROLL` + `WM_CONTEXTMENU`
- [x] Standard system font application (`DEFAULT_GUI_FONT` via `WM_SETFONT`)
- [x] Window resize handling (`WM_SIZE` -> re-layout pass)
- [x] Native menus, context menus, and system dialogs
- [x] GDI+ canvas painting and the expanded `Uji::Draw` backend
- [x] Initial window auto-grow to intrinsic content size
- [x] Modal pumping keeps subscriptions and repaints alive during dialogs/drags
- [ ] Native implementations for the remaining widgets in the list above
- [ ] Smoother splitter drag (see `SplitView` above)
- [ ] DPI scaling polish and dark mode auto-detection
- [ ] Prompt / color dialogs with the modal pump

### Linux (GTK4)

- [x] Driver skeleton: `init`, `poll_events`, `mount`, `set_prop`, `move_widget`, `destroy_widget`
- [x] Affix bindings for `libgtk-4` / `libglib-2.0` and a GObject signal bridge
- [x] Top-level window, event loop, and resize/focus/close subscription routing
- [x] Intrinsic text measurement (`measure_text`) for layout
- [x] Common controls: text/password/multiline inputs, slider, checkbox, toggle switch, radio group
- [x] `list_view` mounted as a `GtkTreeView` with string columns and right-click row hit-testing
- [ ] Mount remaining widget types (combo/list boxes, tabs, splitters still pending)
- [x] `Uji::Draw::GTK4` (Cairo) backend
- [x] Context menus via `GtkPopover` for buttons and list views (static and dynamic descriptors)
- [x] Native menu bars via `GtkPopoverMenuBar` / `GMenu` with registered `GAction`s
- [x] File open/save and message dialogs via `GtkFileDialog` / `GtkAlertDialog`
- [ ] DPI and theme/dark-mode detection
- [ ] `topmost` window property (GTK4 removed `gtk_window_set_keep_above`; no portable equivalent)

### macOS (Cocoa)

- [ ] Driver skeleton: `init`, `poll_events`, `mount`, `set_prop`, `move_widget`, `destroy_widget`
- [ ] Affix bindings for `libobjc` and an Objective-C message-send bridge
- [ ] `NSApplication`, window, event loop, and subscription routing
- [ ] Intrinsic text measurement (`measure_text`) for layout
- [ ] Mount all widget types listed above
- [ ] `Uji::Draw::Cocoa` (Quartz) backend
- [ ] Native menus, context menus, and file/message dialogs
- [ ] DPI (Retina) and dark-mode detection

### Terminal (Cancer)

- [ ] Design a tty backend and decide which widgets can be represented

## Tests & Documentation

- [ ] Focused regressions: HASH menu `on_click`, empty-label checkbox sizing, constrained flex, initial auto-grow
- [x] Headless tests for the full `Uji::Draw` vocabulary and colour/alpha parsing
- [x] Win32 smoke test exercising every `Uji::Draw::Win32` primitive on a canvas
- [x] Driver factory tests for platform detection / `driver_for`
- [x] Driver capability tests (defaults, stubs, Win32/GTK4 opt-ins, fresh maps)
- [x] Cairo backend and GTK4 driver smoke tests for the implemented widget slice
- [ ] POD for `Uji::Draw` primitives and backend contract
- [x] Drawing demo (`eg/paint.pl`): tools, palette, widths, undo/clear, live repaint
- [ ] Examples for the remaining widgets

## Polish & Packaging

- [x] Standard system font scaling & DPI awareness (Win32)
- [ ] Dark Mode auto-detection
- [ ] Accessibility / keyboard navigation audit
- [ ] Packaging metadata for optional platform libraries
