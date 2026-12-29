pragma Singleton
import QtQuick
import Quickshell

// Items marked with `Private {}` (note text, what's playing, window titles, typed queries).
// `rice-ml4w screenshot` asks for their on-screen rectangles and blurs them.
Singleton {
    id: root
    property var markers: []

    function add(m) { if (m && root.markers.indexOf(m) < 0) root.markers.push(m); }
    function remove(m) { const i = root.markers.indexOf(m); if (i >= 0) root.markers.splice(i, 1); }

    function shown(it) {
        for (let p = it; p; p = p.parent) if (!p.visible || p.opacity <= 0) return false;
        return true;
    }

    // JSON list of {x, y, w, h} in screen pixels, clipped to clipping ancestors (lists, flickables)
    function rects(): string {
        const out = [];
        for (const m of root.markers) {
            const it = m ? m.target : null;
            if (!m || !m.active || !m.windowShown || !it || it.width < 1 || it.height < 1 || !root.shown(it)) continue;
            const g = it.mapToGlobal(0, 0);
            let x1 = g.x, y1 = g.y, x2 = g.x + it.width, y2 = g.y + it.height;
            for (let a = it.parent; a; a = a.parent) {
                if (!a.clip) continue;
                const ag = a.mapToGlobal(0, 0);
                x1 = Math.max(x1, ag.x); y1 = Math.max(y1, ag.y);
                x2 = Math.min(x2, ag.x + a.width); y2 = Math.min(y2, ag.y + a.height);
            }
            if (x2 - x1 < 1 || y2 - y1 < 1) continue;
            const s = m.dpr > 0 ? m.dpr : 1;
            out.push({ x: Math.floor(x1 * s), y: Math.floor(y1 * s), w: Math.ceil((x2 - x1) * s), h: Math.ceil((y2 - y1) * s) });
        }
        return JSON.stringify(out);
    }
}
