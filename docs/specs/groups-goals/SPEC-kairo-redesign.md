# Spec: `kairo-redesign`

> Module of [MAP.md](MAP.md). Status: draft 2026-12-30, waiting for the owner's approval. Ships as `V 02.11.00`.

## Objective

Kairo stops looking like a toy and feels like a cat that lives in the app. He stays the chubby, very fluffy calico the owner loves; what changes is his expression, his body language and how he moves.

Success is when someone can tell how Kairo feels from his silhouette alone, and wants to watch him for a while.

## Why he reads as a toy today

Reviewed on the goldens and in `mascot_painter.dart`, `mascot_pose.dart`, `mascot_controller.dart` and `mascot_behavior.dart`:

| What | Today | Effect |
| --- | --- | --- |
| Silhouette | One sitting shape for every mood. Sleeping is the same cat with closed eyes; standing adds short legs under the same body | Moods differ only in small face details |
| Body | Head and body are two rigid pieces that rotate; the head always faces front | Looks like a paper puppet |
| Sad | Low lids and a flat mouth on small almond eyes | Reads as angry or bored, not sad |
| Fur | A smooth outline of one width, with a few strokes on the chest | Reads as a sticker, not as fluff |
| Weight | The belly, cheeks and fur never lag behind a move | No mass: a hop looks like a sliding image |
| Changes of shape | Eyes, mouth, legs and paw switch drawing at a threshold | Small visible jumps in the middle of a morph |
| Behaviors | Six, each a single held pose | They repeat soon and have no beginning or end |
| Reactions | A hop, an ear twitch, "miau" | The same answer to a small task and to a great day |

What works and stays: poses as plain numbers, one spring per field, a pure behavior scheduler with an injected random, the tail that shows the day's progress, and reduced motion as a still pose.

## What does not change

- A calico: white, orange and black patches, green-yellow eyes, pink nose, a thick orange tail with a black tip.
- Chubby and very fluffy.
- No words in his mouth beyond "miau" and "z"; his lines stay in Kairo's voice, never blaming.
- The `KairoMascot` widget's current parameters, so no screen has to change to get the new cat.

## Scope

### 1. The drawing

- **Fluff with an edge:** the outline is made of tufts (cheeks, chest, belly, elbows, tail), with shorter and longer ones, instead of a uniform line. The outline gets much lighter.
- **A soft, heavy body:** pear shape, a belly that spreads when he sits, cheeks that squash against a paw.
- **A head that turns:** ears, eyes, nose and patches shift with the turn (a flat drawing with parallax, not 3D).
- **Eyes that carry the emotion:** larger, with separate upper and lower lids, a pupil that widens when curious or excited, and a catch light.
- **A readable cat at every size:** at 76 pt and below, fewer tufts and thicker features.

### 2. Moods

Each mood has its own silhouette.

| Mood | When | Pose |
| --- | --- | --- |
| `idle` | Tasks to do | Sitting, relaxed, looking around |
| `focused` | A focus round runs | Loaf (paws tucked in), eyes on the ring, almost still |
| `happy` | Today is done | Sitting tall, eyes closed in arcs, tail up, kneading |
| `worried` (new) | From 20:00 with the streak at risk | Low, ears to the sides, tail around the paws, looking at you |
| `sad` | The streak was lost | Lying down, chin on his paws, big wet eyes, no anger |
| `sleeping` | Night or a rest day | Curled up in a ball, tail over the nose |

`MascotMoodResolver` keeps its rules; only rule 4 (at risk) returns `worried` instead of `sad`. `sad` is left to the lost-streak screen and the sign-in error. The line he says today when sad (`kairoLineSad`) moves to `worried`.

### 3. Idle life

- Breathing that moves the belly and the chest fur, not the whole drawing.
- Blinks, sometimes double, and the slow blink cats give to people they trust.
- Ears that move on their own, one at a time.
- Behaviors with a beginning, a middle and an end. The six of today are redrawn, and new ones join: knead, scratch an ear, chase his tail tip, sit down as a loaf, roll over and show the belly. The big ones are rare.
- No behavior repeats twice in a row.

### 4. Reactions

| Event | Reaction |
| --- | --- |
| Tap | Follows the finger with his eyes, then reacts; several taps in a row make him purr |
| Petting (drag over him) | Leans into the hand, closes his eyes, purrs with a soft haptic |
| A task completed | A quick, happy hop, with weight on landing |
| The last task of the day | A bigger one: a jump with a turn |
| Streak earned, milestones | His own celebration, larger at 7, 30, 100 and 365 |
| Goal finished | Holds his place next to the beads and celebrates |
| Coming back after hours away | Lifts his head and greets you with a slow blink |

Mood changes go through a real transition (he lies down, he gets up) instead of a blend between two drawings.

### 5. Where he appears

Every place uses the new cat: Hoy, Yo, Kairo's page, Foco, the task and goal forms, goals and goal finished, the streak view, its celebration and the lost streak, login, the tour, and the loader (`KairoLoader`, which keeps the yarn ball).

Drawn here for the coming social modules, not wired yet: an empty Muro, a milestone card and three reaction poses (high five, purr, wow).

### Out of scope

Clothes, accessories or other cats; sounds; a home screen widget; new store screenshots (they come with the release).

## Design first

One temporary board on the Kairo 2.0 canvas, deleted once the owner chooses ([AGENTS.md](../../../AGENTS.md)). Three directions, animated, each with the same six moods, a hop, petting, and the sizes 200, 120 and 76 pt in light and dark:

- **A. "Peludo":** closest to today: the same proportions, with real fluff, expressive eyes and a body with weight.
- **B. "Bolita":** rounder and heavier, a small face low on a very fluffy body, short legs. The funniest silhouette.
- **C. "De casa":** a more natural cat: a defined neck and legs, softer patches, movement closer to a real animal.

No code before the choice.

## Tech stack

Flutter `CustomPainter` and the springs in `app_motion.dart`, as today. **No Rive or Lottie:** poses must blend freely with live input (finger, progress, mood), stay testable as numbers, and add no runtime or binary files. The canvas prototypes are SVG and JavaScript only, to choose the look.

## Project structure

```
lib/features/dashboard/
├── domain/mascot/                 moods and their rules (adds `worried`)
└── presentation/widgets/mascot/
    ├── kairo_mascot.dart          the widget: gestures, haptics, semantics
    ├── mascot_controller.dart     springs, blinks, breathing, follow-through
    ├── mascot_behavior.dart       behaviors as timelines, the scheduler
    ├── mascot_transition.dart     from one body shape to another
    ├── mascot_pose.dart           the numbers of one frame
    └── painter/                   body, head, eyes, tail, fur, one file each
```

## Code style

Timelines are pure functions of time, sampled by tests:

```dart
/// Kneading: the front paws press in turn, twice each.
MascotPose kneadAt(double t, MascotPose base) {
  final press = math.sin(t * 4 * math.pi);
  return base.copyWith(
    pawLeft: math.max(0, press),
    pawRight: math.max(0, -press),
    eyeOpen: 0.3,
  );
}
```

## Commands

```bash
flutter analyze
flutter test
flutter test test/features/dashboard
tool/update_goldens.sh              # goldens, recorded on Linux
flutter run -d "iPhone 17 Pro" --dart-define-from-file=.env
```

## Testing

- **Domain:** each rule of the resolver, with `worried` at 20:00 and its limits.
- **Behaviors and transitions:** sampled over their whole length: they start and end on the base pose, and no field jumps more than a set amount between two frames (this catches today's switches).
- **Scheduler:** no immediate repeats, rare ones stay rare, with a fixed seed.
- **Widget:** petting, taps, semantics labels for every mood, reduced motion.
- **Goldens:** the six moods in light, dark and 200% text, the peak of each behavior, and the three sizes.
- **By eye:** on the simulator and on a real phone, with the owner.

## Boundaries

- **Always:** reduced motion shows a still pose per mood, with no ambient movement or petting animation; the ticker stops when he is off screen; a semantics label for each mood; haptics follow the app's switch.
- **Ask first:** a new package, a change to the app icon, a change to his colors.
- **Never:** copy another app's character; a face that blames the user; an animation that blocks an action.

## Success criteria

1. In a test with only black silhouettes, the owner tells the six moods apart.
2. `sad` no longer reads as angry.
3. No visible jump in any mood change, behavior or reaction.
4. Painting one frame takes under 2 ms on a real phone in profile mode, and Hoy scrolls with no dropped frames caused by him.
5. Watching him for one minute on Hoy shows at least five different behaviors.
6. Every place listed in "Where he appears" uses the new cat, and the old painter is deleted.
7. Reduced motion, dark mode, 200% text and the screen reader work in all of them.

## Build order

1. Canvas: three directions; the owner picks.
2. The new drawing, still, with the six moods and goldens.
3. Transitions, breathing, blinks and weight.
4. Behaviors.
5. Reactions and petting.
6. The loader, the celebrations and every screen; delete the old painter.
7. Module checklist from AGENTS.md: CI, simulator, docs, data security (no data changes expected).

Each step is a commit that leaves the app working.

## Open questions

1. **Directions:** draw the three above, or drop one? Recommended: the three.
2. **Reference:** is Kairo based on a real cat? A photo or a description of his habits would shape the pose and the behaviors.
3. **`worried` and `sad` as two moods?** Recommended: yes; "you can still save it" and "it is lost" are different feelings.
4. **Petting with a purr haptic?** Recommended: yes, soft, and off with the haptics switch.
5. **App icon:** update it to the new face in this module? Recommended: yes, as the last step, with your approval of the drawing.
