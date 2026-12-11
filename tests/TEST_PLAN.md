# Gala Test Plan

> Status: draft for review — written for
> [elementary/gala#2452](https://github.com/elementary/gala/issues/2452)
> ("Create a test plan", opened 2025-06-23 by @tintou).
>
> This plan describes what is tested today, what should be tested next, and
> how to check a change by hand when it cannot be covered by an automated
> test yet. It is a living document: when a new test lands, the
> corresponding checkbox below should be ticked or replaced by the test name.
>
> Proposed location in the repository: `tests/TEST_PLAN.md`
> (next to the test infrastructure it documents).

## 1. Why this exists

Gala is a window and compositing manager. A regression here does not show up
as a failing button — it shows up as lost focus, a window on the wrong
workspace, a gesture that stops working, or a frozen session. The issue that
motivated this plan puts it in one sentence:

> "It is really easy to introduce regressions, it would be great to have a
> clear test-plan to make sure that all the expectations are covered."

The goal of this plan is to make "the expectations" explicit, so that a
contributor can tell, before opening a pull request, which expectations their
change touches and how to verify them.

## 2. What is tested today

### 2.1 Infrastructure (already merged)

The test framework landed with
[PR #2565](https://github.com/elementary/gala/pull/2565)
("Introduce a first simple test", merged 2025-10-29; an earlier attempt,
PR #2550, was closed unmerged in favour of it).

| Piece | File | Role |
| --- | --- | --- |
| Base class | `tests/TestCase.vala` | Subclass it, register methods with `add_test`, override `set_up` / `tear_down`. Each test file provides a `main()` that returns `run()`. |
| Compositor base class | `tests/MutterTestCase.vala` | Starts a headless Mutter `Meta.Context` once (Wayland, `--headless --no-x11`, display `wayland-1`, virtual monitor `1280x720@60`) and exposes the `stage`. The context is shared by all tests in the process because Mutter cannot be re-created. Use `run_main_loop()` / `quit_main_loop()` instead of the context's own loop. |
| Runner | `tests/TestRunner.vala`, `tests/gala_dbus_runner.py.in` | Tests run under Mutter's D-Bus test runner (`mutter_dbusrunner.py` from the `mutter-(api version)-tests` package). |
| Test lists | `tests/lib/meson.build`, `tests/src/meson.build` | Every test class is listed by name and registered with `test(..., suite: ['Gala', ...])`. |

### 2.2 Automated tests that exist today

`lib` suite (`io.elementary.gala.lib-tests`):

- `CustomCoglVapiTest`
- `GestureControllerTest` — basic propagation (`UPDATE`/`START`/`COMMIT`/`END`) and "two immediate gotos", the latter being a regression test for [PR #2810](https://github.com/elementary/gala/pull/2810)
- `PropertyTargetTest`
- `SetupTest`
- `SwipeTriggerTest`

`src` suite (`io.elementary.gala.src-tests`):

- `BarrierTest` — a `Barrier` finalizes cleanly

That is the whole automated suite. Everything in sections 4–6 below is
work to be done, ordered by value.

### 2.3 How to run the tests

From the README ("Running the tests"):

```sh
meson setup build -Dtests=true
meson test -C build        # add -v to see test output / log location
```

Requirements: the `mutter-(API version)-tests` package for the Mutter
version being built against, and no other compositor using the
`wayland-1` display name. Tests use `wayland-1` precisely so they can run
while another compositor (on the usual `wayland-0`) is running.

### 2.4 CI coverage today

`.github/workflows/main.yml`, job `build-and-test`, only runs
`meson test -v -C build` on the `development-target` matrix entry
(Mutter 18) and on the `debian-sid` job. The `stable` and `unstable`
entries build but do not run tests. The `lint` job runs `vala-lint` on
`tests/` as well as on `daemon`, `lib`, `plugins` and `src`, so new test
code must pass the linter.

## 3. Principles

1. **A bug fix ships with a regression test when one is possible.**
   The existing example is `test_two_immediate_gotos`, which names the PR
   that exposed the bug in a comment. Do the same: reference the issue/PR
   in the test comment.
2. **Prefer the cheapest layer that can catch the bug** — plain unit test
   (`TestCase`) over compositor test (`MutterTestCase`) over manual
   checklist. Anything needing a `Clutter.Actor` or a Mutter context
   belongs in `MutterTestCase`.
3. **Tests must finalize what they create.** Use
   `assert_finalize_object` for objects under test (see
   `GestureControllerTest.test_basic_propagation`); leaked objects in a
   window manager become leaked windows.
4. **Do not weaken a test to make it pass.** If a test fails, either the
   code or the expectation is wrong — say which one in the PR.
5. **A manual checklist is a real test.** Where automation is not
   feasible yet (section 6), the checklist in section 7 is the gate, and
   the PR description should state which items were checked.

## 4. Layer 1 — Unit tests (no compositor needed)

These run on `Gala.TestCase` directly. Priority order is by
regression risk and by how testable the code already is.

### 4.1 Priority 0 — pure logic, testable now

- [ ] `Utils.scale_to_int` (`lib/Utils.vala`) — rounding at scale factors
      1.0, 1.25, 1.5, 1.75, 2.0; value 0; negative values. This feeds
      `calculate_button_size`, so a rounding error shifts every UI button.
- [ ] `Utils.calculate_button_size` — `BUTTON_SIZE` (36) scaled at the
      same factors; result must equal `scale_to_int (36, scale)`.
- [ ] `Utils.get_animation_duration` — returns the duration when GNOME
      animations are enabled, `0` when disabled.
- [ ] `Drawing.Color` (`lib/Drawing/Color.vala`) — the richest pure-logic
      class in the tree:
  - [ ] `to_int` / `from_int` round-trip for opaque, transparent, black
        and white colours; `*_from_int` channel extraction.
  - [ ] `settings_serialize` / `settings_deserialize` round-trip,
        including clamping of out-of-range components.
  - [ ] HSV conversions: `set_hue` / `get_hue`, `set_sat` / `get_sat`,
        `set_val` / `get_val`; achromatic colours (saturation 0, hue
        undefined); hue wrap-around in `add_hue` (e.g. 350 + 20 = 10);
        `set_min_sat` / `set_max_sat`, `set_min_value` / `set_max_val`,
        `multiply_sat`, `brighten_val`, `darken_val`, `darken_by_sat`
        at the 0 and 1 boundaries.
  - [ ] `from_string` for `#rgb`, `#rrggbb`, named colours and
        `rgb()` / `rgba()` forms.
- [ ] `Utils.get_window_is_normal` — NORMAL, DIALOG and MODAL_DIALOG
      return true; DESKTOP, DOCK, SPLASHSCREEN, MENU, TOOLBAR and others
      return false. **Blocked on the open question in section 8**
      (needs a `Meta.Window` without a live compositor).

### 4.2 Priority 1 — gesture infrastructure (extend what exists)

The gesture code is the most unit-testable stateful code in Gala and the
area the original discussion singled out. `GestureControllerTest` already
shows the pattern (mock backend, mock trigger, mock target recording
propagations).

- [ ] `GestureController` edge cases: a gesture cancelled mid-flight;
      two overlapping gestures; `goto` while a gesture is recognizing;
      progress clamping at 0 and 1; controller finalizes after each test.
- [ ] `SpringTimeline` (`lib/Gestures/SpringTimeline.vala`) — spring
      converges to the target, never overshoots past an acceptable bound,
      settles in bounded time.
- [ ] `SwipeTrigger` / `PropertyTarget` follow-ups to the tests that
      already exist — thresholds, direction handling, repeated triggers.
- [ ] `GestureSettings` (`lib/Gestures/GestureSettings.vala`) — settings
      values map to the expected gestures/actions; unknown or missing
      values fall back to defaults instead of crashing.

### 4.3 Priority 2 — window bookkeeping (needs a window double)

- [ ] `Utils.get_n_windows` — empty workspace; windows on all workspaces
      excluded; the `exclude` window not counted; `on_primary` filtering.
      **Blocked on the open question in section 8.**
- [ ] `WindowStateSaver` (`src/Misc/WindowStateSaver.vala`) — save/restore
      round-trip of window geometry and workspace; missing or corrupt
      state does not crash on restore.
- [ ] `WorkspaceManager` (`src/Misc/WorkspaceManager.vala`) — workspace
      count changes when windows are added/removed; dynamic workspaces
      never drop below one; windows follow their workspace.
- [ ] `AppSystem` / `AppCache` (`lib/AppSystem/`) — icon lookup by
      WM class, including the sandboxed-app prefix rule in
      `Utils.check_app_prefix`; unknown apps fall back to
      `application-default-icon`.
- [ ] `HotCorners` / `Barrier` — extend `BarrierTest` beyond finalization:
      trigger directions (`NEGATIVE_Y` etc.), barrier coordinates, and
      hot-corner activation regions.

### 4.4 What is deliberately not unit-tested (yet)

- Anything that builds a `Clutter.Actor` directly: per the discussion on
  #2452, the Clutter context has to be initialised first, so those tests
  belong in `MutterTestCase` (Layer 2), not here.
- Pixel-perfect rendering (blur, shadows, rounded corners in
  `lib/Effects/`, `lib/Drawing/`): covered by the manual visual checks
  in section 7 until a screenshot-comparison harness exists.

## 5. Layer 2 — Compositor tests (`MutterTestCase`, headless)

Run under the headless Mutter context. These test behaviour that only
exists inside a running compositor, without needing a real display.

- [ ] **ShellClients** (the area the original discussion flagged first):
  spawn a client window and check it is positioned correctly, hides when
  it should, and re-appears when it should (`src/ShellClients/` —
  panel, notifications, OSK, monitor labels).
- [ ] **Window placement and focus**: a newly opened window gets focus;
  focus follows the expected window after one closes; a dialog stays
  above its transient parent.
- [ ] **Workspaces**: switching workspace moves the view; a window dragged
  to another workspace (or sent with a shortcut) lands there; the
  workspace count follows the dynamic-workspace rules.
- [ ] **Multitasking view**: opening it shows all windows of the current
  workspace; closing it restores focus to the previously focused window.
- [ ] **Gestures end-to-end**: a swipe on the mock backend drives a real
  `GestureController` + target and the workspace actually changes.
- [ ] **Hot corners**: crossing a corner barrier triggers the action once
  (not repeatedly) and only for the configured corner.

## 6. Layer 3 — System tests (future work)

The discussion on #2452 suggested following GNOME Shell's example: a
scripting helper that can spawn windows and wait for them, used for
correctness testing (GNOME Shell uses its helper for performance testing
today but notes it could be used for correctness too). That helper does
not exist in Gala yet, so this layer is a direction, not a deliverable:

- [ ] A scripting/drive interface to spawn windows, send input and query
      window state from a test, runnable against the headless compositor.
- [ ] The Layer 2 cases above promoted to scripted system tests once the
      helper exists, starting with ShellClients positioning/hiding.

Until then, Layer 3 is the manual checklist in section 7.

## 7. Manual regression checklist (release gate)

Run through the sections touched by a change before it is merged, and
all of them before a release. Check every item; a failure is a bug, not
a note.

### 7.1 Window management

- [ ] Open, close, minimize, maximize, unmaximize, fullscreen and restore
      a normal window; focus and stacking are correct after each step.
- [ ] Move a window between workspaces (shortcut and drag); tile left /
      right; resize from all edges and corners.
- [ ] Dialogs and modal dialogs stay above their parent; closing the
      parent closes or re-parents them sanely.
- [ ] Windows on all workspaces appear on every workspace; a window
      closed on one workspace does not linger on another.

### 7.2 Workspaces and multitasking view

- [ ] Switch workspaces with shortcuts, gestures and the multitasking
      view; the view shows every window of the current workspace and
      none of the others.
- [ ] Open the multitasking view, close it with Esc and with a click on a
      window; focus returns to the previously focused window.
- [ ] Dynamic workspaces: an empty workspace appears/disappears as
      expected; there is always at least one workspace.

### 7.3 Window switcher, hot corners, gestures

- [ ] Window switcher (Alt+Tab) cycles in MRU order and selects on release.
- [ ] Each configured hot corner triggers once per entry; corners do not
      fire while a fullscreen window or the lock screen is up.
- [ ] Touchpad swipe (workspaces) and pinch gestures work and can be
      cancelled mid-gesture without leaving the desktop in a half state.

### 7.4 Shell clients, panel, notifications, OSK

- [ ] Panel, dock and notification windows are positioned correctly on
      every monitor and hide/show when they should (e.g. fullscreen).
- [ ] Notifications stack, expire and can be dismissed; notification
      actions work.
- [ ] On-screen keyboard opens on text-field focus when enabled and closes
      when focus leaves; layouts switch correctly.

### 7.5 Lock screen, PiP, misc

- [ ] Lock screen appears on lock/suspend, accepts the password, and never
      shows desktop contents behind it.
- [ ] Picture-in-picture window stays on top and can be moved/closed.
- [ ] Drag-and-drop between windows, window attention (urgent) hints, and
      screenshot shortcuts all behave as before.

### 7.6 Multi-monitor, scaling, accessibility

- [ ] Two monitors: windows, workspaces, panel and hot corners behave per
      monitor; unplugging a monitor moves its windows to the remaining one.
- [ ] Fractional scaling (125%, 150%, 200%): buttons, icons and window
      decorations render at the right size (see `Utils.scale_to_int`).
- [ ] Reduced motion on: animations are skipped, not half-played.
- [ ] Colour-blindness filters and monochrome mode apply and can be
      turned off cleanly.

### 7.7 Visual spot-checks

- [ ] Window shadows, rounded corners and background blur look correct on
      light and dark wallpapers; no artefacts after rapid open/close.
- [ ] No window content leaks into the multitasking view thumbnails.

## 8. Open questions

1. **MockWindow** — can `Meta.Window` be subclassed or faked so that
   `Utils.get_n_windows`, `get_window_is_normal` and the icon-lookup
   code can be unit-tested without a live compositor? The discussion on
   #2452 raised this and it is still unanswered. If it cannot be faked,
   those cases belong in Layer 2 instead.
2. **Clutter context for tests** — a `TestCase` base class that
   initialises the Clutter context was mentioned as in progress on
   #2452. Until it lands, actor-based tests must use `MutterTestCase`.
3. **CI** — tests currently run only on the `development-target` and
   `debian-sid` jobs. Should `meson test` be enabled on the
   `stable`/`unstable` jobs too, so regressions are caught on every
   supported Mutter version? That is a one-line CI change once the
   suite is green there.

## 9. How to add a test (contributor checklist)

1. Pick the layer: pure logic → subclass `Gala.TestCase`;
   anything needing Mutter/Clutter → subclass `Gala.MutterTestCase`.
2. Put the file in `tests/lib/` (code from `lib/`) or `tests/src/`
   (code from `src/`), named `<Thing>Test.vala`, with a `main()`
   that returns `run()` — copy `tests/lib/GestureControllerTest.vala`
   or `tests/src/BarrierTest.vala` as a template.
3. Register the class name in `tests/lib/meson.build` or
   `tests/src/meson.build` (the `lib_tests` / `src_tests` list).
4. Run `meson setup build -Dtests=true && meson test -v -C build`
   and confirm the new test passes and nothing else regressed.
5. Run the linter (`io.elementary.vala-lint -d tests`) — CI runs it.
6. In the PR description, state which checklist items from section 7
   were verified by hand, if any.
7. Tick the corresponding checkbox in this plan (or replace it with the
   test name) in the same PR.
