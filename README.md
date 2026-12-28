# jijenge_gym

A workout app with 3D anatomy, a weekly plan and a growth forecast.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Design

Colours, type and control styles live in `lib/theme.dart`, with a light and a dark
theme; screens read them from `context.colors`. Plate yellow leads. Red, blue and green mean main mover, helper
and stabiliser everywhere, and the same values appear in
`assets/workout/viewer.js`. The font is Archivo (SIL Open Font License) and the
icons are Lucide.

Some behaviour is modelled on web UI libraries, rewritten for Flutter: search
(`lib/search/`, Ctrl+K or Cmd+K) on cmdk, messages (`lib/toast.dart`) on Sonner,
hold-to-repeat number buttons on Mantine, slider keys on Radix Primitives and
named theme colours on daisyUI.

## Workout module

`lib/workout/` shows animated 3D anatomy figures of each exercise. There is a male
and a female one, `assets/workout/anatomy_male.glb` and `anatomy_female.glb`; the
app shows the one matching the sex in the user's profile, or the male one until
that is filled in. Each holds one animation clip per exercise.
`assets/workout/exercises.json` says which muscles to colour and how to frame
the camera. The interactive viewer runs on Android, iOS and web; desktop shows
a still image.

The figures are adapted from Z-Anatomy and BodyParts3D and are licensed under
CC BY-SA 4.0: keep the credits in `LICENCES.md`, which the app also shows on its
licence page. `tool/anatomy/` builds them from `atlas.npz`:
The finished model is in the repository, so running the app needs none of this.
To change the model, use `tool/anatomy/` (Python 3.12 or newer, and Node with
Playwright for the thumbnails). It uses no third-party meshes:

```sh
python3.12 -m venv .venv
source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r tool/anatomy/requirements.txt
python tool/anatomy/figures.py male
python tool/anatomy/figures.py female
node tool/anatomy/render_thumbnails.js <path to model_viewer_plus>/assets/model-viewer.min.js
```

`exercises.json` also names every muscle and says where it starts, where it
attaches and what it does. To add an exercise, write a pose function in `tool/anatomy/rig.py`, add it to
`EXERCISES` and `exercises.json`, and rerun the scripts.

### Progress figure

`lib/progress/` stores the user's body, diet, weekly plan and logged sets on the
device and estimates muscle growth over a year (`growth.dart`, which lists its
sources and assumptions). Each muscle mesh has one morph target: weight 0.1
makes it 10% thicker, so the figure is to scale.

## Food

`lib/food/` works out daily targets (`food.dart`, sources in the comments),
holds one diet plan and compares supplement prices the user has typed in. There
is no server: a nutritionist writes a plan in the app and sends it as text with
a code in it (`ShareCode`), which the client pastes. The writer's name is shown
as given and is not verified. Food values are from the USDA (public domain);
`tool/food/build_foods.py` rebuilds `assets/food/foods.json`.
