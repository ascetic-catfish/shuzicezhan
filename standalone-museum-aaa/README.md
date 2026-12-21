# Museum of Memory — independent architectural study

This is a self-contained browser scene study in its own folder. It does not import, mount, or call the main Godot project, the curation backend, exhibit bundles, or user-uploaded models.

## Run

Start a static server in this folder, then open `http://127.0.0.1:8000/`:

```powershell
py -m http.server 8000
```

Drag to orbit, use the wheel to zoom, and double-click to return to the entrance view. `captures/` contains the review image.

## What this prototype tests

- The museum's two-storey, double-height central hall and ceremonial stair as the main architectural composition.
- A consistent limestone, smoked-oak, and aged-bronze material language.
- Recessed wall bays, pilasters, mouldings, balcony rails, stair nosings, skylight framing, and architectural lighting.
- A browser-rendered, real-time scene with baked-looking ambience and a small set of shadow-casting lights.

This is an art-direction and scene-proportion prototype, not a finished production asset. Geometry is currently authored in the local Three.js scene script for iteration speed; a production pass should move the validated architecture into Blender or another DCC, unwrap it for baked lighting, and export a GLB. The Three.js runtime files are vendored locally under `vendor/` with their license. PBR materials are copied into `assets/` for isolation and are CC0 1.0 from Poly Haven; source and license records are in `assets/SOURCES.md`.
