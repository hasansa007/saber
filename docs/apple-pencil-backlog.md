# Apple Pencil / iPad backlog

## Findings (code read, not yet tested on a device)

1. **Double-tap / squeeze do nothing in Saber.**
   - Apple Pencil 2 double-tap and Pencil Pro squeeze reach an app only through UIKit's
     `UIPencilInteraction`. Flutter does not forward them as pointer events.
   - `ios/Runner/AppDelegate.swift` registers no `UIPencilInteraction`.
   - `lib/components/canvas/canvas_gesture_detector.dart` (`_detectStylusButton`) only knows
     `kSecondaryButton` / `invertedStylus` (S Pen-style barrel buttons, Android/Windows).
   - So the gesture falls through to the system. The keyboard-shortcuts popup is probably
     that fallback; confirm on a device.
   - **Fix:** in `AppDelegate.swift`, add `UIPencilInteraction` to the Flutter view and send
     `tap` / `squeeze` over a `MethodChannel`. In Dart, follow the user's system setting
     (`UIPencilInteraction.preferredTapAction` / `preferredSqueezeAction`):
     switch to eraser ↔ previous tool, or show the tool/colour palette at the pencil tip.

## Gaps compared with Freeform / GoodNotes (to confirm with the user)

- [ ] Double-tap: eraser toggle (see above)
- [ ] Squeeze (Pencil Pro): palette at the pencil tip
- [ ] Barrel roll (Pencil Pro): rotate the shape or highlighter tip (needs roll angle from UIKit)
- [ ] Haptic feedback on squeeze / snap (Pencil Pro)
- [ ] Hover preview of the stroke and cursor (hover events are already handled partly)
- [ ] Undo button / two-finger tap undo, three-finger tap redo
- [ ] Shape recognition: draw and hold to snap (a `shape_pen` exists; check its behaviour)
- [ ] Lasso: move / resize / copy handwriting (a `select` tool exists; check)
- [ ] Ruler / protractor for geometry
- [ ] Math helpers: graph-paper presets, fraction-friendly line spacing

## Apple Pencil Pro / iPadOS capabilities vs Saber (for solving math by hand)

Priority: P1 = essential for this use, P2 = useful, P3 = nice to have.

| Capability | Saber today | Priority | Note |
|---|---|---|---|
| Double-tap (Pencil 2 / Pro) | Not received | P1 | `UIPencilInteraction` bridge; follow the system preference |
| Squeeze (Pencil Pro) | Not received | P1 | Palette at the tip: undo/redo, tool, colour, thickness |
| Haptic feedback (Pencil Pro) | None | P2 | Confirm squeeze, snap to shape or line (`UICanvasFeedbackGenerator`) |
| Hover (M2+ iPads) | Only used for the stylus button | P2 | Show a tip preview (dot or eraser circle) before touching |
| Barrel roll (Pencil Pro) | Not read | P3 | Rotates the highlighter or calligraphy tip; little value for math |
| Pressure / tilt | Pressure yes, tilt not used | P3 | Tilt shading for the pencil tool |
| Auto-straighten lines | Yes (setting `autoStraightenLines`) | – | Check: hold at the end to snap, like Notes |
| Shape recognition (hold to snap) | `shape_pen` tool exists (separate tool) | P2 | Make it work from the normal pen by holding, like Notes |
| Eraser modes | Whole-stroke only | P1 | Add a partial ("pixel") eraser; switch modes from the palette |
| Lasso: move / resize / copy | `select` tool exists | P2 | Check resize and rotate; quick access from the palette |
| Ruler / protractor | None | P2 | Geometry questions |
| Zoom window (write large, lands small) | None | P3 | GoodNotes-style; helps with long solutions |
| Two-finger tap undo / three-finger tap redo | Callbacks exist (`undo`/`redo`); check on device | P1 | |
| Palm rejection / finger off when a pencil is detected | Yes (`autoDisableFingerDrawingWhenStylusDetected`) | – | Plus single-finger pan (item below) |
| Scribble / Math Notes (convert to text or solve) | – | Not wanted | The user wants handwriting kept as is |

## From the user's own experience
<!-- add items here as the user reports them -->
- [ ] **Single-finger pan when finger drawing is off.** Reported by the user: finger drawing
      is off by default (it can be turned on in settings). While it is off, dragging one finger
      should pan the canvas; today only pinch-zoom moves it.
      Code: `panEnabled: !singleFingerPanLock` in `canvas_gesture_detector.dart`, and the
      lock is saved in `stows.lastSingleFingerPanLock`. Check whether this lock, rather than
      the finger-drawing setting, is what blocks the pan.
- [ ] **Undo/redo in the squeeze palette (Pencil Pro).** Reported by the user: as in Apple Notes,
      squeezing the pencil opens a palette at the pencil tip with undo, redo, tool, colour and
      thickness, so there is no need to hunt for the undo/redo buttons.
      Depends on the `UIPencilInteraction` squeeze bridge above.
- [ ] **Replace the bottom toolbar with a Notes/Freeform-style tool palette.** Reported by
      the user: a floating palette that opens or hides with a tap on the pen button, like
      Apple Notes, Freeform and similar apps. Exact behaviour to be confirmed with the user.
- [ ] **Two separate pencil gestures (confirmed by the user).**
      - Double-tap: switch between the current tool and the last one used (for example
        pen ↔ eraser).
      - Squeeze (Pencil Pro): open the palette at the pencil tip (undo, redo, tool, colour,
        thickness).
- [ ] **Insert a photo from the camera.** Reported by the user: images can be imported from
      files or photos only. Code: `editor.dart` `_pickPhotosWithFilePicker` uses `file_picker`.
      Add a "Take photo" option (e.g. the `image_picker` package with `ImageSource.camera`).
      `NSCameraUsageDescription` is already in `ios/Runner/Info.plist`.
      Useful for photographing the exam question and solving on top of it.
- [ ] **Selection actions: resize, recolour (and more).** Reported by the user: after
      selecting, only Duplicate and Delete appear. Code: `lib/components/toolbar/selection_bar.dart`
      has just these two buttons, and `lib/data/tools/select.dart` has no resize or scale.
      Add: resize with corner handles (and rotate), change colour / thickness of the selected
      strokes, and copy/paste (cut) to move between pages or notes.
