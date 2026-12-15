// Normalize each axis so even a narrow tile has usable top and bottom targets.
function zoneAt(r, x, y) {
    const dx = (x - r.x) / r.w - 0.5;
    const dy = (y - r.y) / r.h - 0.5;
    if (Math.max(Math.abs(dx), Math.abs(dy)) <= 1 / 6) {
        return "center";
    }
    if (Math.abs(dx) > Math.abs(dy)) {
        return dx < 0 ? "left" : "right";
    }
    return dy < 0 ? "top" : "bottom";
}

function zoneRect(r, zone) {
    const w = r.w / 3, h = r.h / 3;
    switch (zone) {
    case "left":
        return { x: r.x, y: r.y, w, h: r.h };
    case "right":
        return { x: r.x + 2 * w, y: r.y, w, h: r.h };
    case "top":
        return { x: r.x, y: r.y, w: r.w, h };
    case "bottom":
        return { x: r.x, y: r.y + 2 * h, w: r.w, h };
    default:
        return { x: r.x + w, y: r.y + h, w, h };
    }
}

// Skip occupied IDs if the visible numbering has gaps.
function nextWorkspace(workspaces) {
    return workspaces.reduce((n, ws) => Math.max(n, ws.wsId), workspaces.length) + 1;
}

// Compare the dragged card with fixed insertion points. A small dead band
// keeps a stationary pointer near a midpoint from flipping the order.
function insertionIndex(entries, from, current, x) {
    const width = entries[from].deskW;
    const slot = i => i <= from ? entries[i].x : entries[i].x + entries[i].deskW - width;
    const midpoint = i => (slot(i) + slot(i + 1)) / 2;
    while (current + 1 < entries.length && x > midpoint(current) + 4)
        ++current;
    while (current > 0 && x < midpoint(current - 1) - 4)
        --current;
    return current;
}

// In drag order, each following workspace takes its predecessor's ID.
function workspacePath(entries, from, to) {
    const path = entries.slice(Math.min(from, to), Math.max(from, to) + 1).map(e => e.wsId);
    return from > to ? path.reverse() : path;
}

function rotatedIds(path) {
    const next = {};
    let vacant = path[path.length - 1];
    for (const id of path) {
        next[id] = vacant;
        vacant = id;
    }
    return next;
}

// A custom display name travels with its workspace. Only default numeric
// labels change when Hyprland assigns new IDs.
function reorderDesks(desks, next) {
    return desks.map(d => {
        const wsId = next[d.wsId];
        if (!wsId) {
            return d;
        }
        const name = d.name === String(d.wsId) ? String(wsId) : d.name;
        return Object.assign({}, d, { wsId, name });
    }).sort((a, b) => a.wsId - b.wsId);
}

// The pointer selects a third, but Dwindle initially divides the tile in half.
function splitTile(tile, side) {
    const horizontal = side === "left" || side === "right";
    const first = Object.assign({}, tile);
    const size = horizontal ? "gw" : "gh";
    const position = horizontal ? "gx" : "gy";
    first[size] /= 2;
    const second = Object.assign({}, first);
    second[position] += first[size];
    return side === "left" || side === "top"
        ? { inserted: first, remaining: second }
        : { inserted: second, remaining: first };
}
