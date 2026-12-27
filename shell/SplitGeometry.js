.pragma library

// A layout command changes the entire parent. For three or more siblings,
// wrap just the requested neighbors instead. Target a leaf with a temporary
// private mark so the move cannot cross outputs or enter an unrelated group.
function splitCommand(d, axis) {
    if (d.pair) return "[con_id=" + d.id + "] layout " + (axis === "x" ? "splith" : "splitv");
    if (!d.leftLeaf && !d.rightLeaf) return "";
    const anchor = d.leftLeaf ? d.id : d.other;
    const child = d.leftLeaf ? d.other : d.id;
    const mark = "_orla_split_" + anchor + "_" + child;
    const swap = "[con_id=" + anchor + "] swap container with con_id " + child;
    const commands = ["[con_id=" + anchor + "] split " + (axis === "x" ? "h" : "v") + ", mark --add " + mark,
        "[con_id=" + child + "] move container to mark " + mark,
        "[con_id=" + anchor + "] unmark " + mark];
    if (!d.leftLeaf) commands.push(swap);
    return commands.join("; ");
}

// Only handle a newly mapped tiled view next to the previously focused leaf.
// Use its old dimensions: Sway has already shared its space with the new view.
function autoSplit(root, previous, current, id) {
    if (!previous || !current || previous.num !== current.num || !current.active) return "";
    const old = previous.windows.find(w => w.focused && !w.floating && !w.fullscreen);
    if (!old || previous.windows.some(w => w.id === id)) return "";
    const line = dividers(root, current.num, true).find(d => d.leftLeaf && d.rightLeaf &&
        ((d.id === old.id && d.other === id) || (d.id === id && d.other === old.id)));
    if (!line) return "";
    const axis = old.rect.width >= old.rect.height ? "x" : "y";
    return line.pair && line.axis === axis ? "" : splitCommand(line, axis);
}

// Combine only a binary T of three leaves. Keep the raw dividers for
// workspace previews and autotiling, which operate on individual splits.
function grips(lines) {
    if (lines.length !== 2) return lines;
    const [outer, inner] = lines;
    if (!outer.pair || !inner.pair || outer.axis === inner.axis ||
        outer.leftTile === outer.rightTile || !inner.leftTile || !inner.rightTile ||
        inner.parentId !== (outer.leftTile ? outer.rightBranch : outer.leftBranch)) return lines;
    return [Object.assign({}, outer, { inner, loneFirst: outer.leftTile, width: 0, height: 0,
        x: outer.axis === "x" ? outer.x : inner.x,
        y: outer.axis === "y" ? outer.y : inner.y })];
}

function dividers(root, num, handles = false) {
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

    function focused(node) {
        return node.focused || (node.nodes || []).some(focused);
    }

    // Sway can leave single-child split containers around tiles or groups.
    // Ignore those wrappers for junction detection, but retain command IDs.
    function branch(node) {
        while (!excluded(node) && (node.layout === "splith" || node.layout === "splitv") && node.nodes?.length === 1)
            node = node.nodes[0];
        return node;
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
                if (handles) {
                    const line = result[result.length - 1];
                    line.other = b.id;
                    line.parentId = node.id;
                    line.pair = children.length === 2;
                    line.leftLeaf = !a.nodes?.length;
                    line.rightLeaf = !b.nodes?.length;
                    line.firstFocused = focused(a);
                    const left = branch(a), right = branch(b);
                    line.leftBranch = left.id;
                    line.rightBranch = right.id;
                    line.leftTile = !excluded(left) && !left.nodes?.length;
                    line.rightTile = !excluded(right) && !right.nodes?.length;
                }
            }
        }
        for (let i = 0; i < children.length; ++i) walk(children[i]);
    }

    const workspace = findWorkspace(root);
    if (workspace) walk(workspace);
    return result;
}
