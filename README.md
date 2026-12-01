# CourseRun

A full-screen Garmin data field for racing and training on a course. It lives inside the watch's own **Run** activity, so Garmin Coach workouts, suggested workouts, course navigation, Garmin Connect and Strava all keep working exactly as before.

```
   [  ON PACE   AHEAD 0:09  ]     green / red / blue band: how you're doing vs. target
             4.87                  distance along the COURSE, not GPS distance
     COURSE MI · FIN 1:57:35       where the number comes from, and projected finish
      8:58     |    8:58           course average pace | last mile (or km, or lap)
   COURSE AVG  |  LAST MI
   43:41   |  162  |  172          time (h:mm past an hour) | heart rate | cadence
```

## Why

Race courses are measured along the shortest legal line and nobody runs it. GPS reads a half marathon at 13.3 or 13.4 miles, so your watch pace looks slower than your real course pace. CourseRun uses the course you loaded to show distance **along the route**, the pace that goes with it, and whether you're on your goal.

## What you see

| On screen | Meaning |
|---|---|
| **COURSE READY 13.14 MI** (before Start) | A course is loaded and its length is known. Green. |
| **NO COURSE** (before Start) | No course loaded. Hold UP > Navigation > Courses. Orange. Everything still works, using GPS distance. |
| **CHECK LENGTH** (before Start) | The loaded course is more than 5% off the race distance you set. Wrong course, or the setting was left on after a race. Orange. |
| **ON PACE / SLOW DOWN / SPEED UP** | Green, red, blue. Compares your pace over the last 30 s (a setting) with the current workout step's target, or with your goal pace when no workout target is active. The pace comes from GPS speed scaled to the course, which is steadier than course distance second to second. |
| **TARGET 7:51-8:33** (grey) | The first 30 s of the run and of each workout step: no verdict yet while you settle into the new pace. Also while you're stopped or walking with the timer running (a light, a walk break), and for 30 s after you set off again, so the stop doesn't read as SPEED UP. |
| **AHEAD 0:09 / BEHIND 0:12** | Goal-pace mode: seconds ahead of or behind your goal at this point in the course. |
| **INTERVAL 7:51-8:33** | Workout mode: the step name and its target range, fastest first. The band colour judges the last 30 s (so you know what to do now); STEP AVG in row 2 says how the step as a whole is going. |
| **HR OK / HR HIGH / HR LOW** | Heart-rate mode: the step has a heart-rate target, or the Goal heart rate setting is on. Judges your current heart rate against the range (**UNDER 145 BPM** for a ceiling only). Heart rate lags effort, so the first 2 minutes of the run and of each step give no verdict. |
| **REST / RECOVERY** | Rest steps, and recovery steps without a target (the jog between intervals): no verdict and no alerts. A recovery step with its own target (a recovery run built as a workout) is judged like any other step. |
| **WARM UP / COOL DOWN** | Step names, shown with the step's target if it has one. |
| **NO GOAL SET** | No workout target and no goal pace or goal heart rate in settings. The band is simply off. |
| **COURSE MI** | The big number is distance along the course. |
| **GPS MI** | No course. The big number is plain GPS distance. |
| **TREADMILL / TREADMILL MI** | Treadmill activity: no course, so the big number is the watch's own distance (wrist or footpod). Goal pace judges the watch's pace, which is only as good as its treadmill calibration; goal heart rate works as well as outdoors. |
| **OFF COURSE MI** (orange) | The course stopped advancing while you kept moving. Distance is being added from GPS until you rejoin. |
| **TO GO MI** | Setting "Big number shows: Distance to go". Run plus to-go always equals the course length. |
| **FIN 1:57:35** | Projected finish time, from remaining course distance and a blend of your average and recent pace. |
| **MI 5  8:52** | Flashes for 6 s at each course mile (or km) with that split. Native auto-laps use GPS distance, so they drift from the mile markers; these don't. |
| **COURSE AVG** | Time divided by course distance. Differs from the watch's own Avg Pace on purpose. |
| **LAST MI / LAST KM / LAP PACE** | Right-hand pace. Choose in settings. Shows AVG (1ST) dimmed until the first full mile. After you press LAP the rolling pace restarts: LAP AVG (pace since the lap) until the lap is a mile long, then LAST MI again. The lap's pace and distance come from GPS distance scaled to the course (steadier than course distance over a short lap); the pace shows `--:--` for a lap's first 10 s. STEP AVG in workouts works the same way. |
| **4.87 \| 0.62 LAP MI** | Once you press LAP (outside a workout), the big number moves left, one size smaller, and the lap's distance appears beside it. The projected finish moves to the band's second line, taking turns with AHEAD/BEHIND every 3 s when both don't fit. |
| **STEP AVG / LAST 30S / LEFT / STEP** | During a workout the screen follows the step: the left-hand pace is the step's average (your rep split) in place of the overall average, the right-hand pace is the last 30 s (the number behind the band colour, restarted at each step: a mile window never fills on a rep and would include the recovery), and the timer counts down the time left in a timed step (LEFT) or counts up in a distance or open step (STEP). The overall time is on the watch's own pages. |

Colours follow the activity's background setting (light or dark). Units follow the watch's System > Units.

## One-time setup

1. Install CourseRun (see **Install** below).
2. On the watch: **Run** > hold **UP** > **Run Settings** > **Data Screens** > **Add New** > **Custom Data**.
3. Pick the **1 field** layout. Then choose **Connect IQ Fields** > **CourseRun**.
4. In the Connect IQ phone app: **My Device** > **CourseRun** > **Settings**. Set a **Goal pace** if you race without a workout. Leave **Race distance** at 0 until race week.

## Race-morning checklist

1. Run app open, GPS locked (the ring goes green).
2. Hold **UP** > **Navigation** > **Courses** > the race > **Do Course** (not "in Reverse").
3. If you're following a workout: hold **UP** > **Training** > **Workouts** > pick it > **Do Workout**.
4. Swipe to CourseRun. It should say **COURSE READY** with the right distance.
5. Gun: press **START**. From then on the big number is course distance.

**Pausing** (or auto-pause) freezes course distance and pace history with the timer. **Stop > Resume Later** works too: CourseRun saves its state and carries on from it when you resume.

Some firmware versions drop the course when a workout is added afterwards. If **COURSE READY** disappears after step 3, redo step 2. **Rehearse this on a training run the week before the race.**

Getting the course onto the watch: most races publish a GPX. Import it in Garmin Connect (**Training & Planning** > **Courses** > **Import**), or copy a Strava route, or draw it in the course creator, then **Send to Device**.

## If something looks wrong

| Screen shows | Do |
|---|---|
| **NO COURSE** before Start | Hold UP > Navigation > Courses > Do Course. |
| **CHECK LENGTH** before Start | Wrong course loaded, or the **Race distance** setting is left over from a previous race. Fix whichever is wrong. |
| **GPS MI** after Start | The course wasn't loaded. Load it now (same menu); CourseRun picks it up mid-run. |
| **OFF COURSE MI** | You've left the route or the watch locked onto the wrong part of a loop. Get back on the route; it recovers by itself. |
| Course distance reads *more* than the watch | The number is how far along the course file you are, not how far your feet went. A hand-drawn route with square corners is longer than the line you run through them, so cutting a corner moves you forward along the course for free. On a certified race course the opposite happens (the course is the shortest line) and the **Race distance** setting lines the two up. |
| A bare number on a coloured block | The field is in a 2- or 4-field layout. Use the 1-field layout. |
| Band says **NO HR** | The step has a heart-rate target but no heart rate is available. Check the strap or wrist sensor. |
| Band stays grey with **NO GOAL SET** | No workout target, goal pace or goal heart rate. Set one in settings, or load a workout. |

## Settings

Change them in the Connect IQ phone app, or on the watch: open **Run**, hold **UP**, and pick **Connect IQ** > **CourseRun** in that first menu (it sits beside Run Settings, not inside it). Lists and pickers cover goal pace, goal heart rate (zone, ceiling or bpm range), gel reminders, pace leeway, drift alerts, right-hand pace and the big number. Course length and smoothing are phone-only.

| Setting | Meaning |
|---|---|
| **Goal pace** | For runs without a workout. Minutes:seconds per mile (per km if the watch shows metric pace), e.g. `9:20`. Used when no workout target is active. Blank = off. |
| **Goal pace leeway** | Seconds per mile/km that still count as on pace. Default 10. |
| **Goal heart rate** | For easy and recovery runs: judge heart rate instead of pace. `2` = zone 2 (the watch's running zones), `1-2` = zones 1 to 2, `130-145` = a bpm range, `145` = only warn above 145 (no HR LOW). Used as the target only when the goal pace is blank; a workout target wins over both. With a goal pace, or on workout steps with a pace target, pace leads and the top of the range (148 in `130-148`) becomes a ceiling: the HR number in the bottom row turns white on red above it. Garmin shows a workout's secondary HR target but never alerts on it, and data fields can't read it. Blank = off. |
| **First gel reminder at / Then every** | Fuel reminders on run time (pauses don't count): e.g. 45 and 30 buzz at 0:45, 1:15, 1:45... pop up a full-screen orange **GEL 1**, **GEL 2** over whichever data page you're on (any button dismisses it), and keep an orange GEL label under the big number for a minute. First = 0 turns them off (the default); every = 0 gives just one. |
| **Vibrate when you drift off pace or heart rate** | Off / goals only (default) / always. Workouts already alert on their own. Buzzes once the verdict has held 10 s, at most once per 15 s. |
| **Race distance** | e.g. `13.11` (miles) or `21.1` (km). The finish then reads exactly this even if the course file measures a little long or short. Only applies when the loaded course is within 5% of it. **Set back to 0 after the race.** |
| **Big number shows** | Distance run (default) or distance to go. |
| **Right-hand pace** | Rolling last mile/km (watch units, default), rolling last mile, rolling last km, or lap average (since the lap or workout step started). The rolling paces use course distance when a course is loaded; the lap's uses GPS distance scaled to the course. |
| **ON PACE band: seconds of pace to average** | Default 30. Higher is steadier but slower to react. |

## What gets recorded

The activity's official distance and pace stay the watch's own GPS values; no data field can change them. CourseRun adds its own fields to the activity file, which Garmin Connect shows on the activity page:

| Field | Where |
|---|---|
| Course Distance | Chart over the run, and the activity summary |
| Lap Course Distance | Laps table, next to each lap's GPS distance |
| Course Pace | Summary, in decimal minutes (8.97 min/mi = 8:58) |
| Pace Band | Not displayed: the band's state each second (0 none, 1 on pace, 2 slow down, 3 speed up), so a run can be checked against `tools/replay.py` |

Units are fixed from the watch's setting when the Run app opens. Strava ignores these extra fields.

## Install

**From the Connect IQ store** (when published): install like any data field.

**Sideload**: copy `CourseRun-<version>.prg` to the watch's `GARMIN\APPS\` folder over USB and unplug. Settings are not reachable from the phone app for a sideloaded build; the defaults are goal pace off, race distance 0, alerts in goal mode only. To change them, edit the defaults in `resources/settings/properties.xml` before building.

## Privacy and safety

CourseRun asks for two permissions: read your heart-rate zones, and write its own fields (above) into the activity you already record. It has no network access and never reads raw GPS. To survive Resume Later it keeps one small record on the watch (timer, lap marks, course length and distance; no location), deleted when the activity is saved or discarded. See [SECURITY.md](SECURITY.md).

## For developers

Monkey C, `type="datafield"`, Connect IQ SDK 9.2. Targets Forerunner 265/265s/570/955/965/970, fēnix 7, fēnix 8, epix 2 Pro. All buffers are allocated once, well inside the 128 KB limit on the smallest of those.

```
scripts/build.sh         # bin/CourseRun-<version>.prg and .iq, named from manifest.xml
scripts/test.sh          # static checks + unit tests in the simulator
python scripts/check.py  # static checks only (what CI runs)
python tools/replay.py run.fit [--course COURSE.fit]   # replay a recorded run through the logic
```

### Design constraints

Each one is checked by something that fails the build or CI, not just written down.

| Constraint | Enforced by |
|---|---|
| Two permissions only (heart-rate zones, activity file); no network, raw GPS or background service | `scripts/check.py` (manifest allowlist, forbidden-API scan) |
| No secrets or signing keys in the repo | `scripts/check.py`, gitleaks over full history in CI |
| Every firmware-dependent, settings or storage call is guarded (`has` / `try`) | `scripts/check.py` |
| Bad input never crashes or corrupts: nulls, NaN, timer resets, corrupt storage | hostile-input unit tests |
| Memory fixed at start (two ring buffers), no growth over a run; fits 128 KB devices | heap-growth unit test, build for every target |
| Battery: constant work once a second, nothing allocated in the steady state, storage written every 3 min and on stop | code review; `compute()` has no allocation |
| Course distance never goes backwards and never takes an implausible leap | unit tests; `tools/replay.py` against real runs |
| Readable on the round screen: band text within the bezel, fonts sized per screen | `tools/preview.sh` captures per device |

Build commands, layout notes and the module map are in [CLAUDE.md](CLAUDE.md). Bug reports and pull requests are welcome.

MIT licensed.
