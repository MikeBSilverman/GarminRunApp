import Toybox.Activity;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Test;

// Unit tests. Run with scripts/test.sh, or by hand:
//   monkeyc -d fr965 -f monkey.jungle -o bin/CourseRun-test.prg -y developer_key.der --unit-test
//   monkeydo bin/CourseRun-test.prg fr965 /t      (Git Bash: MSYS2_ARG_CONV_EXCL='*')
module CourseRunTests {

    // Helper (a (:test) annotation would make the runner execute it).
    function near(a as Float or Null, b as Float, tol as Float) as Boolean {
        if (a == null) {
            return false;
        }
        var d = a - b;
        return d < tol && d > -tol;
    }

    // ---- PaceBuffer --------------------------------------------------------

    // Constant 3 m/s, one tick per second for 12 minutes.
    (:test)
    function paceBufferConstantSpeed(logger as Logger) as Boolean {
        var b = new PaceBuffer(600, 2000);
        var t = 0;
        var d = 0.0;
        for (var s = 1; s <= 720; s++) {
            t = s * 1000;
            d = s * 3.0;
            b.add(t, d);
        }
        var roll = b.rollingSecPerMeter(t, d, 1609.344);
        var v = b.smoothedSpeed(t, d, 30000);
        logger.debug("roll=" + roll + " v=" + v + " size=" + b.size());
        Test.assert(near(roll, 1.0 / 3.0, 0.001));
        Test.assert(near(v, 3.0, 0.01));
        Test.assert(b.size() == 360);
        return true;
    }

    // Rolling pace is null until a full mile is covered.
    (:test)
    function paceBufferNeedsFullWindow(logger as Logger) as Boolean {
        var b = new PaceBuffer(600, 2000);
        for (var s = 1; s <= 100; s++) {
            b.add(s * 1000, s * 3.0);
        }
        Test.assert(b.rollingSecPerMeter(100000, 300.0, 1609.344) == null);
        return true;
    }

    // First half at 3 m/s, second half at 4 m/s: the last mile reflects only
    // the faster section, the smoothed speed only the last 30 s.
    (:test)
    function paceBufferChangingSpeed(logger as Logger) as Boolean {
        var b = new PaceBuffer(600, 2000);
        var d = 0.0;
        var t = 0;
        for (var s = 1; s <= 900; s++) {
            d += s <= 450 ? 3.0 : 4.0;
            t = s * 1000;
            b.add(t, d);
        }
        var roll = b.rollingSecPerMeter(t, d, 1609.344);
        var v = b.smoothedSpeed(t, d, 30000);
        Test.assert(near(roll, 0.25, 0.001));
        Test.assert(near(v, 4.0, 0.01));
        // A step that started 10 s ago (workout row 2 clips the window to the
        // time in the step): a 10 s window covers only the fast part, where
        // a 30 s window straddling a step change would blend it.
        for (var s = 901; s <= 910; s++) {
            d += 5.0;
            t = s * 1000;
            b.add(t, d);
        }
        // Samples are 2 s apart, so the window edge interpolates across
        // the speed change: 5.05 here, not exactly 5.
        Test.assert(near(b.smoothedSpeed(t, d, 10000), 5.0, 0.1));
        Test.assert((b.smoothedSpeed(t, d, 30000) as Float) < 4.7);
        return true;
    }

    // Ring wrap: a 20-minute buffer after 60 minutes still answers correctly.
    (:test)
    function paceBufferWraps(logger as Logger) as Boolean {
        var b = new PaceBuffer(600, 2000);
        var t = 0;
        var d = 0.0;
        for (var s = 1; s <= 3600; s++) {
            t = s * 1000;
            d = s * 2.5;
            b.add(t, d);
        }
        Test.assert(b.size() == 600);
        Test.assert(near(b.rollingSecPerMeter(t, d, 1609.344), 0.4, 0.001));
        // A window older than the buffer returns null instead of garbage.
        Test.assert(b.rollingSecPerMeter(t, d, 5000.0) == null);
        return true;
    }

    // A timer that goes backwards means a new activity: the buffer restarts.
    (:test)
    function paceBufferTimerBackwardsResets(logger as Logger) as Boolean {
        var b = new PaceBuffer(600, 2000);
        for (var s = 1; s <= 100; s++) {
            b.add(s * 1000, s * 3.0);
        }
        b.add(1000, 3.0);
        Test.assert(b.size() == 1);
        return true;
    }

    // ---- CourseTracker -----------------------------------------------------

    // GPS reads 2% long; course distance follows the route instead.
    (:test)
    function courseTrackerOnCourse(logger as Logger) as Boolean {
        var c = new CourseTracker();
        var len = 21097.5;
        for (var s = 0; s <= 1000; s++) {
            var route = s * 3.0;
            c.update(route * 1.02, len - route);
        }
        Test.assert(c.mode == CourseTracker.MODE_COURSE);
        Test.assert(near(c.courseDist, 3000.0, 0.5));
        Test.assert(near(c.lengthMeters(), len, 0.5));
        return true;
    }

    // Off course (null) advances by GPS delta, then rejoins the route.
    (:test)
    function courseTrackerFallbackAndSnapBack(logger as Logger) as Boolean {
        var c = new CourseTracker();
        var len = 10000.0;
        c.update(0.0, len);
        c.update(1000.0, len - 1000.0);
        c.update(1100.0, null);
        c.update(1200.0, null);
        Test.assert(c.mode == CourseTracker.MODE_OFF);
        Test.assert(near(c.courseDist, 1200.0, 0.01));
        // Route says 1150 (behind us): keep counting GPS, never go backwards...
        c.update(1250.0, len - 1150.0);
        Test.assert(c.mode == CourseTracker.MODE_OFF);
        Test.assert(near(c.courseDist, 1250.0, 0.01));
        // ...until the route catches up.
        c.update(1400.0, len - 1300.0);
        Test.assert(c.mode == CourseTracker.MODE_COURSE);
        Test.assert(near(c.courseDist, 1300.0, 0.01));
        return true;
    }

    // A turnaround the route cuts short: course stalls, GPS goes 60 m on,
    // MODE_OFF adds it. Back on the route the course advances 3 m/s but sits
    // 60 m behind: back to COURSE at once, closing the gap at half rate.
    (:test)
    function courseTrackerCatchesUpAfterStall(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.update(0.0, 10000.0);
        c.update(1000.0, 9000.0);
        var gps = 1000.0;
        for (var i = 1; i <= 20; i++) {
            gps += 3.0;
            c.update(gps, 9000.0);
        }
        Test.assert(c.mode == CourseTracker.MODE_OFF);
        Test.assert(near(c.courseDist, 1060.0, 0.01));
        var dtd = 9000.0;
        for (var j = 1; j <= 10; j++) {
            gps += 3.0;
            dtd -= 3.0;
            c.update(gps, dtd);
            Test.assert(c.mode == CourseTracker.MODE_COURSE);
        }
        // Course at 1030, shown 1060 + 10 x 1.5 = 1075: still closing.
        Test.assert(near(c.courseDist, 1075.0, 0.01));
        for (var k = 1; k <= 40; k++) {
            gps += 3.0;
            dtd -= 3.0;
            c.update(gps, dtd);
        }
        Test.assert(near(c.courseDist, 1150.0, 0.01));   // caught up: course value again
        return true;
    }

    // Lapped course: passing the finish area on lap 1, the watch snaps to
    // the finish (or matches lap 3). Ignored; if it persists, OFF COURSE on
    // GPS; when the watch recovers, back on course. A 300 m correction is
    // within reason and is taken at once.
    (:test)
    function courseTrackerIgnoresLeaps(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.update(0.0, 21000.0);
        c.update(7000.0, 14000.0);
        var gps = 7000.0;
        for (var i = 1; i <= 25; i++) {
            gps += 3.0;
            c.update(gps, 50.0);
            Test.assert(c.courseDist < 7100.0);
        }
        Test.assert(c.mode == CourseTracker.MODE_OFF);
        Test.assert(near(c.courseDist, 7075.0, 0.01));
        gps += 3.0;
        c.update(gps, 13900.0);   // watch back on lap 1: course 7100
        Test.assert(c.mode == CourseTracker.MODE_COURSE);
        Test.assert(near(c.courseDist, 7100.0, 0.01));
        gps += 3.0;
        c.update(gps, 13597.0);   // +303 m correction
        Test.assert(near(c.courseDist, 7403.0, 0.01));
        return true;
    }

    // Resume Later: a snapshot restores into a fresh tracker, which carries
    // on from the saved distance (no restart at 0, no START lead-in snap).
    (:test)
    function courseTrackerSnapshotRestore(logger as Logger) as Boolean {
        var a = new CourseTracker();
        a.preview(10000.0);
        a.update(0.0, 10000.0);
        a.update(3000.0, 7000.0);
        var b = new CourseTracker();
        Test.assert(b.restore(a.snapshot()));
        Test.assert(near(b.courseDist, 3000.0, 0.01));
        Test.assert(near(b.lengthMeters(), 10000.0, 0.01));
        Test.assert(b.mode == CourseTracker.MODE_COURSE);
        b.update(3010.0, 6990.0);
        Test.assert(near(b.courseDist, 3010.0, 0.01));
        return true;
    }

    // Corrupt or foreign storage never gets into the tracker.
    (:test)
    function courseTrackerRestoreHostile(logger as Logger) as Boolean {
        var c = new CourseTracker();
        var bad = [null, 5, "run", [], [1.0, 2.0, 1.0], [1.0, 2.0, 9.0, 0.0],
                   [10000.0, -5.0, 1.0, 0.0], [10000.0, 5.0, 1.0, -1.0],
                   [10000.0, "x", 1.0, 0.0], [10000.0, 1.0e12, 1.0, 0.0],
                   [10000.0, 5.0, 1.0, 0.0, 0.0], [10000.0, 5.0, 1.7, 0.0]];
        for (var i = 0; i < bad.size(); i++) {
            Test.assert(!c.restore(bad[i]));
        }
        Test.assert(near(c.courseDist, 0.0, 0.0001));
        Test.assert(!c.hasCourse());
        return true;
    }

    // Resume Later state: round trip, and anything from another activity,
    // an older format, the future, or corrupt storage is refused.
    (:test)
    function runStateDecode(logger as Logger) as Boolean {
        var r = new RunState();
        var snap = [10000.0, 3000.0, 1, 3000.0];
        var ok = r.encode(1700000000, 60000, 30000, 1500.0, 45000, 2200.0, snap);
        Test.assert(r.decode(ok, 1700000000, 61000));
        Test.assert(r.timerMs == 60000 && r.lapStartMs == 30000 && r.stepStartMs == 45000);
        Test.assert(near(r.lapStartDist, 1500.0, 0.01));
        Test.assert(near(r.stepStartDist, 2200.0, 0.01));
        Test.assert(new CourseTracker().restore(r.tracker));

        var bad = [
            null, 7, "run", [], ok.slice(0, 7),
            [1, 1700000000, 60000, 30000, 1500.0, 45000, snap],          // v0.4.0 format
            [3, 1700000000, 60000, 30000, 1500.0, 45000, 0.0, snap],     // other format
            [2, 1700000001, 60000, 30000, 1500.0, 45000, 0.0, snap],     // other activity
            [2, 1700000000, 99000, 30000, 1500.0, 45000, 0.0, snap],     // ahead of the timer
            [2, 1700000000, 0, 30000, 1500.0, 45000, 0.0, snap],
            [2, 1700000000, 60000.0, 30000, 1500.0, 45000, 0.0, snap],   // wrong types
            [2, 1700000000, 60000, "x", 1500.0, 45000, 0.0, snap],
            [2, 1700000000, 60000, 30000, null, 45000, 0.0, snap],
            [2, 1700000000, 60000, 30000, 1500.0, 45000, "0", snap],
            [2, 1700000000, 60000, 30000, 1500.0, [1], 0.0, snap]
        ];
        for (var i = 0; i < bad.size(); i++) {
            Test.assert(!new RunState().decode(bad[i], 1700000000, 61000));
        }
        // Marks outside [0, saved timer] are clamped, a NaN lap distance zeroed.
        var nan = Math.sqrt(-1.0);
        Test.assert(r.decode([2, 1700000000, 60000, 90000, nan, -5, nan, snap], 1700000000, 61000));
        Test.assert(r.lapStartMs == 60000 && r.stepStartMs == 0);
        Test.assert(near(r.lapStartDist, 0.0, 0.0001));
        Test.assert(near(r.stepStartDist, 0.0, 0.0001));
        // A corrupt tracker part passes decode but not the tracker.
        Test.assert(r.decode([2, 1700000000, 60000, 0, 0.0, 0, 0.0, [nan, 1.0, 1, 0.0]], 1700000000, 61000));
        Test.assert(!new CourseTracker().restore(r.tracker));
        return true;
    }

    // Loop course: the watch snaps to the finish (dtd 0) at the start line.
    // Pre-start preview keeps the largest value, so the length is right.
    (:test)
    function courseTrackerPreviewIgnoresFinishSnap(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.preview(21097.5);
        c.preview(3.0);
        c.preview(null);
        Test.assert(c.hasCourse());
        Test.assert(near(c.lengthMeters(), 21097.5, 0.1));
        c.update(0.0, 21097.5);
        c.update(500.0, 20600.0);
        Test.assert(near(c.courseDist, 497.5, 0.1));
        return true;
    }

    // Preview saw the walk to the start line (course 8453 m + 16 m lead-in).
    // The first reading after START drops it: distance starts at 0 and the
    // finish reads the course length. A start 500 m into the course keeps it.
    (:test)
    function courseTrackerDropsLeadIn(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.preview(8469.0);
        c.update(0.0, 8453.0);
        Test.assert(near(c.courseDist, 0.0, 0.01));
        Test.assert(near(c.lengthMeters(), 8453.0, 0.1));
        c.update(8460.0, 0.0);
        Test.assert(near(c.courseDist, 8453.0, 0.1));
        var d = new CourseTracker();
        d.preview(8453.0);
        d.update(0.0, 7953.0);
        Test.assert(near(d.courseDist, 500.0, 0.1));
        return true;
    }

    // First reading is the distance to the start point (300 m); the real
    // course (21 km) appears a little later. The length re-locks upward.
    (:test)
    function courseTrackerRelocksEarly(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.update(0.0, 300.0);
        c.update(100.0, 200.0);
        Test.assert(near(c.courseDist, 100.0, 0.1));
        c.update(300.0, 21097.5);
        Test.assert(near(c.lengthMeters(), 21197.5, 0.1));
        c.update(1300.0, 20097.5);
        Test.assert(near(c.courseDist, 1100.0, 0.1));
        // Late in the run a bigger dtd (wrong-lap snap) must NOT re-lock.
        c.update(12000.0, 9297.5);
        Test.assert(near(c.courseDist, 11900.0, 0.1));
        c.update(12100.0, 25000.0);
        Test.assert(near(c.lengthMeters(), 21197.5, 0.1));
        Test.assert(near(c.courseDist, 11900.0, 0.1));
        return true;
    }

    // Course value stuck while GPS keeps moving: after 20 s and 50 m switch
    // to GPS distance (OFF), then rejoin when the course value catches up.
    (:test)
    function courseTrackerStallDetection(logger as Logger) as Boolean {
        var c = new CourseTracker();
        var len = 10000.0;
        c.update(0.0, len);
        c.update(1000.0, 9000.0);
        var gps = 1000.0;
        for (var i = 1; i <= 19; i++) {
            gps += 3.0;
            c.update(gps, 9000.0);
        }
        Test.assert(c.mode == CourseTracker.MODE_COURSE);
        Test.assert(near(c.courseDist, 1000.0, 0.01));
        gps += 3.0;
        c.update(gps, 9000.0);
        Test.assert(c.mode == CourseTracker.MODE_OFF);
        Test.assert(near(c.courseDist, 1060.0, 0.01));
        gps += 3.0;
        c.update(gps, 9000.0);
        Test.assert(near(c.courseDist, 1063.0, 0.01));
        c.update(gps + 100.0, 8800.0);
        Test.assert(c.mode == CourseTracker.MODE_COURSE);
        Test.assert(near(c.courseDist, 1200.0, 0.01));
        return true;
    }

    // Official length only applies when the loaded course is within 5%.
    (:test)
    function courseTrackerOfficialMismatch(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.setOfficialLength(21097.5);
        c.preview(8046.0);   // a 5-mile training course with the race setting left on
        Test.assert(c.lengthMismatch);
        Test.assert(near(c.lengthMeters(), 8046.0, 0.1));
        c.update(0.0, 8046.0);
        c.update(4023.0, 4023.0);
        Test.assert(near(c.courseDist, 4023.0, 0.1));
        return true;
    }

    // No course at all: plain GPS distance.
    (:test)
    function courseTrackerNoCourse(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.update(0.0, null);
        c.update(500.0, null);
        Test.assert(c.mode == CourseTracker.MODE_GPS);
        Test.assert(near(c.courseDist, 500.0, 0.01));
        Test.assert(c.lengthMeters() == null);
        return true;
    }

    // Navigation started 400 m into the run: length = remaining + covered.
    (:test)
    function courseTrackerLateStart(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.update(0.0, null);
        c.update(400.0, null);
        c.update(410.0, 9600.0);
        Test.assert(near(c.lengthMeters(), 10000.0, 0.5));
        Test.assert(near(c.courseDist, 400.0, 0.5));
        c.update(1410.0, 8600.0);
        Test.assert(near(c.courseDist, 1400.0, 0.5));
        return true;
    }

    // GPX measures 21300 m; official 21097.5 m rescales to the official finish.
    (:test)
    function courseTrackerOfficialLength(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.setOfficialLength(21097.5);
        c.update(0.0, 21300.0);
        c.update(10650.0, 10650.0);
        Test.assert(near(c.courseDist, 21097.5 / 2, 1.0));
        c.update(21400.0, 0.0);
        Test.assert(near(c.courseDist, 21097.5, 1.0));
        Test.assert(near(c.lengthMeters(), 21097.5, 0.1));
        return true;
    }

    // Distance to go = course length - course distance; null without a course.
    (:test)
    function courseTrackerRemaining(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.update(0.0, null);
        Test.assert(c.remainingMeters() == null);
        c.update(10.0, 10000.0);
        c.update(3100.0, 7000.0);
        Test.assert(near(c.remainingMeters(), 7000.0, 0.5));
        // Off course: to-go shrinks with GPS progress.
        c.update(3200.0, null);
        Test.assert(near(c.remainingMeters(), 6900.0, 0.5));
        // Past the finish: clamps at zero.
        c.update(20000.0, null);
        Test.assert(near(c.remainingMeters(), 0.0, 0.01));
        return true;
    }

    // ---- WorkoutTarget -----------------------------------------------------

    // Speed target in mm/s: 2.9-3.1 m/s. Low is the slow bound.
    (:test)
    function workoutTargetPace(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 2900, 3100, null);
        Test.assert(w.kind == WorkoutTarget.KIND_PACE);
        Test.assert(near(w.low, 2.9, 0.0001));
        Test.assert(near(w.high, 3.1, 0.0001));
        Test.assert(w.evaluate(3.0, null) == WorkoutTarget.STATUS_ON);
        Test.assert(w.evaluate(3.3, null) == WorkoutTarget.STATUS_FAST);
        Test.assert(w.evaluate(2.5, null) == WorkoutTarget.STATUS_SLOW);
        Test.assert(w.evaluate(null, null) == WorkoutTarget.STATUS_NONE);
        // Reversed order is normalised.
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 3100, 2900, null);
        Test.assert(near(w.low, 2.9, 0.0001));
        return true;
    }

    // A zero bound is open on that side: "faster than 9:00" must not flag
    // faster running as TOO FAST.
    (:test)
    function workoutTargetOneSided(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 0, 3000, null);
        Test.assert(w.kind == WorkoutTarget.KIND_PACE);
        Test.assert(w.openLow());
        Test.assert(w.evaluate(2.0, null) == WorkoutTarget.STATUS_ON);
        Test.assert(w.evaluate(3.5, null) == WorkoutTarget.STATUS_FAST);
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 3000, 0, null);
        Test.assert(w.openHigh());
        w.status = WorkoutTarget.STATUS_NONE;
        Test.assert(w.evaluate(5.0, null) == WorkoutTarget.STATUS_ON);
        Test.assert(w.evaluate(2.5, null) == WorkoutTarget.STATUS_SLOW);
        return true;
    }

    // Stop speed: 65% of the slow bound, else a brisk walk (open slow bound,
    // HR target, no target).
    (:test)
    function workoutTargetStopSpeed(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        Test.assert(near(w.stopSpeed(), 1.6, 0.0001));
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 2800, 3000, null);
        Test.assert(near(w.stopSpeed(), 1.82, 0.0001));
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 0, 3000, null);
        Test.assert(near(w.stopSpeed(), 1.6, 0.0001));
        w.setFrom(Activity.WORKOUT_STEP_TARGET_HEART_RATE, 240, 260, null);
        Test.assert(near(w.stopSpeed(), 1.6, 0.0001));
        return true;
    }

    // Firmware that hands speed targets over in m/s (an FR965 run with v0.2.0, the
    // simulator): read as m/s, not divided down to a crawl that makes
    // standing still read as SLOW DOWN.
    (:test)
    function workoutTargetPaceMps(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 3.138, 3.416, null);
        Test.assert(w.kind == WorkoutTarget.KIND_PACE);
        Test.assert(near(w.low, 3.138, 0.0001));
        Test.assert(near(w.high, 3.416, 0.0001));
        Test.assert(w.evaluate(0.2, null) == WorkoutTarget.STATUS_SLOW);
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 3, 4, null);   // whole m/s as Numbers
        Test.assert(near(w.high, 4.0, 0.0001));
        return true;
    }

    // Hysteresis: leaving the range needs 1.5% beyond it; coming back needs
    // to be inside it.
    (:test)
    function workoutTargetHysteresis(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 2900, 3100, null);
        Test.assert(w.evaluate(3.0, null) == WorkoutTarget.STATUS_ON);
        Test.assert(w.evaluate(3.13, null) == WorkoutTarget.STATUS_ON);   // < 1.5% over
        Test.assert(w.evaluate(3.16, null) == WorkoutTarget.STATUS_FAST);
        Test.assert(w.evaluate(3.11, null) == WorkoutTarget.STATUS_FAST); // still just over
        Test.assert(w.evaluate(3.09, null) == WorkoutTarget.STATUS_ON);
        Test.assert(w.evaluate(2.87, null) == WorkoutTarget.STATUS_ON);   // < 1.5% under
        Test.assert(w.evaluate(2.85, null) == WorkoutTarget.STATUS_SLOW);
        return true;
    }

    // Goal pace fallback: 9:00/mi with 10 s leeway when no workout target.
    (:test)
    function workoutTargetGoal(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setGoal(540.0, Fmt.M_PER_MI, 10.0);
        Test.assert(w.kind == WorkoutTarget.KIND_PACE);
        Test.assert(w.source == WorkoutTarget.SOURCE_GOAL);
        Test.assert(near(Fmt.M_PER_MI / w.low, 550.0, 0.5));
        Test.assert(near(Fmt.M_PER_MI / w.high, 530.0, 0.5));
        // A real workout target wins over the goal.
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 2900, 3100, null);
        Test.assert(near(w.low, 2.9, 0.001));
        return true;
    }

    // Zero speed target (e.g. %-based bug) means no target.
    (:test)
    function workoutTargetZeroIsNone(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 0, 0, null);
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        w.setFrom(Activity.WORKOUT_STEP_TARGET_OPEN, 0, 0, null);
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        Test.assert(w.evaluate(3.0, 150) == WorkoutTarget.STATUS_NONE);
        return true;
    }

    // HR: bpm + 100 encoding, zone number, and percent of max.
    (:test)
    function workoutTargetHeartRate(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setFrom(Activity.WORKOUT_STEP_TARGET_HEART_RATE, 245, 255, null);
        Test.assert(w.kind == WorkoutTarget.KIND_HR);
        Test.assert(near(w.low, 145.0, 0.01) && near(w.high, 155.0, 0.01));
        Test.assert(w.evaluate(null, 160) == WorkoutTarget.STATUS_FAST);
        Test.assert(w.evaluate(null, 150) == WorkoutTarget.STATUS_ON);
        Test.assert(w.evaluate(null, 140) == WorkoutTarget.STATUS_SLOW);

        var zones = [100, 120, 140, 155, 170, 190] as Array<Number>;
        w.setFrom(Activity.WORKOUT_STEP_TARGET_HEART_RATE, 2, 2, zones);
        Test.assert(near(w.low, 120.0, 0.01) && near(w.high, 140.0, 0.01));

        w.setFrom(Activity.WORKOUT_STEP_TARGET_HEART_RATE, 70, 80, zones);
        Test.assert(near(w.low, 133.0, 0.01) && near(w.high, 152.0, 0.01));
        return true;
    }

    // Goal heart rate setting: zone, zone range, bpm range, ceiling.
    (:test)
    function workoutTargetGoalHrParse(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        var zones = [100, 120, 140, 155, 170, 190] as Array<Number>;
        var r = w.parseHr("2", zones) as Array<Float>;
        Test.assert(near(r[0], 120.0, 0.01) && near(r[1], 140.0, 0.01));
        r = w.parseHr(" 1-2 ", zones) as Array<Float>;
        Test.assert(near(r[0], 100.0, 0.01) && near(r[1], 140.0, 0.01));
        r = w.parseHr("145-130", null) as Array<Float>;
        Test.assert(near(r[0], 130.0, 0.01) && near(r[1], 145.0, 0.01));
        r = w.parseHr("145", null) as Array<Float>;
        Test.assert(near(r[0], 0.0, 0.01) && near(r[1], 145.0, 0.01));
        return true;
    }

    // Goal pace leads, with the goal HR top as a ceiling; without a pace the
    // goal HR is the target; a ceiling-only goal never says HR LOW.
    (:test)
    function workoutTargetGoalHr(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setGoal(540.0, Fmt.M_PER_MI, 10.0);
        w.setGoalHr("130-145");
        Test.assert(w.kind == WorkoutTarget.KIND_PACE && w.source == WorkoutTarget.SOURCE_GOAL);
        Test.assert(w.hrOverCap(146) && !w.hrOverCap(145));

        w.setGoal(0.0, Fmt.M_PER_MI, 10.0);   // no pace: HR is the target
        Test.assert(w.kind == WorkoutTarget.KIND_HR && w.source == WorkoutTarget.SOURCE_GOAL);
        Test.assert(near(w.low, 130.0, 0.01) && near(w.high, 145.0, 0.01));
        Test.assert(!w.hrOverCap(170));
        Test.assert(w.evaluate(3.0, 150) == WorkoutTarget.STATUS_FAST);
        Test.assert(w.evaluate(3.0, 120) == WorkoutTarget.STATUS_SLOW);

        w.setGoalHr("150");
        Test.assert(near(w.low, 0.0, 0.01) && near(w.high, 150.0, 0.01));
        w.status = WorkoutTarget.STATUS_NONE;
        Test.assert(w.evaluate(null, 60) == WorkoutTarget.STATUS_ON);
        Test.assert(w.evaluate(null, 160) == WorkoutTarget.STATUS_FAST);

        w.setGoalHr("");                      // clearing HR too: no goal at all
        Test.assert(!w.hasGoalHr());
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        return true;
    }

    // On a pace step the goal HR's top is a ceiling for the HR colour; not on
    // HR steps (the band judges those), rest steps, or without a goal HR.
    (:test)
    function workoutTargetHrCap(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setGoalHr("130-148");
        Test.assert(!w.hrOverCap(170));                 // goal HR target: the band judges it
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 3000, 3300, null);
        Test.assert(w.kind == WorkoutTarget.KIND_PACE);
        Test.assert(w.hrOverCap(149));
        Test.assert(!w.hrOverCap(148));
        Test.assert(!w.hrOverCap(null));
        w.isRest = true;
        Test.assert(!w.hrOverCap(170));
        w.isRest = false;
        w.setFrom(Activity.WORKOUT_STEP_TARGET_HEART_RATE, 240, 250, null);
        Test.assert(w.kind == WorkoutTarget.KIND_HR && !w.hrOverCap(170));
        var n = new WorkoutTarget();                    // no goal HR: never
        n.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, 3000, 3300, null);
        Test.assert(!n.hrOverCap(200));
        return true;
    }

    // Timed-step length for the countdown: seconds or ms by size; other
    // duration types (distance, open) and junk give 0 (count up).
    (:test)
    function workoutTargetTimedStep(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_TIME, 420), 420000);
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_TIME, 420000), 420000);
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_TIME, 20000), 20000);
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_TIME, 60.0), 60000);
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_DISTANCE, 1609), 0);
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_OPEN, 0), 0);
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_TIME, 0), 0);
        Test.assertEqual(w.timedStepMs(Activity.WORKOUT_STEP_DURATION_TIME, -5), 0);
        Test.assertEqual(w.timedStepMs(null, null), 0);
        return true;
    }

    // Gel reminders: first at 45 min, then every 30, once each, shown a
    // minute; off at 0; a restore catches up without repeating.
    (:test)
    function gelReminder(logger as Logger) as Boolean {
        var g = new GelReminder();
        Test.assert(!g.check(5000000));                 // off by default
        g.setTimes(45, 30);
        Test.assert(!g.check(44 * 60000));
        Test.assert(g.check(45 * 60000) && g.count == 1);
        Test.assert(!g.check(45 * 60000 + 1000));       // once
        Test.assert(g.showing(45 * 60000 + 59000) && !g.showing(46 * 60000));
        Test.assert(!g.check(74 * 60000));
        Test.assert(g.check(75 * 60000) && g.count == 2);
        Test.assertEqual(g.dueBy(135 * 60000), 4);
        g.reset();
        g.skipTo(80 * 60000);                           // reloaded mid-run
        Test.assert(g.count == 2 && !g.showing(80 * 60000) && !g.check(80 * 60000));
        Test.assert(g.check(105 * 60000) && g.count == 3);
        g.setTimes(45, 0);                              // just one
        Test.assertEqual(g.dueBy(300 * 60000), 1);
        g.setTimes(0, 30);
        Test.assertEqual(g.dueBy(300 * 60000), 0);
        g.setTimes(-5, -5);                             // junk = off
        Test.assertEqual(g.dueBy(300 * 60000), 0);
        return true;
    }

    // On-watch settings: list focus and picker start positions.
    (:test)
    function settingsIndexes(logger as Logger) as Boolean {
        var v = [0, 30, 40, 45, 60] as Array<Number>;
        Test.assertEqual(SettingsLists.indexOf(v, 45), 3);
        Test.assertEqual(SettingsLists.indexOf(v, 50), 3);     // phone-set value between steps
        Test.assertEqual(SettingsLists.indexOf(v, -5), 0);
        Test.assertEqual(SettingsLists.indexOf(v, 500), 4);
        var secs = new NumberFactory(0, 55, 5, true);
        Test.assertEqual(secs.getSize(), 12);
        Test.assertEqual(secs.indexOf(20), 4);
        Test.assertEqual(secs.indexOf(17), 3);                 // 9:17 starts at 9:15
        Test.assertEqual(secs.getValue(4) as Number, 20);
        var bpm = new NumberFactory(90, 200, 1, false);
        Test.assertEqual(bpm.indexOf(148), 58);
        Test.assertEqual(bpm.indexOf(40), 0);
        Test.assertEqual(bpm.indexOf(250), 110);
        Test.assertEqual(SettingsLists.all().size(), 6);
        return true;
    }

    // ---- Robustness: hostile and degenerate inputs -------------------------

    // Garbage from the watch must never throw or produce negative distance.
    (:test)
    function trackerHostileInputs(logger as Logger) as Boolean {
        var c = new CourseTracker();
        c.preview(-5.0);
        c.preview(0.0);
        Test.assert(!c.hasCourse());
        c.update(0.0, -100.0);          // negative dtd treated as no course value
        c.update(-50.0, null);          // GPS going backwards: ignored
        Test.assert(c.courseDist >= 0.0);
        c.update(1000000.0, 0.0);       // dtd 0 with a huge GPS jump
        Test.assert(c.courseDist >= 0.0);
        Test.assert(c.remainingMeters() == null || (c.remainingMeters() as Float) >= 0.0);
        c.setOfficialLength(-1.0);
        c.setOfficialLength(0.0);
        return true;
    }

    (:test)
    function paceBufferHostileInputs(logger as Logger) as Boolean {
        var b = new PaceBuffer(4, 2000);
        Test.assert(b.rollingSecPerMeter(0, 0.0, 1609.344) == null);
        Test.assert(b.smoothedSpeed(0, 0.0, 30000) == null);
        Test.assert(b.timeAtDistance(10.0) == null);
        Test.assert(b.distanceAtTime(10) == null);
        b.add(0, 0.0);
        b.add(2000, 0.0);          // no movement
        b.add(4000, 0.0);
        Test.assert(b.smoothedSpeed(6000, 0.0, 30000) == 0.0);
        Test.assert(b.rollingSecPerMeter(6000, 0.0, 1.0) == null);
        // Window of zero or negative metres must not divide by zero.
        Test.assert(b.rollingSecPerMeter(6000, 100.0, 0.0) == null);
        // Tiny capacity wraps without error.
        for (var i = 0; i < 50; i++) {
            b.add(10000 + i * 2000, i * 10.0);
        }
        Test.assert(b.size() == 4);
        return true;
    }

    (:test)
    function workoutTargetHostileInputs(logger as Logger) as Boolean {
        var w = new WorkoutTarget();
        w.setFrom(null, null, null, null);
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        w.setFrom(Activity.WORKOUT_STEP_TARGET_HEART_RATE, 3, 3, null);      // zone but no zones known
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        w.setFrom(Activity.WORKOUT_STEP_TARGET_HEART_RATE, 3, 3, [] as Array<Number>);
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        w.setFrom(Activity.WORKOUT_STEP_TARGET_SPEED, -5, -5, null);
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        w.setFrom(99, 1, 2, null);                                           // unknown target type
        Test.assert(w.kind == WorkoutTarget.KIND_NONE);
        Test.assert(w.evaluate(null, null) == WorkoutTarget.STATUS_NONE);
        w.setGoal(-1.0, Fmt.M_PER_MI, 10.0);
        Test.assert(w.goalSpeed() == 0.0);
        w.setGoal(540.0, Fmt.M_PER_MI, -10.0);                              // negative leeway = zero
        Test.assert(near(w.low, w.high, 0.0001));
        var zones = [100, 120, 140, 155, 170, 190] as Array<Number>;
        var bad = ["abc", "-", "-145", "2-", "0", "6", "29", "251", "1000", "9-200",
                   "130-145-150", "13O", "1.5", "2-130"] as Array<String>;
        for (var i = 0; i < bad.size(); i++) {
            Test.assert(w.parseHr(bad[i], zones) == null);
        }
        Test.assert(w.parseHr("2", null) == null);                          // zone but no zones known
        Test.assert(w.parseHr("2", [120] as Array<Number>) == null);
        w.setGoalHr("junk");
        Test.assert(!w.hasGoalHr());
        return true;
    }

    (:test)
    function fmtHostileInputs(logger as Logger) as Boolean {
        Test.assertEqual(Fmt.pace(-1.0), "--:--");
        Test.assertEqual(Fmt.pace(999999.0), "--:--");
        Test.assertEqual(Fmt.paceFromSpeed(0.0, Fmt.M_PER_MI), "--:--");
        Test.assertEqual(Fmt.paceFromSpeed(null, Fmt.M_PER_MI), "--:--");
        Test.assertEqual(Fmt.timer(-5000), "0:00");
        Test.assert(near(Fmt.parsePace("   "), 0.0, 0.0001));
        Test.assert(near(Fmt.parsePace(":"), 0.0, 0.0001));
        Test.assert(near(Fmt.parsePace("1:00"), 0.0, 0.0001));   // below 2:00 floor
        Test.assert(near(Fmt.parsePace("45:00"), 0.0, 0.0001));  // above 30:00 ceiling
        Test.assert(near(Fmt.parsePace("9:00:00"), 0.0, 0.0001));
        Test.assert(near(Fmt.parsePace("-9:00"), 0.0, 0.0001));
        return true;
    }

    // ---- Efficiency: no heap growth over a long run ------------------------

    // Simulates an hour of once-a-second updates through every model and
    // asserts the heap does not grow. The buffers are allocated once; the
    // per-second path must not allocate anything that survives.
    (:test)
    function noHeapGrowthOverAnHour(logger as Logger) as Boolean {
        var c = new CourseTracker();
        var b = new PaceBuffer(900, 2000);
        var w = new WorkoutTarget();
        w.setGoal(540.0, Fmt.M_PER_MI, 10.0);
        var len = 21097.5;
        // Warm up so lazy allocations happen before measuring.
        for (var s = 1; s <= 600; s++) {
            c.update(s * 3.0, len - s * 2.97);
            b.add(s * 1000, c.courseDist);
            w.evaluate(b.smoothedSpeed(s * 1000, c.courseDist, 30000), 150);
            b.rollingSecPerMeter(s * 1000, c.courseDist, Fmt.M_PER_MI);
        }
        var before = System.getSystemStats().usedMemory;
        for (var s = 601; s <= 4200; s++) {
            c.update(s * 3.0, len - s * 2.97);
            b.add(s * 1000, c.courseDist);
            w.evaluate(b.smoothedSpeed(s * 1000, c.courseDist, 30000), 150);
            b.rollingSecPerMeter(s * 1000, c.courseDist, Fmt.M_PER_MI);
            Fmt.pace(538.0);
            Fmt.timer(s * 1000);
        }
        var after = System.getSystemStats().usedMemory;
        logger.debug("heap before=" + before + " after=" + after);
        Test.assert(after - before < 2048);
        return true;
    }

    // ---- LapLogic ----------------------------------------------------------

    // The hero splits only once LAP has been pressed, and never in a workout.
    (:test)
    function lapSplitOnlyAfterLap(logger as Logger) as Boolean {
        Test.assert(!LapLogic.split(0, false));          // no lap yet
        Test.assert(LapLogic.split(600000, false));      // lap pressed
        Test.assert(!LapLogic.split(600000, true));      // workout: steps, not laps
        Test.assert(!LapLogic.split(0, true));
        return true;
    }

    // Right-hand pace: rolling until a lap, then the lap's average until the
    // lap is a full window long, then rolling again; the lap setting and a
    // workout step win.
    (:test)
    function lapRightPaceMode(logger as Logger) as Boolean {
        var mi = Fmt.M_PER_MI;
        // No lap: rolling, however short the run.
        Test.assertEqual(LapLogic.rightMode(false, 0, 0, 200.0, mi), LapLogic.RIGHT_ROLLING);
        Test.assertEqual(LapLogic.rightMode(false, 0, 0, 5000.0, mi), LapLogic.RIGHT_ROLLING);
        // Lap pressed: its average for the first mile of the lap...
        Test.assertEqual(LapLogic.rightMode(false, 0, 600000, 0.0, mi), LapLogic.RIGHT_LAP_AVG);
        Test.assertEqual(LapLogic.rightMode(false, 0, 600000, 1609.0, mi), LapLogic.RIGHT_LAP_AVG);
        // ...then the rolling mile, which now lies inside the lap.
        Test.assertEqual(LapLogic.rightMode(false, 0, 600000, 1609.344, mi), LapLogic.RIGHT_ROLLING);
        Test.assertEqual(LapLogic.rightMode(false, 0, 600000, 3000.0, mi), LapLogic.RIGHT_ROLLING);
        // A km window flips back sooner.
        Test.assertEqual(LapLogic.rightMode(false, 2, 600000, 999.0, Fmt.M_PER_KM), LapLogic.RIGHT_LAP_AVG);
        Test.assertEqual(LapLogic.rightMode(false, 2, 600000, 1000.0, Fmt.M_PER_KM), LapLogic.RIGHT_ROLLING);
        // "Lap average" setting: always the lap pace, lap or not.
        Test.assertEqual(LapLogic.rightMode(false, 3, 0, 200.0, mi), LapLogic.RIGHT_LAP);
        Test.assertEqual(LapLogic.rightMode(false, 3, 600000, 200.0, mi), LapLogic.RIGHT_LAP);
        // Workout: the step's LAST 30S whatever else is set.
        Test.assertEqual(LapLogic.rightMode(true, 0, 600000, 200.0, mi), LapLogic.RIGHT_STEP);
        Test.assertEqual(LapLogic.rightMode(true, 3, 0, 200.0, mi), LapLogic.RIGHT_STEP);
        // A hostile negative lap distance (restore clamps it; belt and braces).
        Test.assertEqual(LapLogic.rightMode(false, 0, 600000, -50.0, mi), LapLogic.RIGHT_LAP_AVG);

        // Only the overall-run paces fall back to the dimmed average.
        Test.assert(LapLogic.fallsBackToAverage(LapLogic.RIGHT_ROLLING));
        Test.assert(LapLogic.fallsBackToAverage(LapLogic.RIGHT_LAP));
        Test.assert(!LapLogic.fallsBackToAverage(LapLogic.RIGHT_LAP_AVG));
        Test.assert(!LapLogic.fallsBackToAverage(LapLogic.RIGHT_STEP));
        return true;
    }

    // Lap distance comes from GPS distance scaled to the course, and the lap
    // has no pace in its first 10 s.
    (:test)
    function lapDistanceAndPace(logger as Logger) as Boolean {
        Test.assertEqual(LapLogic.lapMeters(5000.0, 4000.0, 1.0), 1000.0);
        var m = LapLogic.lapMeters(5000.0, 4000.0, 0.99);
        Test.assert(m > 989.9 && m < 990.1);
        Test.assertEqual(LapLogic.lapMeters(4000.0, 4000.0, 1.0), 0.0);
        Test.assertEqual(LapLogic.lapMeters(3990.0, 4000.0, 1.0), 0.0);   // never negative

        Test.assert(LapLogic.secPerMeter(0, 0.0) == null);
        Test.assert(LapLogic.secPerMeter(9999, 30.0) == null);            // too young
        var p = LapLogic.secPerMeter(10000, 30.0);
        Test.assert(p != null && (p as Float) > 0.333 && (p as Float) < 0.334);
        Test.assert(LapLogic.secPerMeter(60000, 5.0) == null);            // standing still
        p = LapLogic.secPerMeter(300000, 1000.0);
        Test.assert(p != null && (p as Float) > 0.2999 && (p as Float) < 0.3001);
        return true;
    }

    // Band line 2 after a lap: FIN alone, both on one line when they fit,
    // else 3 s turns on timer time, starting with the band's own text.
    (:test)
    function lapBandLine2(logger as Logger) as Boolean {
        Test.assertEqual(LapLogic.bandLine2("", "1:57:35", false, 0), "FIN 1:57:35");
        Test.assertEqual(LapLogic.bandLine2("", "1:57:35", true, 4000), "FIN 1:57:35");
        Test.assertEqual(LapLogic.bandLine2("ON GOAL", "1:57:35", true, 4000), "ON GOAL · 1:57:35");
        Test.assertEqual(LapLogic.bandLine2("AHEAD 0:09", "1:57:35", false, 0), "AHEAD 0:09");
        Test.assertEqual(LapLogic.bandLine2("AHEAD 0:09", "1:57:35", false, 2999), "AHEAD 0:09");
        Test.assertEqual(LapLogic.bandLine2("AHEAD 0:09", "1:57:35", false, 3000), "FIN 1:57:35");
        Test.assertEqual(LapLogic.bandLine2("AHEAD 0:09", "1:57:35", false, 5999), "FIN 1:57:35");
        Test.assertEqual(LapLogic.bandLine2("AHEAD 0:09", "1:57:35", false, 6000), "AHEAD 0:09");
        return true;
    }

    // ---- Fmt ---------------------------------------------------------------

    (:test)
    function fmtValues(logger as Logger) as Boolean {
        Test.assertEqual(Fmt.pace(538.4), "8:58");
        Test.assertEqual(Fmt.pace(539.6), "9:00");
        Test.assertEqual(Fmt.pace(null), "--:--");
        Test.assertEqual(Fmt.timer(2621000), "43:41");
        Test.assertEqual(Fmt.timer(5461000), "1:31:01");
        Test.assertEqual(Fmt.timerShort(2621000), "43:41");
        Test.assertEqual(Fmt.timerShort(5461000), "1:31");
        Test.assertEqual(Fmt.timerShort(-5000), "0:00");
        Test.assertEqual(Fmt.dist(7837.0, Fmt.M_PER_MI), "4.87");
        Test.assert(near(Fmt.parsePace("9:00"), 540.0, 0.01));
        Test.assert(near(Fmt.parsePace(" 8:45 "), 525.0, 0.01));
        Test.assert(near(Fmt.parsePace("9.5"), 570.0, 0.01));
        Test.assert(near(Fmt.parsePace(""), 0.0, 0.01));
        Test.assert(near(Fmt.parsePace("abc"), 0.0, 0.01));
        Test.assert(near(Fmt.parsePace("9:75"), 0.0, 0.01));
        return true;
    }
}
