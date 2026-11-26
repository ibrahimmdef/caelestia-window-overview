// Window overview for Caelestia / Hyprland: shows every window on every
// workspace with live previews, like Win+Tab. Opened with Super+Tab.
// Colours follow Caelestia's current scheme.
pragma ComponentBehavior: Bound

import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    property bool open: false
    property var windows: []
    property int selected: 0
    property int maxCols: 4

    // ---- Caelestia colours ----
    property var c: ({})
    function col(name, fallback) {
        const v = c[name];
        return v ? "#" + v : fallback;
    }
    readonly property color cPrimary: col("primary", "#c2c1ff")
    readonly property color cOnPrimary: col("onPrimary", "#2a2a60")
    readonly property color cBg: col("surfaceContainerLowest", "#0e0e12")
    readonly property color cCard: col("surfaceContainer", "#201f23")
    readonly property color cCardHigh: col("surfaceContainerHigh", "#2a292e")
    readonly property color cText: col("onSurface", "#e5e1e7")
    readonly property color cTextDim: col("onSurfaceVariant", "#c8c5d1")
    readonly property color cChip: col("surfaceVariant", "#47464f")
    readonly property string font: "Rubik"

    FileView {
        path: Quickshell.env("HOME") + "/.local/state/caelestia/scheme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.c = JSON.parse(text()).colours ?? {};
            } catch (e) {
                root.c = {};
            }
        }
    }

    // ---- Window list ----
    function appId(t) {
        return t?.wayland?.appId || t?.lastIpcObject?.class || "";
    }
    // Re-evaluate icons/names once desktop entries are loaded
    readonly property int entryCount: DesktopEntries.applications.values.length
    function entry(t) {
        if (entryCount < 0)
            return null;
        const id = appId(t);
        if (!id)
            return null;
        const lower = id.toLowerCase();
        const apps = DesktopEntries.applications.values;
        return DesktopEntries.byId(id) ?? DesktopEntries.byId(lower)
            ?? apps.find(a => (a.startupClass ?? "").toLowerCase() === lower)
            ?? apps.find(a => a.id.toLowerCase().endsWith(lower) || a.id.toLowerCase().endsWith(lower.split(".").pop()))
            ?? DesktopEntries.heuristicLookup(id);
    }
    function appName(t) {
        return entry(t)?.name || appId(t) || t?.title || "";
    }
    function appIcon(t) {
        const e = entry(t);
        return Quickshell.iconPath(e?.icon || appId(t).toLowerCase(), "application-x-executable");
    }
    // When opened with Super+Ctrl+Tab, empty workspaces are listed too
    property bool withEmpty: false
    function buildItems() {
        // Special workspaces (e.g. "todo") have negative ids; include them
        const tops = Hyprland.toplevels.values.filter(t => t.workspace && t.workspace.id !== 0);
        const list = tops.map(t => ({ t: t, ws: t.workspace.id, special: t.workspace.id < 0 ? t.workspace.name.replace(/^special:/, "") : "" }));
        if (withEmpty) {
            let max = 5;
            for (const it of list)
                max = Math.max(max, it.ws);
            max = Math.max(max, Hyprland.focusedWorkspace?.id ?? 1);
            for (let w = 1; w <= max; w++)
                if (!list.some(it => it.ws === w))
                    list.push({ t: null, ws: w, special: "" });
        }
        // Numbered workspaces first, special workspaces last
        const key = it => it.ws > 0 ? it.ws : 100000 - it.ws;
        list.sort((a, b) => key(a) - key(b));
        return list;
    }
    function rebuild() {
        const list = buildItems();
        windows = list;
        let i = list.findIndex(it => it.t?.activated);
        if (i < 0)
            i = list.findIndex(it => it.ws === Hyprland.focusedWorkspace?.id);
        selected = i >= 0 ? i : 0;
    }
    // Keep the selection when the list changes
    property string followAddr: ""
    function refresh() {
        const cur = windows[selected];
        const addr = followAddr || cur?.t?.address || "";
        const list = buildItems();
        windows = list;
        const i = addr ? list.findIndex(it => it.t?.address === addr) : list.findIndex(it => cur && !it.t && it.ws === cur.ws);
        if (i >= 0)
            selected = i;
        else
            selected = Math.min(selected, Math.max(0, list.length - 1));
    }
    readonly property int windowCount: windows.filter(it => it.t).length
    readonly property int wsCount: {
        let m = 5;
        for (const it of windows)
            m = Math.max(m, it.ws);
        return m;
    }
    readonly property int selectedWs: windows[selected]?.ws ?? Hyprland.focusedWorkspace?.id ?? 1
    readonly property int wsUsed: {
        const s = new Set(windows.filter(it => it.t).map(it => it.ws));
        return s.size;
    }

    function show() {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        rebuild();
        open = true;
    }
    function hide() {
        open = false;
        followAddr = "";
        withEmpty = false;
        // Leave Hyprland's "window-overview" submap (also when picked with the mouse)
        if (Hyprland.usingLua)
            Hyprland.dispatch(`hl.dsp.submap("reset")`);
    }
    function toggle() {
        open ? hide() : show();
    }
    function move(d) {
        if (windows.length === 0)
            return;
        selected = (selected + d + windows.length) % windows.length;
    }
    function activate(i) {
        const it = windows[i];
        hide();
        if (!it)
            return;
        if (it.t)
            Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ window = "address:0x${it.t.address}" })` : `focuswindow address:0x${it.t.address}`);
        else
            Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = "${it.ws}" })` : `workspace ${it.ws}`);
    }
    function pickWorkspace(ws) {
        const i = windows.findIndex(it => it.ws === ws);
        if (i >= 0) {
            selected = i;
        } else {
            hide();
            Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = "${ws}" })` : `workspace ${ws}`);
        }
    }

    // Move the selected (or given) window to another workspace; overview stays open
    property int dropWs: 0
    // Dragging: a card (dragIdx) or a workspace (dragWsId), and on which screen
    property int dragIdx: -1
    property int dragWsId: 0
    property string dragScreen: ""
    function endDrag() {
        dragIdx = -1;
        dragWsId = 0;
        dragScreen = "";
        dropWs = 0;
    }
    function moveTo(i, ws) {
        const it = windows[i];
        if (!it?.t || it.ws === ws)
            return;
        selected = i;
        followAddr = it.t.address;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.window.move({ window = "address:0x${it.t.address}", workspace = "${ws}", follow = false })` : `movetoworkspacesilent ${ws},address:0x${it.t.address}`);
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
        moveTimer.restart();
    }
    Timer {
        id: moveTimer
        interval: 200
        onTriggered: {
            Hyprland.refreshWorkspaces();
            root.refresh();
            root.followAddr = "";
        }
    }
    // Refresh when Hyprland reports a window move
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (root.open && ev.name.startsWith("movewindow")) {
                Hyprland.refreshToplevels();
                moveTimer.restart();
            }
        }
    }

    // ---- Monitors ----
    readonly property var mons: Hyprland.monitors.values.slice().sort((a, b) => a.x - b.x)
    function monLabel(m) {
        const n = m?.name ?? "";
        if (!n)
            return "";
        if (n.startsWith("eDP") || n.startsWith("LVDS") || n.startsWith("DSI"))
            return "Laptop";
        return mons.filter(x => !x.name.startsWith("eDP")).length > 1 ? n : "Monitor";
    }
    function wsMonitor(ws) {
        return Hyprland.workspaces.values.find(w => w.id === ws)?.monitor ?? null;
    }
    // Move a whole workspace (with its windows) to another monitor
    function moveWsToMonitor(ws, m) {
        if (!(ws > 0) || !m || !wsMonitor(ws) || wsMonitor(ws).name === m.name)
            return;
        Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.workspace.move({ workspace = "${ws}", monitor = "${m.name}" })` : `moveworkspacetomonitor ${ws} ${m.name}`);
        Hyprland.refreshWorkspaces();
        Hyprland.refreshMonitors();
        moveTimer.restart();
    }
    function moveDir(d) {
        const ws = selectedWs;
        const idx = mons.findIndex(m => m.name === wsMonitor(ws)?.name);
        const target = mons[idx + d];
        if (idx >= 0 && target)
            moveWsToMonitor(ws, target);
    }
    GlobalShortcut {
        appid: "window-overview"
        name: "monleft"
        onPressed: if (root.open) root.moveDir(-1)
    }
    GlobalShortcut {
        appid: "window-overview"
        name: "monright"
        onPressed: if (root.open) root.moveDir(1)
    }

    // Super + digit: move the selected window to that workspace
    Instantiator {
        model: 9
        delegate: GlobalShortcut {
            required property int index
            appid: "window-overview"
            name: "move" + (index + 1)
            onPressed: if (root.open) root.moveTo(root.selected, index + 1)
        }
    }

    // Alt+Tab logic: the first press opens and selects the next window,
    // each Tab while Super is held advances, releasing Super activates.
    function step(d, empty) {
        if (!open) {
            withEmpty = !!empty;
            show();
        } else if (empty && !withEmpty) {
            withEmpty = true;
            refresh();
        }
        move(d);
    }

    // Super+Tab -> hl.dsp.global("window-overview:toggle")
    GlobalShortcut {
        appid: "window-overview"
        name: "toggle"
        description: "Next window"
        onPressed: root.step(1)
    }

    // Super+Shift+Tab -> hl.dsp.global("window-overview:prev")
    GlobalShortcut {
        appid: "window-overview"
        name: "prev"
        description: "Previous window"
        onPressed: root.step(-1)
    }

    // Super+Ctrl+Tab: include empty workspaces
    GlobalShortcut {
        appid: "window-overview"
        name: "all"
        description: "Next (including empty workspaces)"
        onPressed: root.step(1, true)
    }
    GlobalShortcut {
        appid: "window-overview"
        name: "allprev"
        description: "Previous (including empty workspaces)"
        onPressed: root.step(-1, true)
    }

    // The following come from the "window-overview" submap in Hyprland
    GlobalShortcut {
        appid: "window-overview"
        name: "down"
        onPressed: root.step(root.cols)
    }
    GlobalShortcut {
        appid: "window-overview"
        name: "up"
        onPressed: root.step(-root.cols)
    }
    GlobalShortcut {
        appid: "window-overview"
        name: "accept"
        onPressed: if (root.open) root.activate(root.selected)
    }
    GlobalShortcut {
        appid: "window-overview"
        name: "cancel"
        onPressed: root.hide()
    }

    readonly property int cols: Math.max(1, Math.min(windows.length, maxCols))

    // From a terminal: qs -c window-overview ipc call window-overview toggle
    IpcHandler {
        target: "window-overview"
        function toggle(): void {
            root.toggle();
        }
    }

    Connections {
        target: Hyprland.toplevels
        function onValuesChanged() {
            if (root.open)
                root.refresh();
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property var modelData
            screen: modelData
            visible: root.open

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            // Keys are handled by Hyprland's submap; the layer takes no keyboard focus
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.namespace: "window-overview"
            color: "transparent"

            readonly property int cols: Math.max(1, Math.min(root.windows.length, root.maxCols))
            readonly property int gap: 32
            // Which strip target is under the point? (0 if none)
            property point ghostPos
            function targetAt(sp) {
                const p = wsRow.mapFromItem(null, sp.x, sp.y);
                const c = wsRow.childAt(p.x, p.y);
                if (c?.monIdx !== undefined && c.monIdx >= 0)
                    return -(c.monIdx + 1);
                return c?.wsId ?? 0;
            }
            readonly property real cardW: Math.min(500, (width - 240 - (cols - 1) * gap) / cols)
            readonly property real thumbH: cardW * 9 / 16

            Rectangle {
                anchors.fill: parent
                color: root.cBg
                opacity: 0.88
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.hide()
            }

            Rectangle {
                id: ghost
                z: 100
                visible: root.dragScreen === win.screen.name && (root.dragIdx >= 0 || root.dragWsId > 0)
                readonly property var it: root.dragIdx >= 0 ? root.windows[root.dragIdx] : null
                width: Math.min(320, ghostRow.implicitWidth + 32)
                height: 52
                radius: 16
                x: win.ghostPos.x - width / 2
                y: win.ghostPos.y - height / 2
                color: root.cCardHigh
                border.width: 2
                border.color: root.cPrimary

                Row {
                    id: ghostRow
                    anchors.centerIn: parent
                    spacing: 10
                    Image {
                        visible: !!ghost.it?.t
                        width: visible ? 26 : 0
                        height: 26
                        sourceSize: Qt.size(52, 52)
                        source: ghost.it?.t ? root.appIcon(ghost.it.t) : ""
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        width: Math.min(implicitWidth, 250)
                        elide: Text.ElideRight
                        text: ghost.it?.t ? (ghost.it.t.title || root.appName(ghost.it.t)) : "Workspace " + root.dragWsId
                        color: root.cText
                        font.family: root.font
                        font.pixelSize: 16
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            Column {
                id: content
                anchors.centerIn: parent
                spacing: 28

                opacity: root.open ? 1 : 0
                scale: root.open ? 1 : 0.96
                Behavior on opacity {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                Column {
                    x: (content.width - grid.width) / 2
                    spacing: 6

                    Text {
                        text: "Open windows"
                        color: root.cText
                        font.family: root.font
                        font.pixelSize: 28
                    }
                    Text {
                        text: root.windows.length === 0 ? "No open windows" : `${root.windowCount} windows · ${root.wsUsed} workspaces`
                        color: root.cTextDim
                        font.family: root.font
                        font.pixelSize: 17
                    }
                }

                Grid {
                    id: grid
                    anchors.horizontalCenter: parent.horizontalCenter
                    columns: win.cols
                    spacing: win.gap

                    Repeater {
                        model: root.windows

                        Item {
                            id: card

                            required property var modelData
                            required property int index
                            readonly property bool sel: index === root.selected
                            readonly property var tl: modelData.t
                            readonly property bool empty: !modelData.t

                            width: win.cardW
                            height: 56 + win.thumbH + 14
                            readonly property bool dragging: root.dragIdx === index
                            opacity: dragging ? 0.4 : 1

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -6
                                radius: 22
                                color: "transparent"
                                border.width: 3
                                border.color: root.cPrimary
                                opacity: card.sel ? 1 : 0
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 120
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 18
                                color: card.sel || hover.containsMouse ? root.cCardHigh : root.cCard
                                Behavior on color {
                                    ColorAnimation {
                                        duration: 120
                                    }
                                }
                            }

                            Row {
                                x: 16
                                y: 14
                                spacing: 10
                                width: parent.width - 32

                                Image {
                                    width: card.empty ? 0 : 26
                                    height: 26
                                    visible: !card.empty
                                    sourceSize: Qt.size(52, 52)
                                    source: card.empty ? "" : root.appIcon(card.tl)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    width: parent.width - 26 - 10 - chip.width - 10
                                    text: card.empty ? "Workspace " + card.modelData.ws : (card.tl.title || root.appName(card.tl))
                                    elide: Text.ElideRight
                                    color: root.cText
                                    font.family: root.font
                                    font.pixelSize: 17
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Rectangle {
                                    id: chip
                                    width: chipText.implicitWidth + 20
                                    height: 26
                                    radius: 13
                                    color: card.sel ? root.cPrimary : root.cChip
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text {
                                        id: chipText
                                        anchors.centerIn: parent
                                        text: card.modelData.special ? card.modelData.special.charAt(0).toUpperCase() + card.modelData.special.slice(1) : "WS " + card.modelData.ws
                                        color: card.sel ? root.cOnPrimary : root.cTextDim
                                        font.family: root.font
                                        font.pixelSize: 13
                                    }
                                }
                            }

                            Item {
                                x: 10
                                y: 56
                                width: parent.width - 20
                                height: win.thumbH - 6

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: root.cBg
                                }
                                ScreencopyView {
                                    anchors.centerIn: parent
                                    captureSource: root.open && !card.empty ? (card.tl.wayland ?? null) : null
                                    live: root.open
                                    visible: !card.empty
                                    constraintSize: Qt.size(parent.width, parent.height)
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: card.empty
                                    text: "Empty"
                                    color: root.cTextDim
                                    font.family: root.font
                                    font.pixelSize: 20
                                }
                            }

                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                property point start
                                onEntered: if (root.dragIdx < 0) root.selected = card.index
                                onPressed: mouse => start = mapToItem(null, mouse.x, mouse.y)
                                onPositionChanged: mouse => {
                                    if (!pressed || card.empty)
                                        return;
                                    const p = mapToItem(null, mouse.x, mouse.y);
                                    if (!card.dragging && Math.hypot(p.x - start.x, p.y - start.y) > 12) {
                                        root.dragIdx = card.index;
                                        root.dragScreen = win.screen.name;
                                        root.selected = card.index;
                                    }
                                    if (card.dragging) {
                                        win.ghostPos = p;
                                        root.dropWs = win.targetAt(p);
                                    }
                                }
                                onReleased: mouse => {
                                    if (card.dragging) {
                                        const ws = win.targetAt(mapToItem(null, mouse.x, mouse.y));
                                        root.endDrag();
                                        if (ws > 0)
                                            root.moveTo(card.index, ws);
                                        else if (ws < 0)
                                            root.moveWsToMonitor(card.modelData.ws, root.mons[-ws - 1]);
                                    } else {
                                        root.activate(card.index);
                                    }
                                }
                            }
                        }
                    }
                }

                // Workspace strip
                Row {
                    id: wsRow
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14

                    Repeater {
                        model: root.mons.length > 1 ? root.mons.filter((m, i) => i === 0) : []

                        Rectangle {
                            id: mon

                            required property var modelData
                            readonly property int monIdx: root.mons.indexOf(modelData)
                            readonly property bool hot: root.dropWs === -(monIdx + 1) || monHover.containsMouse

                            width: 116
                            height: 84
                            radius: 16
                            color: hot ? root.cChip : "transparent"
                            border.width: 2
                            border.color: hot ? root.cPrimary : root.cChip

                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "←"
                                    color: root.cTextDim
                                    font.family: root.font
                                    font.pixelSize: 22
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.monLabel(mon.modelData)
                                    color: root.cText
                                    font.family: root.font
                                    font.pixelSize: 15
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "move workspace"
                                    color: root.cTextDim
                                    font.family: root.font
                                    font.pixelSize: 12
                                }
                            }

                            MouseArea {
                                id: monHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.moveWsToMonitor(root.selectedWs, mon.modelData)
                            }
                        }
                    }

                    Repeater {
                        model: root.wsCount

                        Rectangle {
                            id: ws

                            required property int index
                            readonly property int wsId: index + 1
                            readonly property var apps: root.windows.filter(it => it.t && it.ws === wsId).map(it => it.t)
                            readonly property bool sel: wsId === root.selectedWs

                            readonly property string screenName: root.monLabel(root.wsMonitor(wsId))

                            width: 116
                            height: 84
                            radius: 16
                            color: sel ? root.cPrimary : (wsHover.containsMouse || root.dropWs === wsId ? root.cChip : root.cCardHigh)
                            border.width: root.dropWs === wsId ? 3 : 0
                            border.color: root.cPrimary
                            Behavior on color {
                                ColorAnimation {
                                    duration: 140
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: ws.wsId
                                    color: ws.sel ? root.cOnPrimary : root.cText
                                    font.family: root.font
                                    font.pixelSize: 24
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 100
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: ws.apps.length === 0 ? "empty" : root.appName(ws.apps[0]) + (ws.apps.length > 1 ? " ×" + ws.apps.length : "")
                                    color: ws.sel ? root.cOnPrimary : root.cTextDim
                                    font.family: root.font
                                    font.pixelSize: 13
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: ws.screenName || " "
                                    color: ws.sel ? root.cOnPrimary : root.cTextDim
                                    opacity: 0.75
                                    font.family: root.font
                                    font.pixelSize: 11
                                }
                            }

                            readonly property bool dragging: root.dragWsId === wsId
                            opacity: dragging ? 0.4 : 1

                            MouseArea {
                                id: wsHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: ws.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                property point start
                                onPressed: mouse => start = mapToItem(null, mouse.x, mouse.y)
                                onPositionChanged: mouse => {
                                    if (!pressed || !root.wsMonitor(ws.wsId))
                                        return;
                                    const p = mapToItem(null, mouse.x, mouse.y);
                                    if (!ws.dragging && Math.hypot(p.x - start.x, p.y - start.y) > 12) {
                                        root.dragWsId = ws.wsId;
                                        root.dragScreen = win.screen.name;
                                    }
                                    if (ws.dragging) {
                                        win.ghostPos = p;
                                        const t = win.targetAt(p);
                                        root.dropWs = t < 0 ? t : 0;
                                    }
                                }
                                onReleased: mouse => {
                                    if (ws.dragging) {
                                        const t = win.targetAt(mapToItem(null, mouse.x, mouse.y));
                                        root.endDrag();
                                        if (t < 0)
                                            root.moveWsToMonitor(ws.wsId, root.mons[-t - 1]);
                                    } else {
                                        root.pickWorkspace(ws.wsId);
                                    }
                                }
                            }
                        }
                    }

                    Repeater {
                        model: root.mons.length > 1 ? root.mons.filter((m, i) => i > 0) : []

                        Rectangle {
                            id: mon

                            required property var modelData
                            readonly property int monIdx: root.mons.indexOf(modelData)
                            readonly property bool hot: root.dropWs === -(monIdx + 1) || monHover.containsMouse

                            width: 116
                            height: 84
                            radius: 16
                            color: hot ? root.cChip : "transparent"
                            border.width: 2
                            border.color: hot ? root.cPrimary : root.cChip

                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "→"
                                    color: root.cTextDim
                                    font.family: root.font
                                    font.pixelSize: 22
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.monLabel(mon.modelData)
                                    color: root.cText
                                    font.family: root.font
                                    font.pixelSize: 15
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "move workspace"
                                    color: root.cTextDim
                                    font.family: root.font
                                    font.pixelSize: 12
                                }
                            }

                            MouseArea {
                                id: monHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.moveWsToMonitor(root.selectedWs, mon.modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
