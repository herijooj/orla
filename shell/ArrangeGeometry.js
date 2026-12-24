.pragma library

function dividers(root, num) {
    const result = [];

    function findWorkspace(node) {
        if (!node || typeof node !== "object") return null;
        if (node.type === "workspace") {
            return node.num === num && node.visible !== false ? node : null;
        }
        const children = node.nodes || [];
        for (let i = 0; i < children.length; ++i) {
            const found = findWorkspace(children[i]);
            if (found) return found;
        }
        return null;
    }

    function rect(node) {
        const r = node && node.rect;
        if (!r || typeof r.x !== "number" || typeof r.y !== "number" ||
            typeof r.width !== "number" || typeof r.height !== "number" ||
            !Number.isFinite(r.x) || !Number.isFinite(r.y) ||
            !Number.isFinite(r.width) || !Number.isFinite(r.height) ||
            r.width <= 0 || r.height <= 0)
            return null;
        return r;
    }

    function excluded(node) {
        // Sway reports strings such as "auto_off" even for tiled leaves.
        return node.type === "floating_con" || node.floating === true ||
            node.floating === "auto_on" || node.floating === "user_on" ||
            (node.type !== "workspace" && node.fullscreen_mode);
    }

    function walk(node) {
        if (excluded(node)) return;
        if (node.layout === "tabbed" || node.layout === "stacking" ||
            node.layout === "stacked") return;

        const children = node.nodes || [];
        if (node.layout === "splith" || node.layout === "splitv") {
            for (let i = 0; i + 1 < children.length; ++i) {
                const a = children[i], b = children[i + 1];
                if (excluded(a) || excluded(b)) continue;
                const ra = rect(a), rb = rect(b);
                if (!ra || !rb) continue;
                if (node.layout === "splith") {
                    const y = Math.max(ra.y, rb.y);
                    const height = Math.min(ra.y + ra.height, rb.y + rb.height) - y;
                    if (height <= 0) continue;
                    result.push({ id: a.id, axis: "x",
                        x: (ra.x + ra.width + rb.x) / 2, y: y,
                        width: 0, height: height,
                        before: ra.width, after: rb.width });
                } else {
                    const x = Math.max(ra.x, rb.x);
                    const width = Math.min(ra.x + ra.width, rb.x + rb.width) - x;
                    if (width <= 0) continue;
                    result.push({ id: a.id, axis: "y",
                        x: x, y: (ra.y + ra.height + rb.y) / 2,
                        width: width, height: 0,
                        before: ra.height, after: rb.height });
                }
            }
        }
        for (let i = 0; i < children.length; ++i) walk(children[i]);
    }

    const workspace = findWorkspace(root);
    if (workspace) walk(workspace);
    return result;
}
