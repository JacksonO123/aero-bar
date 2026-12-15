import QtTest
import "../utils/bedtime.js" as Schedule

TestCase {
    name: "Bedtime"

    readonly property var daily: ({ wake: false, time: 23 * 60, sleep: 465, buffer: 30 })
    readonly property double base: new Date(2026, 11, 13, 23).getTime()
    readonly property int minute: 60000

    function test_input() {
        compare(Schedule.parse("7:45"), 465);
        compare(Schedule.format(30), "00:30");
        compare(Schedule.parse("24:00"), -1);
        compare(Schedule.parse("2:60"), -1);
        compare(Schedule.parse("1:2"), -1);
    }

    function test_invalidPreferences() {
        const valid = Object.assign({ enabled: true }, daily);
        verify(Schedule.readDaily(valid).enabled);
        compare(Schedule.readDaily(null), Schedule.defaults());
        compare(Schedule.readDaily({}), Schedule.defaults());
        for (const bad of [{ time: 1440 }, { wake: 1 }, { sleep: 0 }, { buffer: -1 }, { sleep: 1410 }])
            compare(Schedule.readDaily(Object.assign({}, valid, bad)), Schedule.defaults());
        const night = Schedule.replacement(base, daily);
        compare(Schedule.readException(null, daily), null);
        compare(Schedule.readException({ base }, daily), null);
        compare(Schedule.readException(Object.assign({}, night, { end: base }), daily), null);
    }

    function test_clockInput() {
        compare(Schedule.parseClock("12:00", false), 0);
        compare(Schedule.parseClock("12:00", true), 720);
        compare(Schedule.parseClock("1:05", true), 785);
        compare(Schedule.parseClock("00:30", false), -1);
        compare(Schedule.parseClock("13:00", true), -1);
        compare(Schedule.parseClock("9:60", false), -1);
        for (let time = 0; time < 1440; ++time)
            compare(Schedule.parseClock(Schedule.formatClock(time), time >= 720), time);
    }

    function test_wake() {
        const wake = { wake: true, time: 7 * 60 + 15, sleep: 465, buffer: 30 };
        const night = Schedule.upcoming(base - minute, wake, null);
        compare(night.start, base);
        compare(night.end, new Date(2026, 11, 14, 7, 15).getTime());
        compare(Schedule.upcoming(night.end, wake, null).start, base + 1440 * minute);
    }

    function test_warning() {
        verify(!Schedule.shouldWarn(base - 16 * minute, base, 0));
        verify(Schedule.shouldWarn(base - 15 * minute, base, 0));
        verify(!Schedule.shouldWarn(base - 14 * minute, base, base));
        verify(!Schedule.shouldWarn(base, base, 0));
    }

    function test_snooze() {
        compare(Schedule.slot(base + 5 * minute - 1, base), base);
        compare(Schedule.slot(base + 5 * minute, base), base + 5 * minute);
        compare(Schedule.slot(base + 65 * minute, base), base + 65 * minute);
    }

    function test_exception() {
        for (const wake of [false, true]) {
            const change = Schedule.replacement(base, { wake, time: wake ? 555 : 60, sleep: 465, buffer: 30 });
            const delayed = base + 120 * minute;
            compare(change.start, delayed);
            compare(Schedule.upcoming(base - minute, daily, change).start, delayed);
            compare(Schedule.upcoming(base + minute, daily, change).start, delayed);
            compare(Schedule.upcoming(delayed, daily, change).start, delayed);
            compare(Schedule.upcoming(change.end, daily, change).start, base + 1440 * minute);
        }
    }

    function test_legacyException() {
        const old = { base, start: base + 60 * minute, end: base + 555 * minute, wake: false, time: 0 };
        const tonight = Schedule.upcoming(base, daily, Schedule.readException(old, daily));
        compare(tonight.start, old.start);
        compare(tonight.time, 0);
        compare(tonight.sleep, daily.sleep);
        compare(tonight.buffer, daily.buffer);
    }

    function test_customSleepTonight() {
        const change = Schedule.replacement(base, { wake: true, time: 420, sleep: 390, buffer: 15 });
        const tonight = Schedule.upcoming(base, daily, Schedule.readException(JSON.parse(JSON.stringify(change)), daily));
        compare(tonight.start, base + 75 * minute);
        compare(tonight.sleep, 390);
        compare(tonight.buffer, 15);
        const next = Schedule.upcoming(tonight.end, daily, change);
        compare(next.start, base + 1440 * minute);
        compare(next.end - next.start, 495 * minute);
    }

    function test_delayedNightAcrossSecondMidnight() {
        const change = Schedule.replacement(base, { wake: false, time: 120, sleep: 1350, buffer: 30 });
        const midnight = new Date(2026, 11, 15).getTime();
        compare(Schedule.upcoming(midnight, daily, change).start, change.start);
        compare(Schedule.upcoming(change.end, daily, change).start, base + 1440 * minute);
    }

    function test_earlierException() {
        const change = Schedule.replacement(base, { wake: false, time: 22 * 60, sleep: 465, buffer: 30 });
        compare(change.start, base - 60 * minute);
        compare(Schedule.upcoming(change.end, daily, change).start, base + 1440 * minute);
    }

    function test_clockChanges() {
        // Run with TZ=America/Los_Angeles to exercise both DST transitions.
        for (const day of [new Date(2026, 2, 8), new Date(2026, 10, 1)]) {
            const night = Schedule.occurrence(day, 0, { wake: true, time: 420, sleep: 465, buffer: 30 });
            compare(new Date(night.end).getHours(), 7);
            compare(night.end - night.start, 495 * minute);
            const direct = Schedule.occurrence(day, 0, daily);
            compare(new Date(direct.start).getHours(), 23);
        }
    }
}
