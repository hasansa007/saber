# Implementation plan — Apple Pencil Pro & handwriting-math improvements

Branch: `feature/apple-pencil`. Source list: `docs/apple-pencil-backlog.md`.
Each phase ends with `flutter analyze` + `flutter test` (here), then a device test on the
Mac (Xcode → iPad with Pencil Pro) at the marked checkpoints.

## Phase 1 — Pencil, gestures & interface  ✅ checkpoint: device test
1. iOS: add `UIPencilInteraction` to the Flutter root view (`ios/Runner/AppDelegate.swift`
   or a small in-repo plugin). Send `tap` / `squeeze` events over a `MethodChannel`
   (`saber/pencil`), with the hover location and the system preferred actions.
2. Double-tap → switch between the current tool and the last one (pen ↔ eraser, etc.).
3. Squeeze (Pencil Pro) → compact palette at the pencil tip: undo, redo, tools, recent
   colours, thickness. Haptic on squeeze (`UICanvasFeedbackGenerator`, iOS 17.5+).
   The keyboard-shortcuts popup no longer appears.
4. When finger drawing is off: single-finger drag pans the canvas. Finger gestures stay as
   they are upstream.
5. Floating, draggable tool palette (Notes/Freeform style) that hides with a tap on the pen
   button; keep the old bottom bar as a setting.
6. Hover preview of the tip or eraser circle.
7. (Dropped: hold at the end of a stroke to snap it to a shape.)
8. Ruler / protractor.

## Phase 2 — Editing  ✅ checkpoint: device test
1. Selection: corner handles to resize (keeping the aspect ratio) and rotate; colour and
   thickness.
2. Partial ("pixel") eraser beside the whole-stroke eraser; choose the mode from the palettes.
3. "Take photo" when inserting an image (`image_picker`, `ImageSource.camera`).

## Not planned
Cut / copy / paste (saber-notes/saber#1900 is open for it), holding to snap to a shape.
Convert handwriting to text, Math Notes (the user wants handwriting kept as written).
Barrel roll: later, if wanted.

## Open points
- The fork must exist before pushing (the user creates it from GitHub).
- Phase 1.5: confirm the floating palette is separate from the squeeze palette.
- Pull request to Saber later: one PR per phase is easier for the maintainer to accept.
