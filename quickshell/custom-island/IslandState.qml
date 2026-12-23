pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.UPower

Singleton {
    id: root

    // === STATE MACHINE ===
    // 3 state utama (selalu floating, tanpa auto-hide/micro-pill): IDLE, DRAG_OVER, EXPANDED
    property bool expanded: false
    property bool pinned: false
    property bool dragActive: false
    property bool inputFocused: false
    property bool pointerInside: false
    property string activeTab: "shelf" // "shelf" | "rest" | "quick"

    // Transient feedback toast di dalam expanded panel
    property string statusToast: ""

    // === CLOCK (update 1x/menit, selalu aktif karena pill selalu floating) ===
    property string timeText: Qt.formatTime(new Date(), "HH:mm")
    property string dateText: Qt.formatDate(new Date(), "ddd, d MMM")

    function _updateClock() {
        const now = new Date();
        root.timeText = Qt.formatTime(now, "HH:mm");
        root.dateText = Qt.formatDate(now, "ddd, d MMM");
        const msToNextMin = (60 - now.getSeconds()) * 1000 - now.getMilliseconds() + 50;
        clockTimer.interval = Math.max(1000, msToNextMin);
    }

    Timer {
        id: clockTimer
        interval: 60000
        repeat: true
        running: true
        onTriggered: root._updateClock()
    }

    readonly property string islandState: {
        if (root.dragActive) return "DRAG_OVER";
        if (root.expanded) return "EXPANDED";
        return "IDLE";
    }

    readonly property bool hasAttentionDot: root.shelfItems.length > 0 || root.reminderRunning || root.alertPulse

    // === HOVER & COLLAPSE TIMERS ===
    Timer {
        id: hoverTimer
        interval: Config.hoverDelay
        repeat: false
        onTriggered: {
            if (root.pointerInside && !root.expanded && !root.dragActive) {
                root.expanded = true;
                root._updateClock();
            }
        }
    }

    Timer {
        id: collapseTimer
        interval: Config.collapseDelay
        repeat: false
        onTriggered: {
            if (root.pointerInside || root.dragActive || root.inputFocused) return;
            if (!root.pinned) {
                root.expanded = false;
            }
        }
    }

    Timer {
        id: toastTimer
        interval: 1800
        repeat: false
        onTriggered: root.statusToast = ""
    }

    function showToast(msg) {
        root.statusToast = msg;
        toastTimer.restart();
    }

    function onPointerEntered() {
        root.pointerInside = true;
        collapseTimer.stop();
        if (!root.expanded && !root.dragActive) {
            hoverTimer.restart();
        }
    }

    function onPointerExited() {
        root.pointerInside = false;
        hoverTimer.stop();
        if (root.expanded && !root.pinned && !root.inputFocused) {
            collapseTimer.restart();
        }
    }

    function expand(tabName) {
        hoverTimer.stop();
        collapseTimer.stop();
        if (tabName) root.activeTab = tabName;
        root.expanded = true;
        root._updateClock();
    }

    function collapse(force) {
        hoverTimer.stop();
        collapseTimer.stop();
        if (force || !root.pinned) {
            root.expanded = false;
        }
    }

    function toggleExpand() {
        if (root.expanded) {
            root.collapse(true);
        } else {
            root.expand(root.activeTab);
        }
    }

    function togglePin() {
        root.pinned = !root.pinned;
        root.showToast(root.pinned ? "Panel di-pin" : "Pin dilepas");
    }

    function openShelf() {
        root.expand("shelf");
    }

    function setDragActive(active) {
        root.dragActive = active;
        if (active) {
            hoverTimer.stop();
            collapseTimer.stop();
            root.activeTab = "shelf";
            root.expanded = true;
        } else if (!root.pointerInside && !root.pinned && !root.inputFocused) {
            collapseTimer.restart();
        }
    }

    // === SHELF (RAK SEMENTARA + PERSISTENSI JSON) ===
    property var shelfItems: []
    property bool _shelfLoaded: false
    property var _dirCheckQueue: []

    function _encodePathForUri(localPath) {
        const parts = localPath.split("/");
        const encoded = [];
        for (let i = 0; i < parts.length; i++) {
            encoded.push(encodeURIComponent(parts[i]));
        }
        let uri = encoded.join("/");
        if (!uri.startsWith("/")) uri = "/" + uri;
        return "file://" + uri;
    }

    function toFileUri(pathOrUri) {
        const s = String(pathOrUri || "").trim();
        if (s.startsWith("file://")) return s;
        return root._encodePathForUri(s);
    }

    function fromFileUri(uri) {
        let s = String(uri || "").trim();
        if (s.startsWith("file://")) {
            s = s.substring(7);
            try {
                s = decodeURIComponent(s);
            } catch (e) {}
        }
        return s;
    }

    function _baseName(pathStr) {
        const clean = String(pathStr || "").replace(/\/+$/, "");
        const idx = clean.lastIndexOf("/");
        return idx >= 0 ? clean.substring(idx + 1) : clean;
    }

    function _isImagePath(pathStr) {
        return /\.(png|jpe?g|webp|gif|bmp|svg|avif|ico)$/i.test(String(pathStr || ""));
    }

    function _isHttpUrl(str) {
        return /^https?:\/\/\S+$/i.test(String(str || "").trim());
    }

    function _isFileLikePath(str) {
        const s = String(str || "").trim();
        return s.startsWith("file://") || s.startsWith("/");
    }

    function _genId() {
        return Date.now().toString(36) + "-" + Math.random().toString(36).substring(2, 7);
    }

    function _enforceShelfLimit(items) {
        if (items.length <= Config.maxShelfItems) return items;
        const next = items.slice();
        for (let i = next.length - 1; i >= 0 && next.length > Config.maxShelfItems; i--) {
            if (!next[i].pinned) {
                next.splice(i, 1);
            }
        }
        while (next.length > Config.maxShelfItems) {
            next.pop();
        }
        return next;
    }

    function _saveShelf() {
        if (!root._shelfLoaded) return;
        const payload = JSON.stringify(root.shelfItems);
        shelfSaveProc.pendingPayload = payload;
        if (!shelfSaveProc.running) {
            shelfSaveProc.startSave();
        }
    }

    // Atomic save via python3 single-line stdin (JSON.stringify escapes newlines -> instant EOF-free read)
    Process {
        id: shelfSaveProc
        property string pendingPayload: ""
        property string _activePayload: ""
        stdinEnabled: true
        command: [
            "python3", "-c",
            "import json, os, sys; p = sys.argv[1]; line = sys.stdin.readline(); data = json.loads(line); os.makedirs(os.path.dirname(p), exist_ok=True); t = p + '.tmp'; f = open(t, 'w', encoding='utf-8'); json.dump(data, f, indent=2); f.write('\\n'); f.close(); os.replace(t, p)",
            Config.shelfStatePath
        ]
        function startSave() {
            shelfSaveProc._activePayload = shelfSaveProc.pendingPayload;
            shelfSaveProc.pendingPayload = "";
            shelfSaveProc.running = true;
        }
        onStarted: {
            write(shelfSaveProc._activePayload + "\n");
        }
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                console.warn("[custom-island] Gagal menyimpan shelf.json, exit:", exitCode);
            }
            if (shelfSaveProc.pendingPayload !== "") {
                shelfSaveProc.startSave();
            }
        }
    }

    FileView {
        id: shelfFile
        path: Config.shelfStatePath
        onLoaded: {
            const raw = typeof text === "function" ? text() : text;
            try {
                const parsed = JSON.parse(raw);
                if (Array.isArray(parsed)) {
                    root.shelfItems = parsed.slice(0, Config.maxShelfItems);
                }
            } catch (e) {
                console.warn("[custom-island] shelf.json parse warning:", e);
            }
            root._shelfLoaded = true;
        }
        onLoadFailed: {
            root._shelfLoaded = true;
        }
    }

    function addShelfEntry(rawInput) {
        const s = String(rawInput || "").trim();
        if (s === "") return false;

        let item = null;
        if (root._isFileLikePath(s)) {
            const localPath = root.fromFileUri(s);
            const uri = root.toFileUri(localPath);
            const isImg = root._isImagePath(localPath);
            item = {
                id: root._genId(),
                type: isImg ? "image" : "file",
                value: uri,
                path: localPath,
                name: root._baseName(localPath) || localPath,
                pinned: false,
                addedAt: Date.now()
            };
        } else if (root._isHttpUrl(s)) {
            item = {
                id: root._genId(),
                type: "url",
                value: s,
                path: "",
                name: s.replace(/^https?:\/\//i, ""),
                pinned: false,
                addedAt: Date.now()
            };
        } else {
            const trimmed = s.length > Config.maxSnippetLength ? s.substring(0, Config.maxSnippetLength) : s;
            item = {
                id: root._genId(),
                type: "text",
                value: trimmed,
                path: "",
                name: trimmed.replace(/\s+/g, " ").trim(),
                pinned: false,
                addedAt: Date.now()
            };
        }

        // Hindari duplikat persis (pindahkan ke paling atas)
        const filtered = root.shelfItems.filter(it => it.value !== item.value);
        if (filtered.length !== root.shelfItems.length) {
            const existing = root.shelfItems.find(it => it.value === item.value);
            if (existing) item.pinned = !!existing.pinned;
        }
        filtered.unshift(item);
        root.shelfItems = root._enforceShelfLimit(filtered);
        root._saveShelf();

        // Jika file non-image, cek apakah ternyata folder (one-shot async, ringan)
        if (item.type === "file" && item.path !== "") {
            root._queueDirCheck(item.id, item.path);
        }
        return true;
    }

    function _queueDirCheck(id, path) {
        root._dirCheckQueue.push({ id: id, path: path });
        if (!dirCheckProc.running) {
            root._runNextDirCheck();
        }
    }

    function _runNextDirCheck() {
        if (root._dirCheckQueue.length === 0) return;
        const job = root._dirCheckQueue.shift();
        dirCheckProc.jobId = job.id;
        dirCheckProc.command = ["test", "-d", job.path];
        dirCheckProc.running = true;
    }

    Process {
        id: dirCheckProc
        property string jobId: ""
        onExited: (exitCode) => {
            if (exitCode === 0) {
                const updated = root.shelfItems.map(it => {
                    if (it.id === dirCheckProc.jobId) {
                        const copy = Object.assign({}, it);
                        copy.type = "folder";
                        return copy;
                    }
                    return it;
                });
                root.shelfItems = updated;
                root._saveShelf();
            }
            root._runNextDirCheck();
        }
    }

    function addDrop(urls, textData) {
        let addedCount = 0;
        if (urls && urls.length > 0) {
            for (let i = 0; i < urls.length; i++) {
                const u = String(urls[i] || "").trim();
                if (u !== "" && root.addShelfEntry(u)) addedCount++;
            }
        } else if (textData && String(textData).trim() !== "") {
            const lines = String(textData).split(/\r?\n/);
            const allUris = lines.every(l => l.trim() === "" || root._isFileLikePath(l.trim()) || root._isHttpUrl(l.trim()));
            if (allUris && lines.length > 1) {
                for (let i = 0; i < lines.length; i++) {
                    if (root.addShelfEntry(lines[i])) addedCount++;
                }
            } else {
                if (root.addShelfEntry(textData)) addedCount++;
            }
        }
        if (addedCount > 0) {
            root.showToast(addedCount + " item ditambahkan");
        }
    }

    function removeShelfItem(id) {
        root.shelfItems = root.shelfItems.filter(it => it.id !== id);
        root._saveShelf();
    }

    function togglePinShelfItem(id) {
        root.shelfItems = root.shelfItems.map(it => {
            if (it.id === id) {
                const copy = Object.assign({}, it);
                copy.pinned = !copy.pinned;
                return copy;
            }
            return it;
        });
        root._saveShelf();
    }

    function clearUnpinnedShelf() {
        const before = root.shelfItems.length;
        root.shelfItems = root.shelfItems.filter(it => !!it.pinned);
        const removed = before - root.shelfItems.length;
        root._saveShelf();
        root.showToast(removed > 0 ? (removed + " item dibersihkan") : "Tidak ada item unpinned");
    }

    function copyFileUri(item) {
        if (!item) return;
        const uri = root.toFileUri(item.path || item.value);
        Quickshell.execDetached(["bash", "-c", "printf '%s\\r\\n' \"$1\" | wl-copy -t text/uri-list", "_", uri]);
        root.showToast("File disalin (URI)");
    }

    function copyItemText(item) {
        if (!item) return;
        const text = (item.type === "file" || item.type === "image" || item.type === "folder")
            ? (item.path || root.fromFileUri(item.value))
            : item.value;
        Quickshell.execDetached(["wl-copy", "--", text]);
        root.showToast((item.type === "url" ? "URL" : (item.type === "text" ? "Teks" : "Path")) + " disalin");
    }

    function openShelfItem(item) {
        if (!item) return;
        const target = (item.type === "file" || item.type === "image" || item.type === "folder")
            ? (item.path || root.fromFileUri(item.value))
            : item.value;
        if (target && target !== "") {
            Quickshell.execDetached(["xdg-open", target]);
            root.showToast("Membuka...");
        }
    }

    // Quick paste 1 klik (prioritaskan text/uri-list, fallback text/plain)
    function pasteFromClipboard() {
        if (pasteProc.running) return;
        pasteProc.mode = "uri";
        pasteProc.command = ["wl-paste", "--no-newline", "--type", "text/uri-list"];
        pasteProc.running = true;
    }

    Process {
        id: pasteProc
        property string mode: "uri"
        stdout: StdioCollector {
            id: pasteOut
        }
        onExited: (exitCode) => {
            const txt = (pasteOut.text || "").trim();
            if (pasteProc.mode === "uri") {
                if (exitCode === 0 && txt !== "") {
                    const lines = txt.split(/\r?\n/).filter(l => l.trim() !== "" && !l.trim().startsWith("#"));
                    if (lines.length > 0) {
                        root.addDrop(lines, "");
                        return;
                    }
                }
                pasteProc.mode = "text";
                pasteProc.command = ["wl-paste", "--no-newline"];
                pasteProc.running = true;
            } else {
                if (exitCode === 0 && txt !== "") {
                    root.addDrop([], txt);
                } else {
                    root.showToast("Clipboard kosong");
                }
            }
        }
    }

    // === REMINDER (20-20-20 + CUSTOM COUNTDOWN) ===
    property string reminderMode: "202020" // "202020" | "custom"
    property string reminderPhase: "focus" // "focus" | "break"
    property int reminderTotalSec: Config.focus202020Minutes * 60
    property int reminderRemainingSec: Config.focus202020Minutes * 60
    property bool reminderRunning: false
    property bool alertPulse: false

    readonly property string reminderFormatted: {
        const sec = Math.max(0, root.reminderRemainingSec);
        const m = Math.floor(sec / 60);
        const s = sec % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    readonly property real reminderProgress: {
        if (root.reminderTotalSec <= 0) return 0;
        return Math.max(0, Math.min(1, 1 - (root.reminderRemainingSec / root.reminderTotalSec)));
    }

    Timer {
        id: reminderTimer
        interval: 1000
        repeat: true
        running: root.reminderRunning
        onTriggered: {
            if (root.reminderRemainingSec > 1) {
                root.reminderRemainingSec--;
                return;
            }
            root.reminderRemainingSec = 0;
            root._onReminderFinished();
        }
    }

    Timer {
        id: alertPulseTimer
        interval: Config.alertPulseDuration
        repeat: false
        onTriggered: root.alertPulse = false
    }

    function _sendNotify(title, body, urgency) {
        Quickshell.execDetached([
            "notify-send",
            "-a", "Custom Island",
            "-u", urgency || "normal",
            "-t", "6000",
            title,
            body
        ]);
    }

    function _triggerAlertPulse() {
        root.alertPulse = true;
        alertPulseTimer.restart();
    }

    function _onReminderFinished() {
        root._triggerAlertPulse();
        if (root.reminderMode === "202020") {
            if (root.reminderPhase === "focus") {
                root._sendNotify("Istirahat Mata (20-20-20)", "Pandang objek sejauh 20 kaki selama 20 detik.", "normal");
                root.reminderPhase = "break";
                root.reminderTotalSec = Config.break202020Seconds;
                root.reminderRemainingSec = Config.break202020Seconds;
                root.reminderRunning = true;
            } else {
                root._sendNotify("Istirahat Selesai", "Kembali fokus 20 menit berikutnya.", "low");
                root.reminderPhase = "focus";
                root.reminderTotalSec = Config.focus202020Minutes * 60;
                root.reminderRemainingSec = Config.focus202020Minutes * 60;
                root.reminderRunning = false;
            }
        } else {
            root._sendNotify("Timer Selesai", "Waktunya istirahat, minum, atau stretching.", "normal");
            root.reminderRunning = false;
        }
    }

    function setPreset202020() {
        root.reminderMode = "202020";
        root.reminderPhase = "focus";
        root.reminderTotalSec = Config.focus202020Minutes * 60;
        root.reminderRemainingSec = Config.focus202020Minutes * 60;
        root.reminderRunning = false;
        root.alertPulse = false;
        alertPulseTimer.stop();
    }

    function setCustomMinutes(mins) {
        const m = Math.max(1, Number(mins) || 5);
        root.reminderMode = "custom";
        root.reminderPhase = "focus";
        root.reminderTotalSec = m * 60;
        root.reminderRemainingSec = m * 60;
        root.reminderRunning = false;
        root.alertPulse = false;
        alertPulseTimer.stop();
    }

    function startReminder() {
        if (root.reminderRemainingSec <= 0) {
            root.reminderRemainingSec = root.reminderTotalSec;
        }
        root.alertPulse = false;
        alertPulseTimer.stop();
        root.reminderRunning = true;
    }

    function pauseReminder() {
        root.reminderRunning = false;
    }

    function toggleReminder() {
        if (root.reminderRunning) {
            root.pauseReminder();
            root.showToast("Timer dijeda");
        } else {
            root.startReminder();
            root.showToast("Timer berjalan");
        }
    }

    function snoozeReminder() {
        const add = Config.snoozeMinutes * 60;
        root.reminderPhase = "focus";
        root.reminderRemainingSec = Math.max(0, root.reminderRemainingSec) + add;
        if (root.reminderRemainingSec > root.reminderTotalSec) {
            root.reminderTotalSec = root.reminderRemainingSec;
        }
        root.alertPulse = false;
        alertPulseTimer.stop();
        root.reminderRunning = true;
        root.showToast("Snooze +" + Config.snoozeMinutes + "m");
    }

    function resetReminder() {
        root.reminderRunning = false;
        root.alertPulse = false;
        alertPulseTimer.stop();
        if (root.reminderMode === "202020") {
            root.reminderPhase = "focus";
            root.reminderTotalSec = Config.focus202020Minutes * 60;
        }
        root.reminderRemainingSec = root.reminderTotalSec;
    }

    function clearAlertPulse() {
        root.alertPulse = false;
        alertPulseTimer.stop();
    }

    // === MPRIS (MINIMALIS KONTEKSTUAL) ===
    function _isIgnoredPlayer(p) {
        if (!p) return true;
        const bus = p.dbusName || "";
        return bus === "org.mpris.MediaPlayer2.playerctld" || bus.startsWith("org.mpris.MediaPlayer2.playerctld.");
    }

    readonly property var _mprisWatch: {
        const out = [];
        try {
            if (Mpris.players && Mpris.players.values) {
                const list = Mpris.players.values;
                for (let i = 0; i < list.length; i++) {
                    const p = list[i];
                    if (root._isIgnoredPlayer(p)) continue;
                    out.push(p.dbusName, p.isPlaying, p.playbackState, p.trackTitle);
                }
            }
        } catch (e) {}
        return out;
    }

    readonly property var activePlayer: {
        const _ = root._mprisWatch;
        try {
            if (!Mpris.players || !Mpris.players.values) return null;
            const list = Mpris.players.values.filter(p => !root._isIgnoredPlayer(p));
            const playing = list.find(p => p.isPlaying === true);
            if (playing) return playing;
            const loaded = list.find(p => p.playbackState !== MprisPlaybackState.Stopped && (p.trackTitle || "") !== "");
            if (loaded) return loaded;
            return null;
        } catch (e) {
            return null;
        }
    }

    readonly property bool hasActiveMedia: root.activePlayer !== null
    readonly property bool isMediaPlaying: {
        try {
            return root.activePlayer ? root.activePlayer.isPlaying === true : false;
        } catch (e) { return false; }
    }
    readonly property string mediaTitle: {
        try {
            return root.activePlayer ? String(root.activePlayer.trackTitle || "") : "";
        } catch (e) { return ""; }
    }
    readonly property string mediaArtist: {
        try {
            return root.activePlayer ? String(root.activePlayer.trackArtist || "") : "";
        } catch (e) { return ""; }
    }
    readonly property bool canMediaPrev: {
        try {
            return root.activePlayer ? !!root.activePlayer.canGoPrevious : false;
        } catch (e) { return false; }
    }
    readonly property bool canMediaNext: {
        try {
            return root.activePlayer ? !!root.activePlayer.canGoNext : false;
        } catch (e) { return false; }
    }
    readonly property bool canMediaToggle: {
        try {
            return root.activePlayer ? !!root.activePlayer.canTogglePlaying : false;
        } catch (e) { return false; }
    }

    function mediaPrev() {
        if (root.activePlayer && root.canMediaPrev) root.activePlayer.previous();
    }

    function mediaToggle() {
        if (!root.activePlayer) return;
        if (typeof root.activePlayer.togglePlaying === "function") {
            root.activePlayer.togglePlaying();
        } else if (root.isMediaPlaying) {
            root.activePlayer.pause();
        } else {
            root.activePlayer.play();
        }
    }

    function mediaNext() {
        if (root.activePlayer && root.canMediaNext) root.activePlayer.next();
    }

    // === BATTERY (KONTEKSTUAL MINIMALIS) ===
    readonly property bool hasBattery: UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
    readonly property int batteryPct: UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage * 100) : 0
    readonly property bool isCharging: UPower.displayDevice.ready && (
        UPower.displayDevice.state === UPowerDeviceState.Charging ||
        UPower.displayDevice.state === UPowerDeviceState.FullyCharged
    )
    readonly property bool isLowBattery: root.hasBattery && !root.isCharging && root.batteryPct < Config.lowBatteryThreshold
    property bool batteryJustChanged: false
    property bool _chargingStateInitialized: false
    property bool _lastChargingState: false

    Timer {
        id: batteryNoticeTimer
        interval: Config.batteryNoticeDuration
        repeat: false
        onTriggered: root.batteryJustChanged = false
    }

    onIsChargingChanged: {
        if (!root.hasBattery) return;
        if (!root._chargingStateInitialized) {
            root._chargingStateInitialized = true;
            root._lastChargingState = root.isCharging;
            return;
        }
        if (root._lastChargingState !== root.isCharging) {
            root._lastChargingState = root.isCharging;
            root.batteryJustChanged = true;
            batteryNoticeTimer.restart();
        }
    }

    readonly property bool batteryProminent: root.isLowBattery || root.batteryJustChanged

    Component.onCompleted: {
        root._updateClock();
        if (root.hasBattery) {
            root._chargingStateInitialized = true;
            root._lastChargingState = root.isCharging;
        }
    }
}
