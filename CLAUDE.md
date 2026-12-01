# CourseRun: Connect IQ data field

Full-screen run data field (Monkey C, `type="datafield"`). Primary device: **fr965** (owner's watch). See README.md for what it does.

## Layout
- `source/CourseRunField.mc`: the DataField. `compute()` (1 Hz) feeds the models, `onUpdate()` draws.
- `source/CourseTracker.mc`: course distance from `Activity.Info.distanceToDestination`. `preview()` learns the length before START (keeps the max, so a finish-point snap on a loop course can't lock 0). Early-run upward re-lock. Stall detector: course value stuck 20 s while GPS moves 50 m => MODE_OFF, add GPS delta. Official-length rescale only within 5% (else `lengthMismatch`). At START a first dtd < 100 m under the previewed length replaces it (preview includes the walk to the start). Course advancing but < 400 m behind the shown distance (after OFF, or a turnaround the route cuts short): back to COURSE, shown distance grows at half the course rate until caught up. A reading > 400 m (+2x GPS delta) ahead is ignored as a leap (wrong lap / finish snap on a lapped course), except the first after START.
- `source/PaceBuffer.mc`: ring buffer of (timer ms, course m), 900 slots at 2 s. Rolling-distance pace and smoothed speed by binary search + interpolation.
- `source/WorkoutTarget.mc`: parses `Activity.getCurrentWorkoutStep()`. Speed targets are mm/s, or m/s when < 100 (FR965 appears to hand m/s: v0.2.0 showed SLOW DOWN all workout) (low = slower, 0 = open bound); HR >100 = bpm+100, 1..5 with low==high = zone, else % max HR. Goal fallback when no workout target: goal HR (`setGoalHr`, setting `goalHr`: "2" zone, "1-2" zones, "130-145" bpm, "145" ceiling only = low 0) is the target only when goal pace (`setGoal`) is blank (pace leads, the HR top becomes a ceiling via `hrOverCap`; Mike, 0.8.3); either setter replaces a goal target in force. `hrOverCap()`: on a pace-target step or goal (not rest) the goal HR top is a ceiling; row 3 draws HR white on a red pill above it (red digits on black were unreadable on the FR965) (workouts' secondary HR targets are invisible to CIQ: `WorkoutStep` has one target, and the watch never alerts on the secondary). `evaluate()` has 1.5% hysteresis. Rest/warm-up steps: `isRest`/`stepLabel`; a RECOVERY step with its own target is not rest (recovery run built as a workout), one without is.
- `source/GelReminder.mc`: fuel reminders on timer time (settings `gelFirst` min, 0 = off, default off; `gelEvery` min, default 30, 0 = just one). `check()` on running ticks returns true once per reminder (buzz + tone via `buzz()`, honours vibrateOn/tonesOn, not the drift-alerts setting); `skipTo()` on Resume Later restore so given ones don't repeat. Also pushes `GelAlert` (full-screen orange DataFieldAlert via `showAlert`, guarded) so it shows on any data page. Shown 60 s as black "GEL n" on an orange pill in the hero-label slot (overrides the split flash; orange label in the compact layout). Mike asked for 45 min then every 30 (0.8.0).
- `source/SettingsMenu.mc`: on-watch settings (`CourseRunApp.getSettingsView()`, API 3.2; on the FR965: Run > hold UP > Connect IQ > CourseRun, in the top-level activity menu beside Run Settings; verified 2026-11-02). Menu2 root with current values as sublabels; `SettingsLists.all()` = numeric list settings `[property, title, values, labels]` (labels may be Rez string ids shared with the phone settings); goal pace = m:ss picker in 5 s steps, goal HR = Off/Zone 2/Zones 1-2/ceiling picker/range picker (`NumberFactory`). Writes Application.Properties then calls `CourseRunApp.onSettingsChanged()`. Course length and smoothing stay phone-only. 0.8.1.
- `source/FitRecorder.mc`: FIT developer fields (course distance record/lap/session, course pace session, `band_status` record id 8 for replay). Two id sets: 0-3 miles, 4-7 km; labels in `resources/fit/fit_contributions.xml` (sortOrder must be unique across all fields).
- `source/RunState.mc`: Resume Later state, `[VER=2, startSec, timerMs, lapMs, lapDist, stepMs, stepDist, tracker.snapshot()]` in Application.Storage key "run"; `decode()` validates (format, same activity start, not ahead of the timer) and clamps.
- `source/Fmt.mc`, `source/Layout.mc`: formatting and percentage layout (ported/trimmed from `C:\Source\LiftApp\SRAGarmin`). Layout holds the row/column percentages as named consts (`HERO_Y`, `ROW2_Y`, ...), `VCENTER` and `drawPill()`; Fmt has `secPerMeter()` (every pace from ms + metres) and `splitDash()` (HR specs).
- `source/Props.mc`: guarded `Application.Properties` reads/writes shared by the field and the settings menu (`num`, `str`, `set`; `set` reloads the field). Property keys stay as literals in CourseRunField.mc (check.py looks for them there).
- `source/LapLogic.mc`: the lap decisions as pure functions so they can be unit tested (the field's drawing can't be): `split()`, `rightMode()` (RIGHT_STEP / RIGHT_LAP / RIGHT_LAP_AVG / RIGHT_ROLLING), `fallsBackToAverage()`, `bandLine2()` + `FIN_SWAP_MS`, `lapMeters()`, `secPerMeter()` + `LAP_MIN_MS`.
- `tests/CourseRunTests.mc`: `(:test)` unit tests (behaviour, hostile inputs, heap-growth check). Stripped from normal builds.
- `scripts/check.py`: static checks CI runs (permissions allowlist, no network/GPS APIs, no keys/secrets, XML + FIT ids, guarded firmware calls, LF endings). `scripts/test.sh` = checks + unit tests.

## Build (Bash tool; SDK 9.2.0)
```
SDK="/c/Users/mikeb/AppData/Roaming/Garmin/ConnectIQ/Sdks/connectiq-sdk-win-9.2.0-2026-06-09-92a1605b2/bin"
scripts/build.sh            # -> bin/CourseRun-<version>.prg (fr965 sideload) and bin/CourseRun-<version>.iq (store)
```
Output files carry the manifest version (Mike's rule: always name builds by version). Bump `version=` in manifest.xml first; patch for fixes (0.2.1), minor for features. Under the hood:
```
"$SDK/monkeyc.bat" -d fr965 -f monkey.jungle -o bin/CourseRun-0.4.3.prg -y developer_key.der -l 2 -w   # sideload
"$SDK/monkeyc.bat" -e -o bin/CourseRun-0.4.3.iq -f monkey.jungle -y developer_key.der -l 2 -w           # all devices / store
```
`developer_key.der` is the same key as Lift, copied locally and git-ignored.

## Tests
```
"$SDK/simulator.exe" &                       # must be running
"$SDK/monkeyc.bat" -d fr965 -f monkey.jungle -o bin/CourseRun-test.prg -y developer_key.der --unit-test -l 2 -w
MSYS2_ARG_CONV_EXCL='*' "$SDK/monkeydo.bat" bin/CourseRun-test.prg fr965 /t
```
In Git Bash, monkeydo needs `/t` (Windows style) and `MSYS2_ARG_CONV_EXCL='*'` so the flag isn't path-mangled.

## Field behaviour
- `compute()` runs before START too (timerTime 0): tracker.preview only. While running, updates happen only when timerTime changed, so pause/stop freezes distance, buffer and FIT writes.
- Band lines at 16%/23% of height, band fill 28%; anything higher clips on the round bezel. Hero at 39%, its label at 53% (Mike wanted clear separation), row 2 at 61%/69%, row 3 at 79%/87% as TIME | HR | CAD at 28%/54%/76% of width (timer via `Fmt.timerShort`: m:ss, then h:mm past an hour, so three columns fit the chord at 87% height; the centre divider stops at 74%). Keep band strings under ~16 chars at FONT_SMALL.
- Split flash overrides the hero label for 6 s at each course mile/km.
- Band speed (`currentSpeed()`) is GPS distance over the smoothing window x the run's course/GPS ratio (clamped 0.95-1.05), from a 64-slot GPS PaceBuffer. Course distance projected onto a route is too jumpy for the instant verdict (2.7% sd at 30 s on a real FR965 run); it drives totals, splits and goal gap.
- No verdict (STATUS_NONE, recorded as such) while stopped, on rest steps (and recovery steps without a target), and for 30 s after the run starts or a workout step changes (`newStep()`), 2 min for HR targets (`HR_SETTLE_MS`, HR lags effort); the band shows the target only. A goal setting changed mid-run also calls `newStep()`.
- Stops with the timer running: `info.currentSpeed` under `WorkoutTarget.stopSpeed()` (65% of the slow pace bound, else 1.6 m/s) for 3 s => no verdict, until the stop has left the smoothing window (`_stopMs`). Run of 2026-10-08 (goal 9:20, 9 lights/walks): SPEED UP at every light and 30 s after.
- Alerts: one per SLOW DOWN / SPEED UP episode, once the verdict has held 10 s (`ALERT_HOLD_MS`), 15 s apart; `maybeAlert()` runs every running tick so an episode starting inside the gap alerts when it ends. Honours `vibrateOn`/`tonesOn`.
- Resume Later: state saved every 3 min and on `onTimerStop`, cleared on `onTimerReset`; restored by the first compute of an instance created mid-activity (`_lastTimerMs < 0` with timer > 0), which is not treated as a running tick. Unverified on hardware whether the field is actually reloaded.
- Workout mode (`inWorkout()`: a workout step is active and the timer has started): row 2 left = STEP AVG (GPS distance since the step x `gpsScale()`, null for the first 10 s, in place of the overall average, which is no use in intervals: 0.8.2), right = LAST 30S (`stepSpeed()`: the band's GPS speed over the smoothing window clipped to the time in the step, null for the first 5 s; 0.8.3 after a mile window never filled on reps and spanned the recovery), row 3 left = LEFT (countdown of a timed step, `WorkoutTarget.stepMs` from `durationType`/`durationValue`, s or ms by size: unverified on hardware) or STEP (time in the step). Band line 2 = `label range` (the step average moved to row 2). Mike asked for step timer and rep split over overall numbers during workouts (0.7.0); one screen switches automatically because settings are per app, so two copies of the field couldn't differ.
- Course distance follows the course file: a square-cornered drawn route reads longer than GPS when corners are cut (run 3: +61 m, 1.4%). Not a bug; README explains.
- Workout step polled every 15 ticks (`REFRESH_TICKS`); step callbacks cover transitions.
- Monkey C NaN quirk: `NaN >= 0.0` is true (`<` is false, `NaN != NaN` true). Check stored floats with `x != x`; `0.0/0.0` throws at runtime, `Math.sqrt(-1.0)` gives NaN in tests.
- Workout step changes call `onWorkoutStepComplete` but not `onTimerLap`, so the step callback restarts the lap too.
- Treadmill profile (`Activity.getProfileInfo().subSport == SUB_SPORT_TREADMILL`, read once in `initialize`): band says TREADMILL before START instead of NO COURSE, hero label TREADMILL MI instead of GPS MI.
- Manual laps (0.9.0, Mike; he doesn't use Auto Lap, which a field can't tell from LAP): `lapSplit()` (`LapLogic.split`: `_lapStartMs > 0`, not in a workout) splits the hero into total (`Layout.splitHeroFont`, at ROW2_LEFT_X) | lap distance (valueFont, ROW2_RIGHT_X) with labels under each; the hero label's FIN moves to band line 2 (`withFinish`: appended if it fits `BAND_TEXT_MAX`, else alternating every `LapLogic.FIN_SWAP_MS` with the band's own line 2; "AHEAD 0:09 · 1:57:35" is 424 px at FONT_SMALL on the FR965). The rolling right-hand pace restarts at a lap: LAP AVG until the lap covers the window, then LAST MI. Gel and split flashes still take the centred label slot. Lap distance and LAP AVG / LAP PACE come from GPS distance since the lap (`_lapStartGps`) x `gpsScale()` (the band's clamped course/GPS ratio), null for the first `LapLogic.LAP_MIN_MS` (0.9.1): on the half of 2026-11-26 (Auto Lap on by mistake) course distance stalled then stepped 10-15 m and leapt ~100 m near the 3-lap course's start line, so a young lap's average read 11:23 then 7:56 a second later, and 4:46 after a leap. Resume Later derives `_lapStartGps` from the saved lap course distance (RunState format unchanged). STEP AVG in workouts is computed the same way from `_stepStartGps` (0.9.2, Mike asked).
- HR goal band line 2 is the range (`UNDER 145 BPM` for a ceiling), not AHEAD/BEHIND.
- `tools/replay.py run.fit [--course COURSE.fit] [--goal-hr 145 [--hr-zones ...]]` replays a FIT file through Python ports of the models (CourseTracker too, with a course); update it with logic changes.

## Constraints
- Memory: FR970, fenix 8 and fenix 9 give data fields 128 KB (others 256 KB). Current peak ≈ 19 KB. Avoid layouts XML and big string tables.
- FR965 fonts are large: hero `FONT_NUMBER_MEDIUM`, paces `FONT_LARGE`; `FONT_NUMBER_HOT`/`NUMBER_MILD` for paces overflow the columns. Screens ≤ 320 px step down one size.
- `getCurrentWorkoutStep()` is documented as throwing in data fields but works; keep it in try/catch.
- Devices: fr955/965/265/265s/570 (42/47mm)/970, fenix 7 family, epix 2 Pro, fenix 8 family, fenix 9 family (0.8.4, a user asked; 9 Pro 51mm is 466 px, the Pro Solar models are MIP 260/280).
