// Local calendar dates keep the chosen clock time across DST changes.
// Sleep and buffer are elapsed minutes, even on a clock-change night.
const minute = 60000;
const interval = 5 * minute;

function defaults() {
    return { enabled: false, wake: false, time: 23 * 60, sleep: 465, buffer: 30 };
}

function validDuration(sleep, buffer) {
    return Number.isInteger(sleep) && sleep > 0 && Number.isInteger(buffer) && buffer >= 0 && sleep + buffer < 1440;
}

function validSettings(value) {
    return value != null && typeof value.wake === "boolean"
        && Number.isInteger(value.time) && value.time >= 0 && value.time < 1440
        && validDuration(value.sleep, value.buffer);
}

function readDaily(value) {
    return validSettings(value) && typeof value.enabled === "boolean" ? value : defaults();
}

function readException(value, daily) {
    if (!value || !Number.isFinite(value.base) || !Number.isFinite(value.start) || !Number.isFinite(value.end))
        return null;

    // Older one-night overrides inherited both durations from the daily schedule.
    const night = Object.assign({ sleep: daily.sleep, buffer: daily.buffer }, value);
    return validSettings(night) && night.end - night.start === (night.sleep + night.buffer) * minute ? night : null;
}

function occurrence(day, offset, settings) {
    const { wake, time, sleep, buffer } = settings;
    const duration = (sleep + buffer) * minute;
    const at = new Date(day.getFullYear(), day.getMonth(), day.getDate() + offset,
                        Math.floor(time / 60), time % 60).getTime();
    const start = wake ? at - duration : at;
    return { start, end: start + duration, wake, time, sleep, buffer };
}

function upcoming(now, daily, exception) {
    // A delayed night may still be active after its original calendar day drops out of the search.
    if (exception && exception.start <= now && now < exception.end)
        return exception;

    const day = new Date(now);
    // Yesterday can still be active. A wake time can fall two dates ahead.
    for (let offset = -1; offset <= 2; ++offset) {
        const regular = occurrence(day, offset, daily);
        const night = exception?.base === regular.start ? exception : regular;
        if (night.end > now)
            return night;
    }
}

// Match the replacement to the same night, including moves across midnight.
function replacement(base, settings) {
    const day = new Date(base);
    let best = null;
    for (let offset = -1; offset <= 2; ++offset) {
        const night = occurrence(day, offset, settings);
        if (!best || Math.abs(night.start - base) < Math.abs(best.start - base))
            best = night;
    }
    best.base = base;
    return best;
}

function shouldWarn(now, start, warned) {
    return start !== warned && now >= start - 15 * minute && now < start;
}

function slot(now, start) {
    return start + Math.floor((now - start) / interval) * interval;
}

function parse(value) {
    const match = /^(\d{1,2}):([0-5]\d)$/.exec(value.trim());
    return match && Number(match[1]) < 24 ? Number(match[1]) * 60 + Number(match[2]) : -1;
}

function format(minutes) {
    return String(Math.floor(minutes / 60)).padStart(2, "0") + ":" + String(minutes % 60).padStart(2, "0");
}

function parseClock(value, pm) {
    const minutes = parse(value);
    if (minutes < 60 || minutes >= 13 * 60)
        return -1;
    return minutes % 720 + (pm ? 720 : 0);
}

function formatClock(minutes) {
    return (Math.floor(minutes / 60) % 12 || 12) + ":" + String(minutes % 60).padStart(2, "0");
}
