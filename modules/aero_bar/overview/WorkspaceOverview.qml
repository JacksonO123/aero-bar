pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../components"
import "../../../services"
import "../../../utils/constants.js" as Constants
import "../../../utils/overview.js" as Overview

Item {
    id: root

    required property Item anchorItem

    readonly property alias maskItem: maskProxy
    readonly property alias windowLayerItem: windowLayer
    property bool open: false

    readonly property real maxDeskW: 216
    readonly property real maxDeskH: 128
    readonly property real cardSpacing: 14
    readonly property real headerH: 20
    readonly property real pad: 10
    readonly property real newCardW: 34
    readonly property real edgeMargin: 10

    readonly property string focusedAddress: HyprState.focusedAddress
    // Keep the snapshot stable during gestures and until Hyprland confirms a drop.
    property var desks: []
    readonly property var layout: computeLayout(desks, workspaceDrag?.startWidth ?? width)

    property var workspaceDrag: null
    property var movingCards: ({})
    property Item liftedCard: null
    readonly property string nextWorkspace: String(Overview.nextWorkspace(desks))
    property var dragInfo: null
    property var resizeInfo: null
    property var dropTarget: null
    property point pointer: Qt.point(0, 0)
    property Item hoveredCard: null
    property Item hoveredWindow: null
    readonly property int hoveredWorkspaceId: hoveredCard?.wsId ?? hoveredWindow?.wsId ?? Constants.NO_WORKSPACE
    readonly property bool resizing: resizeInfo !== null
    readonly property bool interacting: workspaceDrag !== null || dragInfo !== null || resizeInfo !== null
    property bool syncPending: false
    // older snapshots predate our last dispatch and would undo optimistic updates
    property int requiredEpoch: 0

    readonly property int highlightedWorkspaceId: dropTarget ? (dropTarget.wsId ?? Constants.NO_WORKSPACE) : hoveredWorkspaceId

    implicitHeight: frame.height

    ListModel {
        id: wsModel
    }

    ListModel {
        id: winModel
    }

    readonly property bool triggerHovered: anchorItem.hovered ?? false

    readonly property bool keepOpen: triggerHovered || frame.hovered || interacting

    onTriggerHoveredChanged: {
        if (!triggerHovered) {
            openTimer.stop();
        } else if (!open) {
            openTimer.restart();
            HyprState.refresh();
        }
    }

    onOpenChanged: {
        if (open) {
            HyprState.retain(true);
        } else {
            HyprState.release(true);
            hoveredCard = null;
            hoveredWindow = null;
        }
    }

    Component.onDestruction: {
        if (open) {
            HyprState.release(true);
        }
    }

    Connections {
        target: root.anchorItem

        // a click means "go there", so restart the hover delay rather than open
        function onButtonClicked() {
            if (!root.open && root.triggerHovered) {
                openTimer.restart();
            }
        }
    }

    Timer {
        id: openTimer
        interval: Constants.OVERVIEW_HOVER_DELAY
        onTriggered: root.open = true
    }

    Timer {
        id: closeTimer
        interval: 450
        running: root.open && !root.keepOpen
        onTriggered: root.open = false
    }

    Binding {
        target: root.anchorItem
        property: "highlightWorkspaceId"
        value: root.open ? root.highlightedWorkspaceId : Constants.NO_WORKSPACE
    }

    readonly property bool tracking: open || triggerHovered || frame.visible

    function syncWhenSettled() {
        if (interacting || HyprState.dataEpoch < requiredEpoch) {
            syncPending = true;
        } else {
            sync();
        }
    }

    onTrackingChanged: {
        if (tracking && HyprState.loaded) {
            syncWhenSettled();
        }
    }

    Connections {
        target: HyprState
        enabled: root.tracking

        function onUpdated() {
            root.syncWhenSettled();
        }
    }

    Component.onCompleted: {
        if (HyprState.loaded) {
            sync();
        }
    }

    function sync() {
        syncPending = false;
        const counts = {};
        for (const c of HyprState.clients)
            counts[c.wsId] = (counts[c.wsId] ?? 0) + 1;

        const monitors = {};
        for (const m of HyprState.monitors)
            monitors[m.id] = m;
        const fallback = HyprState.monitors[0] ?? {
            x: 0,
            y: 0,
            width: 1920,
            height: 1080,
            reserved: [0, 0, 0, 0]
        };

        desks = HyprState.workspaces.map(w => {
            const mon = monitors[w.monitorId] ?? fallback;
            const active = mon.activeWorkspaceId === w.id;
            return {
                wsId: w.id,
                name: w.name,
                tiledLayout: w.layout,
                count: counts[w.id] ?? 0,
                active,
                focused: active && mon.focused,
                mon
            };
        });
        syncModel(wsModel, desks.map(e => ({
                    wsId: e.wsId
                })), "wsId");
        syncModel(winModel, HyprState.clients.filter(c => layout.byId[c.wsId]).map(c => ({
                    address: c.address,
                    cls: c.cls,
                    title: c.title,
                    wsId: c.wsId,
                    gx: c.x,
                    gy: c.y,
                    gw: c.w,
                    gh: c.h,
                    floating: c.floating,
                    fullscreen: c.fullscreen,
                    focusHistoryId: c.focusHistoryId
                })), "address");
    }

    // in place: delegates for unchanged keys survive, so their geometry animates
    function syncModel(model, items, key) {
        const wanted = new Set(items.map(item => item[key]));
        for (let i = model.count - 1; i >= 0; --i) {
            if (!wanted.has(model.get(i)[key])) {
                model.remove(i);
            }
        }

        for (let i = 0; i < items.length; ++i) {
            const item = items[i];
            let found = i;
            while (found < model.count && model.get(found)[key] !== item[key])
                ++found;
            if (found === model.count) {
                model.insert(i, item);
            } else {
                if (found !== i) {
                    model.move(found, i, 1);
                }
                model.set(i, item);
            }
        }
    }

    function computeLayout(workspaces, availableWidth) {
        const entries = workspaces.map(w => {
            const aspect = Math.max(1, w.mon.width) / Math.max(1, w.mon.height);
            const deskW = Math.min(maxDeskW, maxDeskH * aspect);
            return Object.assign({}, w, {
                deskW,
                deskH: deskW / aspect
            });
        });

        const fixed = 2 * pad + newCardW + cardSpacing * entries.length;
        const available = Math.max(160, availableWidth - 2 * edgeMargin - 30 - fixed);
        const total = entries.reduce((sum, e) => sum + e.deskW, 0);
        const shrink = total > available ? available / total : 1;

        let maxH = 0;
        for (const e of entries) {
            e.deskW *= shrink;
            e.deskH *= shrink;
            maxH = Math.max(maxH, e.deskH);
        }
        if (entries.length === 0) {
            maxH = maxDeskH * 0.6;
        }

        const byId = {};
        let x = pad;
        for (const e of entries) {
            e.x = x;
            e.y = pad + headerH + (maxH - e.deskH) / 2;
            e.scale = e.deskW / Math.max(1, e.mon.width);
            byId[e.wsId] = e;
            x += e.deskW + cardSpacing;
        }

        return {
            entries,
            byId,
            newCard: {
                x,
                y: pad + headerH,
                w: newCardW,
                h: maxH
            },
            width: x + newCardW + pad,
            height: pad + headerH + maxH + pad
        };
    }

    function clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, v));
    }

    function prettyName(cls) {
        if (!cls) {
            return "window";
        }
        const entry = DesktopEntries.heuristicLookup(cls);
        if (entry?.name) {
            return entry.name;
        }
        const last = cls.split(".").pop();
        return last.charAt(0).toUpperCase() + last.slice(1);
    }

    // Hyprland global logical px -> overview px, clipped to the card's desk
    function windowRect(wsId, gx, gy, gw, gh) {
        const e = layout.byId[wsId];
        if (!e) {
            return null;
        }

        const m = e.mon;
        const x0 = clamp((gx - m.x) * e.scale, 0, e.deskW);
        const y0 = clamp((gy - m.y) * e.scale, 0, e.deskH);
        const x1 = clamp((gx + gw - m.x) * e.scale, 0, e.deskW);
        const y1 = clamp((gy + gh - m.y) * e.scale, 0, e.deskH);
        return {
            x: e.x + x0,
            y: e.y + y0,
            w: Math.max(3, x1 - x0),
            h: Math.max(3, y1 - y0)
        };
    }

    function contains(r, px, py) {
        return px >= r.x && px <= r.x + r.w && py >= r.y && py <= r.y + r.h;
    }

    function rectOf(o) {
        return {
            gx: o.gx,
            gy: o.gy,
            gw: o.gw,
            gh: o.gh
        };
    }

    function tiledWindowsOf(w) {
        const list = [];
        for (let i = 0; i < windowRepeater.count; ++i) {
            const o = windowRepeater.itemAt(i);
            if (o?.wsId === w.wsId && !o.floating && !o.fullscreen) {
                list.push(o);
            }
        }
        return list;
    }

    readonly property real edgeTolerance: 40
    readonly property real minWindowSize: 80

    function resizableEdges(w) {
        const edges = {
            l: false,
            r: false,
            t: false,
            b: false
        };
        if (w.fullscreen) {
            return edges;
        }
        if (w.floating) {
            return {
                l: true,
                r: true,
                t: true,
                b: true
            };
        }

        const tol = edgeTolerance;
        for (const o of tiledWindowsOf(w)) {
            if (o.address === w.address) {
                continue;
            }
            const vOverlap = Math.min(o.gy + o.gh, w.gy + w.gh) - Math.max(o.gy, w.gy) > 0;
            const hOverlap = Math.min(o.gx + o.gw, w.gx + w.gw) - Math.max(o.gx, w.gx) > 0;
            if (vOverlap && Math.abs(o.gx - (w.gx + w.gw)) < tol) {
                edges.r = true;
            }
            if (vOverlap && Math.abs(o.gx + o.gw - w.gx) < tol) {
                edges.l = true;
            }
            if (hOverlap && Math.abs(o.gy - (w.gy + w.gh)) < tol) {
                edges.b = true;
            }
            if (hOverlap && Math.abs(o.gy + o.gh - w.gy) < tol) {
                edges.t = true;
            }
        }
        return edges;
    }

    function updateWorkspaceDrag(card, x) {
        if (!workspaceDrag) {
            const entries = layout.entries.filter(e => e.wsId > 0);
            const from = entries.findIndex(e => e.wsId === card.wsId);
            const cards = {};
            for (let i = 0; i < cardRepeater.count; ++i) {
                const item = cardRepeater.itemAt(i);
                if (item.wsId > 0) {
                    cards[item.wsId] = item;
                }
            }
            liftedCard = card;
            movingCards = cards;
            workspaceDrag = {
                entries,
                from,
                to: from,
                startWidth: width
            };
            card.carrying = true;
        }

        const d = workspaceDrag;
        const deskWidth = d.entries[d.from].deskW;
        const first = d.entries[0];
        const last = d.entries[d.entries.length - 1];
        card.previewX = clamp(x, first.x, last.x + last.deskW - deskWidth);
        const to = Overview.insertionIndex(d.entries, d.from, d.to, card.previewX);
        if (to === d.to) {
            return;
        }

        d.to = to;
        const step = deskWidth + cardSpacing;
        d.entries.forEach((e, i) => {
            if (i === d.from) {
                return;
            }
            const shift = i > d.from && i <= to ? -step : i < d.from && i >= to ? step : 0;
            movingCards[e.wsId].previewX = e.x + shift;
        });
    }

    function endWorkspaceDrag(cancelled) {
        const d = workspaceDrag;
        if (!d) {
            return;
        }
        if (!cancelled && d.from !== d.to) {
            const path = Overview.workspacePath(d.entries, d.from, d.to);
            requiredEpoch = Math.max(requiredEpoch, HyprState.reorderWorkspaces(path));
            commitWorkspaceOrder(path);
        }

        // Unpin only after the new slots exist. The dragged card glides the
        // remaining distance and its neighbors continue their current slides.
        for (const card of Object.values(movingCards)) {
            card.carrying = false;
            card.previewX = NaN;
        }
        workspaceDrag = null;
        Qt.callLater(finishWorkspaceMotion);
        finishInteraction();
    }

    function commitWorkspaceOrder(path) {
        const next = Overview.rotatedIds(path);
        const cards = Object.assign({}, movingCards);
        for (const id of path)
            cards[next[id]] = movingCards[id];
        movingCards = cards;

        desks = Overview.reorderDesks(desks, next);
        for (const model of [wsModel, winModel]) {
            for (let i = 0; i < model.count; ++i) {
                const id = next[model.get(i).wsId];
                if (id) {
                    model.setProperty(i, "wsId", id);
                }
            }
        }
    }

    function finishWorkspaceMotion() {
        if (workspaceDrag) {
            return;
        }
        const cards = Object.values(movingCards);
        if (cards.length && !cards.some(card => card?.sliding)) {
            liftedCard = null;
            movingCards = {};
        }
    }

    // The model is frozen during a drag. Group the existing delegates once
    // and use their bound rectangles for hit testing, including after a resize.
    function dropCandidates(dragged) {
        const groups = {};
        for (let i = 0; i < windowRepeater.count; ++i) {
            const w = windowRepeater.itemAt(i);
            if (!w || w === dragged) {
                continue;
            }
            if (!groups[w.wsId]) {
                groups[w.wsId] = [];
            }
            groups[w.wsId].push(w);
        }
        for (const group of Object.values(groups))
            group.sort((a, b) => b.floating - a.floating || a.focusHistoryId - b.focusHistoryId);
        return groups;
    }

    function hitTest(px, py, dragged) {
        const buttonWs = anchorItem.workspaceAt ? anchorItem.workspaceAt(windowLayer, px, py) : null;
        if (buttonWs) {
            const key = HyprState.keyOf(buttonWs);
            if (key === dragged.wsId || !layout.byId[key]) {
                return null;
            }
            return {
                type: "move",
                wsId: key,
                name: String(buttonWs.name),
                viaButton: true
            };
        }

        if (contains(layout.newCard, px, py)) {
            return {
                type: "new"
            };
        }

        for (const e of layout.entries) {
            if (px < e.x || px > e.x + e.deskW || py < e.y - headerH || py > e.y + e.deskH) {
                continue;
            }

            const hit = dragInfo.candidates[e.wsId]?.find(w => w.target && contains(w.target, px, py));
            const sameWorkspace = e.wsId === dragged.wsId;
            // Hyprland refuses to swap fullscreen windows
            if (hit && !hit.floating && !hit.fullscreen && !dragged.floating && !dragged.fullscreen) {
                const side = e.tiledLayout === "dwindle" ? Overview.zoneAt(hit.target, px, py) : "center";
                return {
                    type: side === "center" ? "swap" : "split",
                    side,
                    index: hit.index,
                    wsId: e.wsId,
                    address: hit.address,
                    cls: hit.cls
                };
            }

            if (sameWorkspace) {
                return dragged.floating && !dragged.fullscreen ? {
                    type: "reposition",
                    wsId: e.wsId
                } : null;
            }

            return {
                type: "move",
                wsId: e.wsId,
                name: e.name
            };
        }

        return null;
    }

    function describeTarget(t) {
        if (!t) {
            return "";
        }
        switch (t.type) {
        case "split":
            return ({
                    left: "Left of",
                    right: "Right of",
                    top: "Above",
                    bottom: "Below"
                })[t.side] + " " + prettyName(t.cls);
        case "swap":
            return `Swap with ${prettyName(t.cls)}`;
        case "move":
            return `Move to workspace ${t.name}`;
        case "new":
            return "Move to a new workspace";
        case "reposition":
            return "Move here";
        }
        return "";
    }

    function beginDrag(w, px, py) {
        pointer = Qt.point(px, py);
        dragInfo = {
            candidates: dropCandidates(w),
            address: w.address,
            offX: px - w.x,
            offY: py - w.y,
            origin: {
                x: w.x,
                y: w.y,
                w: w.width,
                h: w.height
            }
        };
    }

    function updateDrag(w, px, py) {
        pointer = Qt.point(px, py);
        // a new object on every move would re-run every window's and card's bindings
        const target = hitTest(px, py, w);
        if (target?.type !== dropTarget?.type || target?.wsId !== dropTarget?.wsId || target?.address !== dropTarget?.address || target?.side !== dropTarget?.side || target?.viaButton !== dropTarget?.viaButton) {
            dropTarget = target;
        }
    }

    function endDrag(w, px, py, cancelled) {
        if (!cancelled) {
            updateDrag(w, px, py);
        }
        const target = cancelled ? null : dropTarget;
        dropTarget = null;
        if (target) {
            commitDrop(w, target);
        }
        dragInfo = null;
        finishInteraction();
    }

    function moveGeometry(w, e, viaButton) {
        const m = e.mon;
        if (viaButton && !w.floating) {
            return {
                gx: m.x + m.width / 4,
                gy: m.y + m.height / 4,
                gw: m.width / 2,
                gh: m.height / 2
            };
        }

        const gw = Math.min(m.width, w.floating ? w.gw : w.width / e.scale);
        const gh = Math.min(m.height, w.floating ? w.gh : w.height / e.scale);
        // Button drops carry a floating window's relative position across monitors.
        const from = layout.byId[w.wsId].mon;
        const x = viaButton ? (w.gx - from.x) / from.width * m.width : (w.x - e.x) / e.scale;
        const y = viaButton ? (w.gy - from.y) / from.height * m.height : (w.y - e.y) / e.scale;
        return {
            gx: m.x + clamp(x, 0, m.width - gw),
            gy: m.y + clamp(y, 0, m.height - gh),
            gw,
            gh
        };
    }

    // Delegate indices stay valid until finishInteraction allows the next sync.
    function commitDrop(w, t) {
        const from = w.wsId;
        const epoch = applyDrop(w, t);
        requiredEpoch = Math.max(requiredEpoch, epoch);
        if (from !== t.wsId && (t.type === "move" || t.type === "split")) {
            desks = desks.map(d => {
                if (d.wsId !== from && d.wsId !== t.wsId) {
                    return d;
                }
                return Object.assign({}, d, {
                    count: d.count + (d.wsId === from ? -1 : 1)
                });
            });
        }
    }

    function applyDrop(w, t) {
        switch (t.type) {
        case "new":
            return HyprState.moveToWorkspace(w.address, nextWorkspace, null);
        case "swap":
            {
                const original = Object.assign({
                    wsId: w.wsId
                }, rectOf(w));
                winModel.set(w.index, Object.assign({
                    wsId: t.wsId
                }, rectOf(winModel.get(t.index))));
                winModel.set(t.index, original);
                return HyprState.swapWindows(w.address, t.address);
            }
        case "split":
            {
                const epoch = HyprState.splitWindow(w.address, t.address, t.side, w.wsId, t.wsId);
                const halves = Overview.splitTile(rectOf(winModel.get(t.index)), t.side);
                winModel.set(t.index, halves.remaining);
                winModel.set(w.index, Object.assign({
                    wsId: t.wsId
                }, halves.inserted));
                return epoch;
            }
        case "move":
        case "reposition":
            {
                const geo = moveGeometry(w, layout.byId[t.wsId], t.viaButton);
                winModel.set(w.index, Object.assign({
                    wsId: t.wsId
                }, geo));
                if (t.type === "reposition") {
                    return HyprState.moveFloating(w.address, geo.gx, geo.gy);
                }
                const pos = w.floating && !w.fullscreen ? {
                    x: geo.gx,
                    y: geo.gy
                } : null;
                return HyprState.moveToWorkspace(w.address, HyprState.workspaceSelector(t.wsId), pos);
            }
        }
    }

    function beginResize(w, edge, px, py) {
        const e = layout.byId[w.wsId];
        if (!e) {
            return;
        }

        const hEdge = edge.includes("l") ? "l" : edge.includes("r") ? "r" : "";
        const vEdge = edge.includes("t") ? "t" : edge.includes("b") ? "b" : "";
        const links = [];
        const tiled = w.floating ? [] : tiledWindowsOf(w);

        if (w.floating) {
            links.push({
                index: w.index,
                address: w.address,
                orig: rectOf(w),
                l: hEdge === "l",
                r: hEdge === "r",
                t: vEdge === "t",
                b: vEdge === "b"
            });
        } else {
            // hyprland moves every edge on this divider, but not aligned edges past a gap
            const tol = edgeTolerance;
            const lineX = hEdge === "l" ? w.gx : hEdge === "r" ? w.gx + w.gw : null;
            const lineY = vEdge === "t" ? w.gy : vEdge === "b" ? w.gy + w.gh : null;

            const touching = tiled.map(o => ({
                        o,
                        l: lineX !== null && Math.abs(o.gx - lineX) < tol,
                        r: lineX !== null && Math.abs(o.gx + o.gw - lineX) < tol,
                        t: lineY !== null && Math.abs(o.gy - lineY) < tol,
                        b: lineY !== null && Math.abs(o.gy + o.gh - lineY) < tol
                    }));
            const onX = chained(touching.filter(c => c.l || c.r), c => [c.o.gy, c.o.gy + c.o.gh], [w.gy, w.gy + w.gh]);
            const onY = chained(touching.filter(c => c.t || c.b), c => [c.o.gx, c.o.gx + c.o.gw], [w.gx, w.gx + w.gw]);

            for (const c of touching) {
                const link = {
                    index: c.o.index,
                    address: c.o.address,
                    orig: rectOf(c.o),
                    l: c.l && onX.has(c),
                    r: c.r && onX.has(c),
                    t: c.t && onY.has(c),
                    b: c.b && onY.has(c)
                };
                if (link.l || link.r || link.t || link.b) {
                    links.push(link);
                }
            }
        }

        resizeInfo = {
            address: w.address,
            floating: w.floating,
            mon: e.mon,
            layoutName: e.tiledLayout,
            bounds: {
                x0: Math.min(...tiled.map(o => o.gx)),
                x1: Math.max(...tiled.map(o => o.gx + o.gw)),
                y0: Math.min(...tiled.map(o => o.gy)),
                y1: Math.max(...tiled.map(o => o.gy + o.gh))
            },
            edge,
            hEdge,
            vEdge,
            scale: e.scale,
            startX: px,
            startY: py,
            dx: 0,
            dy: 0,
            links
        };
    }

    function chained(candidates, spanOf, start) {
        let lo = start[0], hi = start[1];
        const chain = new Set();
        let grew = true;
        while (grew) {
            grew = false;
            for (const c of candidates) {
                const span = spanOf(c);
                if (!chain.has(c) && Math.min(span[1], hi) - Math.max(span[0], lo) > 0) {
                    chain.add(c);
                    lo = Math.min(lo, span[0]);
                    hi = Math.max(hi, span[1]);
                    grew = true;
                }
            }
        }
        return chain;
    }

    function updateResize(px, py) {
        const r = resizeInfo;
        if (!r) {
            return;
        }

        let dx = r.hEdge ? (px - r.startX) / r.scale : 0;
        let dy = r.vEdge ? (py - r.startY) / r.scale : 0;

        if (r.floating) {
            const l = r.links[0], m = r.mon;
            if (l.r) {
                dx = Math.min(dx, Math.max(0, m.x + m.width - l.orig.gx - l.orig.gw));
            }
            if (l.l) {
                dx = Math.max(dx, Math.min(0, m.x - l.orig.gx));
            }
            if (l.b) {
                dy = Math.min(dy, Math.max(0, m.y + m.height - l.orig.gy - l.orig.gh));
            }
            if (l.t) {
                dy = Math.max(dy, Math.min(0, m.y - l.orig.gy));
            }
        }

        for (const l of r.links) {
            if (l.r) {
                dx = Math.max(dx, minWindowSize - l.orig.gw);
            }
            if (l.l) {
                dx = Math.min(dx, l.orig.gw - minWindowSize);
            }
            if (l.b) {
                dy = Math.max(dy, minWindowSize - l.orig.gh);
            }
            if (l.t) {
                dy = Math.min(dy, l.orig.gh - minWindowSize);
            }
        }

        for (const l of r.links) {
            const o = l.orig;
            winModel.set(l.index, {
                gx: o.gx + (l.l ? dx : 0),
                gy: o.gy + (l.t ? dy : 0),
                gw: o.gw + (l.r ? dx : 0) - (l.l ? dx : 0),
                gh: o.gh + (l.b ? dy : 0) - (l.t ? dy : 0)
            });
        }

        r.dx = dx;
        r.dy = dy;
    }

    // a window reaching the far side of the workspace has no other divider on this axis, so a
    // resize can only move this one; otherwise the longest edge usually owns the split
    function dividerOwner(r, axis) {
        const tol = edgeTolerance, b = r.bounds;
        const onDivider = r.links.filter(l => axis === "x" ? (l.l || l.r) : (l.t || l.b));
        const before = l => axis === "x" ? l.r : l.b;

        // master grows the window it's given and shrinks the ones after it
        if (r.layoutName.includes("master")) {
            const owner = onDivider.find(l => l.address === r.address && before(l)) ?? onDivider.find(before);
            if (owner) {
                return owner.address;
            }
        }

        const outer = onDivider.filter(l => {
            if (axis === "x") {
                return l.r ? Math.abs(l.orig.gx - b.x0) < tol : Math.abs(l.orig.gx + l.orig.gw - b.x1) < tol;
            }
            return l.b ? Math.abs(l.orig.gy - b.y0) < tol : Math.abs(l.orig.gy + l.orig.gh - b.y1) < tol;
        });
        if (outer.length > 0) {
            return (outer.find(before) ?? outer[0]).address;
        }

        let best = null;
        let bestLength = -1;
        for (const l of onDivider) {
            const length = axis === "x" ? l.orig.gh : l.orig.gw;
            const bonus = l.address === r.address ? 1 : 0;
            if (length + bonus > bestLength) {
                bestLength = length + bonus;
                best = l.address;
            }
        }
        return best ?? r.address;
    }

    function endResize(cancelled) {
        const r = resizeInfo;
        resizeInfo = null;
        if (!r) {
            finishInteraction();
            return;
        }

        const moved = Math.abs(r.dx) >= 1 || Math.abs(r.dy) >= 1;

        if (cancelled || !moved) {
            for (const l of r.links) {
                winModel.set(l.index, l.orig);
            }
        } else if (r.floating) {
            const s = winModel.get(r.links[0].index);
            requiredEpoch = Math.max(requiredEpoch, HyprState.setFloatingGeometry(r.address, s.gx, s.gy, s.gw, s.gh));
        } else {
            const commands = [];
            if (Math.abs(r.dx) >= 1) {
                commands.push({
                    address: dividerOwner(r, "x"),
                    dx: r.dx,
                    dy: 0
                });
            }
            if (Math.abs(r.dy) >= 1) {
                commands.push({
                    address: dividerOwner(r, "y"),
                    dx: 0,
                    dy: r.dy
                });
            }
            requiredEpoch = Math.max(requiredEpoch, HyprState.moveDividers(commands));
        }

        finishInteraction();
    }

    function finishInteraction() {
        if (syncPending && HyprState.dataEpoch >= requiredEpoch) {
            sync();
        }
    }

    function focusWindow(address) {
        HyprState.focusWindow(address);
        open = false;
    }

    function closeWindow(address) {
        HyprState.closeWindow(address);
    }

    function activateWorkspace(wsId) {
        HyprState.focusWorkspace(HyprState.workspaceSelector(wsId));
    }

    function createWorkspace() {
        HyprState.focusWorkspace(nextWorkspace);
    }

    // mapToItem() isn't tracked by bindings: read its inputs to re-evaluate
    readonly property real anchorCenterX: {
        anchorItem.x;
        width;
        return anchorItem.mapToItem(root, anchorItem.width / 2, 0).x;
    }

    Item {
        id: maskProxy
        x: frame.x
        y: frame.y
        width: root.open ? frame.width : 0
        height: root.open ? frame.height : 0
    }

    Aeroframe {
        id: frame

        width: root.layout.width + frameWidth * 2 + 2
        height: root.layout.height + topFrameWidth + frameWidth + 2
        x: root.clamp(root.anchorCenterX - width / 2, root.edgeMargin, root.width - width - root.edgeMargin)
        anchors.bottom: parent.bottom

        clipContent: false
        contentColor: Qt.rgba(0.04, 0.08, 0.14, 0.34)
        frameOpacity: root.open ? 1 : 0
        visible: frameOpacity > 0.01
        scale: root.open ? 1 : 0.86
        transformOrigin: Item.Bottom

        Behavior on frameOpacity {
            NumberAnimation {
                duration: 200
                easing.type: Easing.InOutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }

        Behavior on width {
            NumberAnimation {
                duration: 280
                easing.type: Easing.OutCubic
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: 280
                easing.type: Easing.OutCubic
            }
        }

        Item {
            id: content
            width: root.layout.width
            height: root.layout.height

            Item {
                id: newSlot

                readonly property bool dropHot: root.dropTarget?.type === "new"
                property real hoverT: newSlotMouse.containsMouse || dropHot ? 1 : 0

                x: root.layout.newCard.x
                y: root.layout.newCard.y
                width: root.layout.newCard.w
                height: root.layout.newCard.h

                Behavior on x {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on hoverT {
                    NumberAnimation {
                        duration: 150
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 4
                    color: Qt.rgba(1, 1, 1, 0.05 + 0.12 * newSlot.hoverT)
                    border.width: 1
                    border.color: newSlot.dropHot ? "#9fe8ff" : Qt.rgba(1, 1, 1, 0.25 + 0.3 * newSlot.hoverT)
                }

                Win7Hover {
                    radius: 4
                    opacity: newSlot.hoverT
                    pressedT: newSlotMouse.pressed ? 1 : 0
                }

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    color: "white"
                    opacity: 0.6 + 0.4 * newSlot.hoverT
                    font.pixelSize: 22
                    style: Text.Raised
                    styleColor: Qt.rgba(0, 0, 0, 0.5)
                }

                MouseArea {
                    id: newSlotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.createWorkspace()
                }
            }

            Item {
                id: windowLayer
                anchors.fill: parent

                // Cards and windows share a stacking context so the lifted
                // workspace covers every part of the cards passing beneath it.
                Repeater {
                    id: cardRepeater
                    model: wsModel

                    delegate: OverviewCard {
                        overview: root
                    }
                }

                Rectangle {
                    visible: root.dragInfo !== null
                    x: root.dragInfo?.origin.x ?? 0
                    y: root.dragInfo?.origin.y ?? 0
                    width: root.dragInfo?.origin.w ?? 0
                    height: root.dragInfo?.origin.h ?? 0
                    radius: 3
                    color: Qt.rgba(1, 1, 1, 0.07)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.35)
                }

                Repeater {
                    id: windowRepeater
                    model: winModel

                    delegate: OverviewWindow {
                        overview: root
                    }
                }
            }

            Rectangle {
                id: indicator
                z: 1500
                readonly property var targetRect: {
                    const t = root.dropTarget;
                    if (t?.side) {
                        const r = windowRepeater.itemAt(t.index)?.target;
                        return r ? Overview.zoneRect(r, t.side) : null;
                    }
                    if (t?.type === "new") {
                        return root.layout.newCard;
                    }
                    if (t?.type === "move" && root.layout.byId[t.wsId]?.count === 0) {
                        const e = root.layout.byId[t.wsId];
                        return {
                            x: e.x,
                            y: e.y,
                            w: e.deskW,
                            h: e.deskH
                        };
                    }
                    return null;
                }

                // One animation keeps all four edges in sync.
                property rect box
                onTargetRectChanged: {
                    if (targetRect) {
                        box = Qt.rect(targetRect.x, targetRect.y, targetRect.w, targetRect.h);
                    }
                }
                x: box.x
                y: box.y
                width: box.width
                height: box.height
                opacity: targetRect ? 1 : 0
                visible: opacity > 0
                color: "#665ccfff"
                border.color: "#dbf8ff"
                border.width: 2
                radius: 3

                Behavior on opacity {
                    NumberAnimation {
                        duration: 80
                    }
                }
                Behavior on box {
                    enabled: indicator.visible
                    PropertyAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }
            }

            AeroTooltip {
                z: 2000
                x: root.pointer.x + 14
                y: root.pointer.y + 16
                text: root.describeTarget(root.dropTarget)
                shown: root.dragInfo !== null && root.dropTarget !== null
            }
        }
    }
}
