import QtTest
import "../utils/overview.js" as Overview

TestCase {
    name: "Overview"

    function test_zone_data() {
        return [
            {
                tag: "left",
                x: 15,
                y: 50,
                rect: [10, 20, 40, 60]
            },
            {
                tag: "right",
                x: 120,
                y: 50,
                rect: [90, 20, 40, 60]
            },
            {
                tag: "top",
                x: 70,
                y: 23,
                rect: [10, 20, 120, 20]
            },
            {
                tag: "bottom",
                x: 70,
                y: 75,
                rect: [10, 60, 120, 20]
            },
            {
                tag: "center",
                x: 70,
                y: 50,
                rect: [50, 40, 40, 20]
            }
        ];
    }

    function test_zone(data) {
        const tile = {
            x: 10,
            y: 20,
            w: 120,
            h: 60
        };
        const zone = Overview.zoneAt(tile, data.x, data.y);
        compare(zone, data.tag);
        const rect = Overview.zoneRect(tile, zone);
        compare([rect.x, rect.y, rect.w, rect.h], data.rect);
    }

    function test_corners() {
        const tile = {
            x: 0,
            y: 0,
            w: 30,
            h: 120
        };
        compare(Overview.zoneAt(tile, 2, 25), "left");
        compare(Overview.zoneAt(tile, 7, 5), "top");
    }

    function test_nextWorkspace() {
        compare(Overview.nextWorkspace([]), 1);
        compare(Overview.nextWorkspace([
            {
                wsId: 1
            },
            {
                wsId: 2
            },
            {
                wsId: 3
            }
        ]), 4);
        compare(Overview.nextWorkspace([
            {
                wsId: 1
            },
            {
                wsId: 3
            }
        ]), 4);
        compare(Overview.nextWorkspace([
            {
                wsId: -200000
            },
            {
                wsId: 1
            }
        ]), 3);
    }

    readonly property var slots: [
        {
            wsId: 1,
            x: 10,
            deskW: 100
        },
        {
            wsId: 2,
            x: 120,
            deskW: 100
        },
        {
            wsId: 4,
            x: 230,
            deskW: 80
        },
        {
            wsId: 5,
            x: 320,
            deskW: 100
        }
    ]

    function test_reorder() {
        const forward = Overview.workspacePath(slots, 0, 3);
        compare(forward, [1, 2, 4, 5]);
        compare(Overview.rotatedIds(forward), {
            1: 5,
            2: 1,
            4: 2,
            5: 4
        });
        const backward = Overview.workspacePath(slots, 3, 1);
        compare(backward, [5, 4, 2]);
        compare(Overview.rotatedIds(backward), {
            5: 2,
            4: 5,
            2: 4
        });
    }

    function test_insertion() {
        // Small reversals at a midpoint should leave the preview alone.
        compare(Overview.insertionIndex(slots, 0, 0, 67), 0);
        compare(Overview.insertionIndex(slots, 0, 0, 70), 1);
        compare(Overview.insertionIndex(slots, 0, 1, 63), 1);
        compare(Overview.insertionIndex(slots, 0, 1, 60), 0);
        // A fast pointer can jump over several different-sized cards.
        compare(Overview.insertionIndex(slots, 0, 0, 320), 3);
        compare(Overview.insertionIndex(slots, 3, 3, 10), 0);
        compare(Overview.insertionIndex(slots, 2, 0, 230), 2);
    }

    function test_reorderMetadata() {
        const desks = [
            {
                wsId: -200000,
                name: "named"
            },
            {
                wsId: 1,
                name: "1",
                count: 2,
                focused: true,
                mon: {
                    id: 0
                }
            },
            {
                wsId: 2,
                name: "Code",
                count: 0,
                focused: false,
                mon: {
                    id: 1
                }
            },
            {
                wsId: 4,
                name: "4",
                count: 1,
                focused: false,
                mon: {
                    id: 1
                }
            }
        ];
        const shifted = Overview.reorderDesks(desks, Overview.rotatedIds([1, 2, 4]));
        compare(shifted.map(d => d.name), ["named", "Code", "2", "4"]);
        compare(shifted[3].mon.id, 0);
        compare(shifted[3].count, 2);
        verify(shifted[3].focused);
        compare(Overview.reorderDesks(shifted, Overview.rotatedIds([4, 2, 1])), desks);
    }

    function test_splitTile() {
        const tile = {
            gx: -200,
            gy: 30,
            gw: 101,
            gh: 80
        };
        const left = Overview.splitTile(tile, "left");
        compare(left.inserted, {
            gx: -200,
            gy: 30,
            gw: 50.5,
            gh: 80
        });
        compare(left.remaining, {
            gx: -149.5,
            gy: 30,
            gw: 50.5,
            gh: 80
        });
        compare(Overview.splitTile(tile, "right").inserted, left.remaining);
        const bottom = Overview.splitTile(tile, "bottom");
        compare(bottom.inserted, {
            gx: -200,
            gy: 70,
            gw: 101,
            gh: 40
        });
        compare(bottom.remaining, {
            gx: -200,
            gy: 30,
            gw: 101,
            gh: 40
        });
        compare(Overview.splitTile(tile, "top").inserted, bottom.remaining);
        compare(tile, {
            gx: -200,
            gy: 30,
            gw: 101,
            gh: 80
        });
    }
}
