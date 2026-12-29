pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.DDash

QtObject {
    id: root

    property var track: null
    property var player: null
    property bool playing: false
    property bool stopped: false
    property real rate: 1
    property bool settling: false
    property string url: ""
    property string embeddedText: ""
    property var backend: DMSService
    property bool enabled: false

    readonly property bool available: DMSService.capabilities.includes("lyrics")
    readonly property bool canSeekLines: synced && (player?.canSeek ?? false) && duration > 0
    readonly property string fileUrl: url.startsWith("file://") ? url : ""
    readonly property string trackKey: track ? JSON.stringify([track.key, track.title, track.artist, track.album, fileUrl, MediaOptions.enabledLyricsProviders]) : ""
    readonly property int duration: Math.round(track?.length ?? 0)
    readonly property real position: player?.position ?? 0
    readonly property string busName: player?.dbusName ?? ""

    property var lines: []
    property var plainLines: []
    property bool synced: false
    property string source: ""
    property string attributionName: ""
    property string attributionUrl: ""
    property string attributionText: ""
    property string attributionContributor: ""
    property string attributionContributorUrl: ""
    property int activeIndex: -1
    // Moves to the next line a little before it starts, so the line is centred when it is sung.
    property int followIndex: -1
    // Set while a seek or a position correction moves the clock, so views can tell a jump from playback.
    property bool jumping: false
    property int wordRevision: 0
    property real sampleTime: 0
    property var cueTimes: []
    property string state: "idle"
    readonly property bool found: state === "ready" || state === "instrumental"
    readonly property bool pending: state === "loading" || (state === "idle" && enabled && requestDelay.running)
    property string requestedKey: ""
    property string requestedSong: ""
    property string shownSong: ""
    property string shownResult: ""
    property bool refreshPending: false
    property int requestedDuration: 0
    property var requestedQuery: null
    property var requestId: null
    property bool listingChoices: false
    // null until the sources have answered
    property var choices: null
    property string chosen: ""
    property string choicesKey: ""
    property var choicesRequest: null
    property int choicesSerial: 0
    readonly property bool staleDuration: duration !== requestedDuration && state !== "ready" && state !== "instrumental"
    property int serial: 0
    property real anchorPosition: 0
    property real anchorWall: 0
    property bool anchorPlaying: false
    property real anchorRate: 1
    property real positionWall: 0
    property var probe: null
    property bool positionTrusted: true
    property bool clockStalled: false
    property bool probeStall: false
    // A jump back to the start can be a track change whose metadata has not arrived, so the old
    // lines stay unlit until it does or the grace runs out. A jump right after the metadata is the
    // same change seen the other way round.
    property real restartHoldUntil: 0
    property real trackChangedWall: 0
    property string clockBus: ""
    property var memo: null

    // [patch lokal] Lirik non-Latin (Jepang, Korea, Tionghoa, Rusia) diubah
    // ke huruf Latin sebelum ditampilkan. Timing baris/kata tidak berubah;
    // hanya teksnya diganti. Satu panggilan helper per lagu, hasilnya
    // di-cache oleh helper itu sendiri.
    property var romanPlan: null
    property int romanToken: 0
    property bool romanPending: false
    property int contentRevision: 0

    // [patch lokal] Auto-sync offset, tempo scale & piecewise anchors lirik via whisper.cpp DTW.
    property real syncOffset: 0
    property real syncScale: 1.0
    property var syncAnchors: []
    readonly property bool syncing: autoSyncer.running
    readonly property string syncStatusLabel: {
        if (syncAnchors && syncAnchors.length >= 2)
            return syncAnchors.length + " pts";
        if (Math.abs(syncOffset) >= 0.01)
            return (syncOffset > 0 ? "+" : "") + syncOffset.toFixed(2) + "s";
        return "Default";
    }
    property int syncToken: 0
    property var syncJob: null
    property bool syncPending: false
    property string syncPendingMode: ""
    property string syncDoneKey: ""
    property var rawSyncLines: []

    // [patch lokal] Metadata YouTube sering kotor (【...】, "／ Artis", "cover by ..."),
    // atau diterjemahkan ke bahasa Inggris/Romaji (mis. "Through the World" / "Tsukuyomi"
    // untuk "世界の歩き方" / "月詠み"). Kalau hasil awal tidak memberi lirik synced,
    // coba dulu nama artis dari judul, lalu tanya helper resolusi alias lintas bahasa.
    property string alternateArtist: ""
    property bool alternateTried: false
    property bool alternateSoft: false
    property var alternateQuery: null
    property bool resolveTried: false
    property bool resolveSoft: false
    property bool resolvePending: false
    property int resolveToken: 0
    property var resolveJob: null
    property string resolveFallbackState: "none"
    property var resolveCandidates: []
    property string resolvePlain: ""
    property var resolveQuery: null
    readonly property var nonLatinPattern: /[\u3040-\u30ff\u31f0-\u31ff\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\uac00-\ud7af\u1100-\u11ff\u3130-\u318f\u0400-\u04ff]/

    property Process resolver: Process {
        id: resolver
        running: false
        command: []
        onRunningChanged: {
            if (!running && root.resolvePending) {
                root.resolvePending = false;
                root.requestResolve();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.applyResolved(text);
                if (root.resolvePending) {
                    Qt.callLater(() => {
                        if (!resolver.running && root.resolvePending) {
                            root.resolvePending = false;
                            root.requestResolve();
                        }
                    });
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "")
                    console.warn("[Lyrics] resolve:", text.trim());
            }
        }
    }

    property Process romanizer: Process {
        id: romanizer
        running: false
        command: []
        onRunningChanged: {
            if (!running && root.romanPending) {
                root.romanPending = false;
                root.romanizeContent();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.applyRomanized(text);
                if (root.romanPending) {
                    Qt.callLater(() => {
                        if (!romanizer.running && root.romanPending) {
                            root.romanPending = false;
                            root.romanizeContent();
                        }
                    });
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "")
                    console.warn("[Lyrics] romanize:", text.trim());
            }
        }
    }

    property Process autoSyncer: Process {
        id: autoSyncer
        running: false
        command: []
        onRunningChanged: {
            if (!running && root.syncPending) {
                const pm = root.syncPendingMode;
                root.syncPending = false;
                root.syncPendingMode = "";
                root.requestAutoSync(pm);
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.applyAutoSync(text);
                if (root.syncPending) {
                    Qt.callLater(() => {
                        if (!autoSyncer.running && root.syncPending) {
                            const pm = root.syncPendingMode;
                            root.syncPending = false;
                            root.syncPendingMode = "";
                            root.requestAutoSync(pm);
                        }
                    });
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "")
                    console.warn("[Lyrics] autosync:", text.trim());
            }
        }
    }

    function detectLyricsLang(list) {
        let sample = "";
        for (let i = 0; i < Math.min(list.length, 6); i++)
            sample += (list[i]?.x || "") + " ";
        if (/[\u3040-\u30ff]/.test(sample))
            return "ja";
        if (/[\uac00-\ud7af]/.test(sample))
            return "ko";
        if (/[\u0400-\u04ff]/.test(sample))
            return "ru";
        if (/[\u3400-\u9fff]/.test(sample))
            return "zh";
        return "";
    }

    function forceAutoSync(mode) {
        if (!enabled || !synced || rawSyncLines.length === 0)
            return;
        let normMode = "quick";
        if (mode === true || mode === "full")
            normMode = "full";
        else if (mode === "quick" || mode === false)
            normMode = "quick";
        syncDoneKey = "";
        requestAutoSync(normMode);
    }

    function saveManualSync(off, sc, anchors) {
        const srcUrl = fileUrl || url || "";
        if (srcUrl === "")
            return;
        syncDoneKey = srcUrl + "|" + contentRevision;
        const payload = {
            "key": trackKey,
            "url": url || "",
            "fileUrl": fileUrl || "",
            "mode": "save",
            "offset": off,
            "scale": sc,
            "anchors": anchors || []
        };
        if (autoSyncer.running) {
            syncPending = true;
            syncPendingMode = "save";
            return;
        }
        syncToken++;
        syncJob = {
            token: syncToken,
            serial: serial,
            revision: contentRevision
        };
        autoSyncer.command = [Quickshell.env("HOME") + "/.local/bin/aorus/aorus-dms-lyrics-autosync", JSON.stringify(payload)];
        autoSyncer.running = true;
    }

    function nudgeSyncOffset(delta) {
        if (!enabled || !synced || !Number.isFinite(delta))
            return;
        if (syncAnchors && syncAnchors.length >= 2) {
            const shifted = syncAnchors.map(pair => [pair[0], Math.round((pair[1] + delta) * 100) / 100]);
            syncAnchors = shifted;
            syncOffset = Math.max(-45, Math.min(45, Math.round((syncOffset + delta) * 20) / 20));
            jump();
            saveManualSync(syncOffset, syncScale, shifted);
            return;
        }
        const nextOff = Math.max(-45, Math.min(45, Math.round((syncOffset + delta) * 20) / 20));
        syncOffset = nextOff;
        jump();
        saveManualSync(nextOff, syncScale, []);
    }

    function resetSync() {
        if (!enabled || !synced)
            return;
        syncOffset = 0;
        syncScale = 1.0;
        syncAnchors = [];
        jump();
        saveManualSync(0, 1.0, []);
    }

    function requestAutoSync(mode) {
        const reqMode = typeof mode === "string" ? mode : "";
        if (reqMode === "save") {
            saveManualSync(syncOffset, syncScale, syncAnchors);
            return;
        }
        const doForce = reqMode === "quick" || reqMode === "full";
        if (!enabled || !synced || rawSyncLines.length === 0)
            return;
        const srcUrl = fileUrl || url || "";
        if (srcUrl === "")
            return;
        const key = srcUrl + "|" + contentRevision;
        if (!doForce && syncDoneKey === key)
            return;
        if (autoSyncer.running) {
            syncPending = true;
            syncPendingMode = reqMode || syncPendingMode;
            return;
        }
        syncDoneKey = key;
        syncToken++;
        syncJob = {
            token: syncToken,
            serial: serial,
            revision: contentRevision
        };
        const lrcEnd = rawSyncLines.length > 0 ? Number(rawSyncLines[rawSyncLines.length - 1].e || rawSyncLines[rawSyncLines.length - 1].t || 0) : 0;
        let midLines = [];
        if (rawSyncLines.length >= 16) {
            const midIdx = Math.floor(rawSyncLines.length * 0.52);
            midLines = rawSyncLines.slice(midIdx, midIdx + 12);
        }
        const payload = {
            "key": trackKey,
            "url": url || "",
            "fileUrl": fileUrl || "",
            "lang": detectLyricsLang(rawSyncLines),
            "duration": Number(duration) || 0,
            "lrcEnd": lrcEnd,
            "lines": rawSyncLines.slice(0, 10),
            "midLines": midLines,
            "allLines": rawSyncLines,
            "mode": reqMode
        };
        autoSyncer.command = [Quickshell.env("HOME") + "/.local/bin/aorus/aorus-dms-lyrics-autosync", JSON.stringify(payload)];
        autoSyncer.running = true;
    }

    function applyAutoSync(raw) {
        const job = syncJob;
        syncJob = null;
        if (!job || job.token !== syncToken || job.serial !== serial || job.revision !== contentRevision || !synced)
            return;
        let data = null;
        try {
            data = JSON.parse(raw);
        } catch (e) {
            return;
        }
        const off = Number(data?.offset);
        const sc = data?.scale !== undefined ? Number(data.scale) : 1.0;
        const rawAnchors = Array.isArray(data?.anchors) ? data.anchors : [];
        const validAnchors = [];
        for (let i = 0; i < rawAnchors.length; i++) {
            const pair = rawAnchors[i];
            if (!Array.isArray(pair) || pair.length < 2)
                continue;
            const a = Number(pair[0]);
            const l = Number(pair[1]);
            if (!Number.isFinite(a) || !Number.isFinite(l))
                continue;
            if (validAnchors.length > 0 && (a <= validAnchors[validAnchors.length - 1][0] || l <= validAnchors[validAnchors.length - 1][1]))
                continue;
            validAnchors.push([a, l]);
        }
        if (!Number.isFinite(off) || Math.abs(off) > 45)
            return;
        if (!Number.isFinite(sc) || sc < 0.75 || sc > 1.30)
            return;
        const anchorsChanged = JSON.stringify(validAnchors) !== JSON.stringify(syncAnchors);
        if (Math.abs(off - syncOffset) >= 0.01 || Math.abs(sc - syncScale) >= 0.002 || anchorsChanged) {
            syncOffset = off;
            syncScale = sc;
            syncAnchors = validAnchors;
            console.info("[Lyrics] autosync offset:", off, "scale:", sc, "anchors:", validAnchors.length, "conf:", data?.confidence ?? 0, "cached:", !!data?.cached);
            jump();
        }
    }

    function needsLatin(text) {
        return typeof text === "string" && nonLatinPattern.test(text);
    }

    function romanizeContent() {
        if (state !== "ready")
            return;
        if (romanizer.running) {
            // Lagu berganti saat helper masih jalan: ulangi setelah selesai.
            romanPending = true;
            return;
        }
        const plan = [];
        const texts = [];
        let sample = "";
        let i;
        let p;
        let w;
        for (i = 0; i < lines.length; i++) {
            const line = lines[i];
            for (p = 0; p < line.parts.length; p++) {
                const part = line.parts[p];
                sample += part.x + " ";
                if (needsLatin(part.x)) {
                    plan.push({
                        k: "part",
                        i: i,
                        p: p,
                        w: -1
                    });
                    texts.push(part.x);
                }
                for (w = 0; w < part.w.length; w++) {
                    const word = part.w[w];
                    if (needsLatin(word.x)) {
                        plan.push({
                            k: "word",
                            i: i,
                            p: p,
                            w: w
                        });
                        texts.push(word.x);
                    }
                }
            }
        }
        for (i = 0; i < plainLines.length; i++) {
            sample += plainLines[i] + " ";
            if (needsLatin(plainLines[i])) {
                plan.push({
                    k: "plain",
                    i: i,
                    p: -1,
                    w: -1
                });
                texts.push(plainLines[i]);
            }
        }
        if (texts.length === 0)
            return;
        romanToken++;
        romanPlan = {
            token: romanToken,
            serial: serial,
            revision: contentRevision,
            items: plan
        };
        // Bahasa lagu menentukan cara romanisasi per kata: kata kanji-saja
        // (mis. "気") harus dibaca Jepang, bukan pinyin Tionghoa ("qi").
        let lang = "";
        if (/[\u3040-\u30ff]/.test(sample)) {
            lang = "ja";
        } else if (/[\uac00-\ud7af]/.test(sample)) {
            lang = "ko";
        } else if (/[\u0400-\u04ff]/.test(sample)) {
            lang = "ru";
        } else if (/[\u3400-\u9fff]/.test(sample)) {
            lang = "zh";
        }
        romanizer.command = [Quickshell.env("HOME") + "/.local/bin/aorus/aorus-dms-lyrics-romanize", JSON.stringify({
            "lang": lang,
            "texts": texts
        })];
        romanizer.running = true;
    }

    function applyRomanized(raw) {
        const job = romanPlan;
        romanPlan = null;
        if (!job || job.token !== romanToken || job.serial !== serial)
            return;
        if (job.revision !== contentRevision || state !== "ready") {
            // Lirik berganti saat helper masih menghitung (mis. fallback artis
            // menghasilkan versi synced): ulangi untuk konten yang sekarang.
            if (state === "ready")
                Qt.callLater(() => root.romanizeContent());
            return;
        }
        let latin = null;
        try {
            latin = JSON.parse(raw).latin;
        } catch (e) {
            return;
        }
        if (!Array.isArray(latin) || latin.length !== job.items.length)
            return;

        const next = [];
        let i;
        let p;
        let w;
        for (i = 0; i < lines.length; i++) {
            const line = lines[i];
            const parts = [];
            for (p = 0; p < line.parts.length; p++) {
                const part = line.parts[p];
                const words = [];
                for (w = 0; w < part.w.length; w++)
                    words.push({
                        t: part.w[w].t,
                        e: part.w[w].e,
                        x: part.w[w].x
                    });
                parts.push({
                    t: part.t,
                    e: part.e,
                    x: part.x,
                    voice: part.voice,
                    voiceIndex: part.voiceIndex,
                    chorus: part.chorus,
                    side: part.side,
                    voiceName: part.voiceName,
                    background: part.background,
                    group: part.group,
                    w: words
                });
            }
            next.push({
                t: line.t,
                e: line.e,
                x: line.x,
                move: line.move,
                parts: parts
            });
        }
        const plain = plainLines.slice();
        const romanizedParts = ({});
        for (i = 0; i < job.items.length; i++) {
            const item = job.items[i];
            const value = latin[i];
            if (typeof value !== "string" || value === "")
                continue;
            if (item.k === "part") {
                next[item.i].parts[item.p].x = value;
                romanizedParts[item.i + "_" + item.p] = true;
            } else if (item.k === "plain") {
                plain[item.i] = value;
            }
        }
        // Teks per kata harus berasal dari baris yang sudah diromankan, bukan
        // hasil romanisasi kata itu sendiri (kanji tunggal bisa terbaca lain).
        // Bagi teks baris secara proporsional ke panjang kata aslinya, jadi
        // gabungan kata = teks baris yang sama dengan yang tampil di panel.
        for (i = 0; i < next.length; i++) {
            const line = next[i];
            for (p = 0; p < line.parts.length; p++) {
                if (!romanizedParts[i + "_" + p])
                    continue;
                const part = line.parts[p];
                const words = part.w;
                if (words.length === 0)
                    continue;
                const text = part.x;
                let total = 0;
                for (w = 0; w < words.length; w++)
                    total += Math.max(1, words[w].x.length);
                if (total <= 0)
                    continue;
                let start = 0;
                let cumulative = 0;
                for (w = 0; w < words.length; w++) {
                    cumulative += Math.max(1, words[w].x.length);
                    const end = w === words.length - 1 ? text.length : Math.round(text.length * cumulative / total);
                    words[w].x = text.slice(start, Math.max(start, end));
                    start = Math.max(start, end);
                }
            }
        }
        for (i = 0; i < next.length; i++)
            next[i].x = next[i].parts.map(part => part.x).join("\n");
        lines = next;
        plainLines = plain;
        if (next.length > 0 && next[0].parts.length > 0)
            console.info("[Lyrics] applied:", next[0].parts[0].x, "| word:", (next[0].parts[0].w[0] || {}).x || "-");
        wordRevision++;
    }

    onTrackKeyChanged: {
        cancel();
        restartHoldUntil = 0;
        trackChangedWall = Date.now();
        refreshPending = holdsSong();
        if (!refreshPending)
            restart();
        requestedKey = "";
        if (listingChoices)
            loadChoices();
        if (enabled)
            resume();
    }
    onEnabledChanged: {
        if (!enabled) {
            cancel();
            stopClock();
            if (state === "loading") {
                requestedKey = "";
                state = "idle";
            }
            remember();
            return;
        }
        resume();
    }
    onStaleDurationChanged: {
        if (!enabled || !staleDuration)
            return;
        requestDelay.restart();
    }
    onEmbeddedTextChanged: {
        if (enabled && (state === "none" || state === "error"))
            useEmbeddedText(state);
    }
    onUrlChanged: {
        if (enabled && synced && (url || "") !== "")
            requestAutoSync();
        // Firefox/Zen MPRIS sering mengirim xesam:url lagu baru sedikit lebih lambat
        // setelah xesam:title berubah. Jika lirik belum synced, coba resolusi ulang.
        if (!enabled || synced || fileUrl !== "")
            return;
        const nextUrl = url || "";
        if (nextUrl === "" || nextUrl === (resolveQuery?.url ?? ""))
            return;
        if (resolveQuery) {
            resolveQuery = Object.assign({}, resolveQuery, {
                "url": nextUrl
            });
            if (resolveTried && !resolver.running && !resolveSoft && !alternateSoft) {
                resolveTried = false;
                requestResolve();
            }
        }
    }
    onPositionChanged: {
        if (MprisController.refreshingPosition || flooredEcho())
            return;
        scheduleAnchor();
    }
    onRateChanged: updatePlaybackClock()
    onPlayingChanged: {
        probe = null;
        updatePlaybackClock();
    }
    Component.onDestruction: {
        cancel();
        stopClock();
        remember();
    }

    function cancel() {
        serial++;
        resolveToken++;
        resolveJob = null;
        resolvePending = false;
        syncToken++;
        syncJob = null;
        syncPending = false;
        if (requestId !== null)
            backend.cancelRequest(requestId);
        requestId = null;
        requestDelay.stop();
    }

    function stopClock() {
        tick.stop();
        anchorUpdate.stop();
    }

    function resume() {
        recall();
        if (requestedKey !== trackKey || staleDuration || state === "idle" || state === "error") {
            requestDelay.restart();
            return;
        }
        reanchor();
    }

    function remember() {
        if (requestedKey === "" || (state !== "ready" && state !== "instrumental" && state !== "none"))
            return;
        memo = {
            requestedKey,
            requestedDuration,
            requestedQuery,
            requestedSong,
            lines,
            plainLines,
            synced,
            cueTimes,
            source,
            attributionName,
            attributionUrl,
            attributionText,
            attributionContributor,
            attributionContributorUrl,
            shownSong,
            shownResult,
            state
        };
    }

    function recall() {
        const last = memo;
        if (!last || last.requestedKey !== trackKey || requestedKey === trackKey)
            return;
        refreshPending = false;
        clearContent();
        for (const name in last)
            root[name] = last[name];
        if (state === "ready")
            romanizeContent();
    }

    function songTitle() {
        return (track?.title ?? "").trim().toLowerCase();
    }

    function holdsSong() {
        const title = songTitle();
        return (state === "ready" || state === "instrumental") && title !== "" && title === shownSong;
    }

    function clear() {
        clearContent();
        state = "idle";
    }

    function restart() {
        const switched = clockBus !== "" && clockBus === busName;
        clockBus = busName;
        clear();
        positionTrusted = !switched;
        if (!switched)
            return;
        anchorPosition = 0;
        anchorWall = Date.now();
        anchorPlaying = playing;
        anchorRate = rate;
    }

    function clearContent() {
        stopClock();
        contentRevision++;
        alternateArtist = "";
        alternateTried = false;
        alternateSoft = false;
        alternateQuery = null;
        resolveTried = false;
        resolveSoft = false;
        resolveJob = null;
        resolveFallbackState = "none";
        resolveCandidates = [];
        resolvePlain = "";
        resolveQuery = null;
        lines = [];
        plainLines = [];
        synced = false;
        source = "";
        attributionName = "";
        attributionUrl = "";
        attributionText = "";
        attributionContributor = "";
        attributionContributorUrl = "";
        activeIndex = -1;
        followIndex = -1;
        cueTimes = [];
        probe = null;
        clockStalled = false;
        probeStall = false;
        wordRevision++;
        shownSong = "";
        shownResult = "";
        syncOffset = 0;
        syncScale = 1.0;
        syncAnchors = [];
        syncDoneKey = "";
        rawSyncLines = [];
        syncJob = null;
    }

    function titleParts(text) {
        // "Judul - Artis" saja; "- Live", "- Part 2" dan sejenisnya bukan artis.
        const match = (text || "").match(/^(.+?)\s+[-–—]\s+(.+)$/);
        if (!match)
            return null;
        const right = match[2].trim();
        if (right.length > 40 || /^(?:\d|part\b|chapter\b|episode\b|vol\.?\b)/i.test(right))
            return null;
        if (/remix|live|acoustic|version|ver\.|edit|instrumental|karaoke|cover|\bmv\b|\bpv\b|official|lyrics?/i.test(right))
            return null;
        return {
            title: match[1].trim(),
            artist: right
        };
    }

    function stripLyricTag(text) {
        return (text || "")
            .replace(/\s*[\[(（【][^\]）)】]*(?:lyrics?|mv|pv|official|video|audio|hd|4k)[^\]）)】]*[\]）)】]\s*$/i, "")
            .replace(/\s*(?:\+\s*)?(?:with\s+)?lyrics?\s*$/i, "")
            .trim();
    }

    function extractBracketedMv(text, artist) {
        // Pola MV Jepang: Artis「Judul」Music Video / Artis『Judul』... atau 「Judul」MV
        const m = (text || "").match(/^(.*?)\s*[『「]([^』」]+)[』」](.*)$/);
        if (!m)
            return null;
        const prefix = m[1].trim();
        const quoted = m[2].trim();
        const suffix = m[3].trim();
        if (!quoted)
            return null;
        const normArtist = cleanArtist(artist || "").toLowerCase();
        const prefixMatchesArtist = normArtist !== "" && prefix.toLowerCase() === normArtist;
        const hasVideoTail = /(?:music\s*video|\bmv\b|\bpv\b|official|lyric|audio|full|short|ver\.?|アニメ|映画|主題歌|オープニング|エンディング|\bop\b|\bed\b)/i.test(suffix);
        if (!prefixMatchesArtist && !hasVideoTail)
            return null;
        return {
            title: quoted,
            artist: prefix
        };
    }

    function cleanTitle(value, artist) {
        let text = stripLyricTag((value || "").trim());
        // Dekorasi pembuka: 【オリジナルPV】, [MV], (Official), ...
        text = text.replace(/^[【\[（(][^】\]）)]*[】\]）)]\s*/, "");
        const mv = extractBracketedMv(text, artist);
        if (mv)
            return stripLyricTag(mv.title) || mv.title;
        // "Judul ／ Artis" / "Judul / Artis (cover)" -> judul saja.
        const wide = text.split(/\s*／\s*/);
        if (wide.length > 1 && wide[0].trim() !== "") {
            text = wide[0];
        } else {
            const narrow = text.split(/\s+\/\s+/);
            if (narrow.length > 1 && narrow[0].trim() !== "" && /cover|by\b|feat|official|ver\.?/i.test(narrow[1]))
                text = narrow[0];
        }
        const dash = titleParts(text);
        if (dash)
            text = dash.title;
        text = text.replace(/\s*[-–—]\s*(?:cover(?:ed)?|ver\.?|version|remix|live|official)[^]*$/i, "");
        text = text.replace(/\s*\((?:cover(?:ed)?|ver\.?|version|remix|live|official)[^)]*\)\s*$/i, "");
        return stripLyricTag(text) || (value || "").trim();
    }

    function cleanArtist(value) {
        return (value || "").trim()
            .replace(/\s*-\s*topic$/i, "")
            .replace(/\s*vevo$/i, "")
            .trim();
    }

    function titleArtist(value, current) {
        const text = (value || "").trim();
        let candidate = "";
        const mv = extractBracketedMv(text.replace(/^[【\[（(][^】\]）)]*[】\]）)]\s*/, ""), current);
        if (mv && mv.artist)
            candidate = mv.artist;
        const wide = text.split(/\s*／\s*/);
        if (!candidate && wide.length > 1)
            candidate = wide.slice(1).join(" ／ ");
        if (!candidate) {
            const narrow = text.split(/\s+\/\s+/);
            if (narrow.length > 1)
                candidate = narrow.slice(1).join(" / ");
        }
        if (!candidate) {
            const dash = titleParts(stripLyricTag(text));
            if (dash)
                candidate = dash.artist;
        }
        if (!candidate) {
            const by = text.match(/(?:original\s+by|covered\s+by|cover\s+by|by)\s+([^()（）\[\]【】]+)/i);
            if (by)
                candidate = by[1];
        }
        candidate = stripLyricTag(candidate)
            .replace(/[（(][^）)]*[）)]/g, " ")
            .replace(/\b(?:cover(?:ed)?|ver\.?|version)\b.*$/i, " ")
            .replace(/\b(?:by|feat\.?)\b.*$/i, " ")
            .replace(/^[-–—\s]+|[-–—\s]+$/g, "")
            .trim();
        if (!candidate || candidate.toLowerCase() === (current || "").toLowerCase())
            return "";
        return candidate;
    }

    function maybeFallback(networkQuery, fallbackState) {
        // Hanya dari respons jaringan (bukan tahap lokal) dan hanya kalau
        // belum ada lirik synced.
        if (networkQuery !== null || synced)
            return false;
        resolveFallbackState = fallbackState;
        if (!alternateTried && alternateArtist !== "") {
            requestAlternate();
            return true;
        }
        if (!resolveTried && resolveQuery) {
            requestResolve();
            return true;
        }
        if (resolveCandidates.length > 0) {
            tryNextCandidate();
            return true;
        }
        if (state !== "ready" && resolvePlain.trim() !== "") {
            applyFallbackPlain();
            return true;
        }
        return false;
    }

    function requestAlternate() {
        if (!alternateQuery || alternateTried || alternateArtist === "")
            return;
        alternateTried = true;
        alternateSoft = true;
        const query = Object.assign({}, alternateQuery);
        query.artist = alternateArtist;
        lookup(query, true, false);
    }

    function requestResolve() {
        if (!resolveQuery || resolveTried)
            return;
        if (resolver.running) {
            resolvePending = true;
            return;
        }
        resolveTried = true;
        resolveToken++;
        const payload = {
            "title": resolveQuery.title,
            "artist": resolveQuery.artist,
            "album": resolveQuery.album,
            "duration": resolveQuery.duration,
            "url": resolveQuery.url || "",
            "needPlain": state !== "ready"
        };
        resolveJob = {
            token: resolveToken,
            serial: serial
        };
        resolver.command = [Quickshell.env("HOME") + "/.local/bin/aorus/aorus-dms-lyrics-resolve", JSON.stringify(payload)];
        resolver.running = true;
    }

    function applyResolved(raw) {
        const job = resolveJob;
        resolveJob = null;
        if (!job || job.token !== resolveToken || job.serial !== serial || !enabled)
            return;
        let data = null;
        try {
            data = JSON.parse(raw);
        } catch (e) {
            data = null;
        }
        const candidates = Array.isArray(data?.candidates) ? data.candidates : [];
        const altLower = alternateArtist.trim().toLowerCase();
        resolveCandidates = candidates.filter(c => {
            const ct = (c?.title ?? "").trim();
            const ca = (c?.artist ?? "").trim();
            if (!ct || !ca)
                return false;
            if (altLower !== "" && ca.toLowerCase() === altLower && ct.toLowerCase() === (resolveQuery?.title ?? "").toLowerCase())
                return false;
            return true;
        });
        resolvePlain = typeof data?.plain === "string" ? data.plain : "";
        if (resolveCandidates.length > 0) {
            tryNextCandidate();
            return;
        }
        finishFallback();
    }

    function tryNextCandidate() {
        if (!enabled || !resolveQuery)
            return;
        if (synced) {
            resolveCandidates = [];
            return;
        }
        if (resolveCandidates.length === 0) {
            finishFallback();
            return;
        }
        const next = resolveCandidates[0];
        resolveCandidates = resolveCandidates.slice(1);
        resolveSoft = true;
        const query = {
            "title": next.title,
            "artist": next.artist,
            "album": next.album || resolveQuery.album || "",
            "duration": resolveQuery.duration,
            "fileUrl": "",
            "providers": resolveQuery.providers
        };
        lookup(query, true, false);
    }

    function applyFallbackPlain() {
        contentRevision++;
        lines = [];
        synced = false;
        plainLines = resolvePlain.trim().split("\n");
        attributionName = "YouTube Music";
        attributionUrl = "https://music.youtube.com";
        attributionText = "";
        shownSong = requestedSong;
        shownResult = JSON.stringify([false, [], ({}), resolvePlain, { "name": attributionName, "url": attributionUrl }]);
        state = "ready";
        romanizeContent();
    }

    function finishFallback() {
        if (state === "ready")
            return;
        if (resolvePlain.trim() !== "") {
            applyFallbackPlain();
            return;
        }
        useEmbeddedText(resolveFallbackState || "none");
    }

    function request() {
        cancel();
        if (!enabled)
            return;
        const refreshing = refreshPending && holdsSong();
        if (settling) {
            if (!refreshing)
                state = "loading";
            requestDelay.restart();
            return;
        }
        refreshPending = false;
        if (!refreshing)
            clear();
        const snapshot = track;
        const searchable = !!snapshot && ((!!snapshot.title && !!snapshot.artist) || fileUrl !== "");
        requestedDuration = duration;
        requestedSong = songTitle();
        const metaless = !fileUrl;
        requestedQuery = searchable ? {
            "title": cleanTitle(snapshot.title || "", snapshot.artist || ""),
            "artist": cleanArtist(snapshot.artist || ""),
            "album": snapshot.album || "",
            "duration": requestedDuration,
            "fileUrl": fileUrl,
            "providers": MediaOptions.enabledLyricsProviders
        } : null;
        requestedKey = trackKey;
        if (listingChoices && choicesKey !== requestedKey)
            loadChoices();
        if (!requestedQuery) {
            if (!refreshing)
                useEmbeddedText("none");
            return;
        }
        if (!refreshing)
            state = "loading";
        alternateArtist = metaless ? titleArtist(snapshot.title || "", requestedQuery.artist) : "";
        alternateTried = false;
        alternateSoft = false;
        alternateQuery = requestedQuery;
        resolveTried = false;
        resolveSoft = false;
        resolveFallbackState = "none";
        resolveCandidates = [];
        resolvePlain = "";
        resolveQuery = Object.assign({
            "url": url || ""
        }, requestedQuery);
        lookup(requestedQuery, false, refreshing);
    }

    function listChoices() {
        if (listingChoices)
            return;
        listingChoices = true;
        loadChoices();
    }

    function dropChoices() {
        if (!listingChoices)
            return;
        listingChoices = false;
        loadChoices();
    }

    function loadChoices() {
        choicesSerial++;
        if (choicesRequest !== null)
            backend.cancelRequest(choicesRequest);
        choicesRequest = null;
        choices = null;
        chosen = "";
        choicesKey = requestedKey;
        if (!listingChoices || requestedKey === "")
            return;
        askChoices(false);
    }

    function askChoices(allowNetwork) {
        const token = choicesSerial;
        const params = Object.assign({
            "allowNetwork": allowNetwork
        }, requestedQuery);
        choicesRequest = backend.sendRequest("lyrics.choices", params, response => root.receiveChoices(token, response, allowNetwork), DashMetrics.mediaLyricsRequestTimeout) ?? null;
    }

    // The cached sources answer at once, then every enabled provider is asked.
    function receiveChoices(token, response, complete) {
        if (token !== choicesSerial)
            return;
        choicesRequest = null;
        if (!complete)
            askChoices(true);
        const result = response.error ? null : response.result;
        const listed = result?.choices ?? [];
        if (!complete && listed.length === 0)
            return;
        if (!result && choices)
            return;
        if (!choices)
            chosen = result?.chosen ?? "";
        if (JSON.stringify(listed) !== JSON.stringify(choices))
            choices = listed;
    }

    function choose(source) {
        const key = requestedKey;
        const params = Object.assign({
            "source": source
        }, requestedQuery);
        chosen = source;
        backend.sendRequest("lyrics.choose", params, response => root.applyChoice(key, response), DashMetrics.mediaLyricsRequestTimeout);
    }

    function applyChoice(key, response) {
        if (response.error || key !== requestedKey)
            return;
        memo = null;
        if (!enabled) {
            requestedKey = "";
            return;
        }
        refreshPending = true;
        request();
    }

    function lookup(query, allowNetwork, refreshing) {
        const token = serial;
        const networkQuery = !allowNetwork && query.providers.length > 0 ? query : null;
        const params = Object.assign({
            "allowNetwork": allowNetwork
        }, query);
        requestId = backend.sendRequest("lyrics.get", params, response => root.receive(token, response, refreshing, networkQuery), DashMetrics.mediaLyricsRequestTimeout) ?? null;
    }

    function receive(token, response, refreshing, networkQuery) {
        if (token !== serial || !enabled)
            return;
        requestId = null;
        const result = response.error ? null : response.result;
        const found = !!result?.found && (result.instrumental || (result.synced ?? []).length > 0 || (result.plain ?? "").trim() !== "");
        if (alternateSoft) {
            alternateSoft = false;
            // Percobaan kedua hanya dipakai kalau benar-benar dapat versi synced;
            // kalau miss/plain lagi, lanjut ke resolusi alias lintas bahasa.
            if (!found || (result.synced ?? []).length === 0) {
                if (!maybeFallback(null, resolveFallbackState))
                    finishFallback();
                return;
            }
        }
        if (resolveSoft) {
            resolveSoft = false;
            const hasSynced = found && (result.synced ?? []).length > 0;
            const hasPlain = found && (result.plain ?? "").trim() !== "";
            if (!found || (!hasSynced && (state === "ready" || !hasPlain))) {
                tryNextCandidate();
                return;
            }
            if (hasSynced)
                resolveCandidates = [];
        }
        // Jangan turunkan lirik yang sudah synced menjadi plain (mis. respons
        // provider lain yang datang belakangan).
        if (synced && found && (result.synced ?? []).length === 0
                && (result.plain ?? "").trim() !== "")
            return;
        if (networkQuery) {
            lookup(networkQuery, true, refreshing || found);
            if (!found)
                return;
        }
        if (refreshing && !found) {
            if (!maybeFallback(networkQuery, "none"))
                finishFallback();
            return;
        }
        const resultKey = found ? JSON.stringify([result.instrumental === true, result.synced ?? [], result.voices ?? {}, result.plain ?? "", result.attribution ?? {}]) : "";
        if (refreshing && resultKey === shownResult) {
            maybeFallback(networkQuery, "none");
            return;
        }
        if (response.error) {
            if (!maybeFallback(networkQuery, "error"))
                useEmbeddedText("error");
            return;
        }
        if (!result?.found) {
            if (!maybeFallback(networkQuery, "none"))
                useEmbeddedText("none");
            return;
        }
        shownSong = requestedSong;
        shownResult = resultKey;
        if (result.instrumental) {
            clearContent();
            source = result.source ?? "";
            state = "instrumental";
            return;
        }
        contentRevision++;
        lines = prepareLines(result.synced ?? [], result.voices ?? {});
        synced = lines.length > 0;
        rawSyncLines = synced ? lines.map(ln => ({
                    t: ln.t,
                    e: ln.e,
                    x: ln.x
                })) : [];
        plainLines = (result.plain ?? "").trim().split("\n");
        if (!synced && !plainLines.some(line => line.trim() !== "")) {
            if (!maybeFallback(networkQuery, "none"))
                useEmbeddedText("none");
            return;
        }
        source = result.source ?? "";
        attributionName = result.attribution?.name ?? "";
        attributionUrl = result.attribution?.url ?? "";
        attributionText = result.attribution?.text ?? "";
        attributionContributor = result.attribution?.contributor ?? "";
        attributionContributorUrl = result.attribution?.contributor_url ?? "";
        state = "ready";
        reanchor();
        if (synced)
            requestAutoSync();
        romanizeContent();
        if (!synced)
            maybeFallback(networkQuery, "none");
    }

    function prepareLines(source, voices) {
        const parts = source.filter(line => Number.isFinite(line.t) && line.t >= 0 && typeof line.x === "string").map(line => ({
                    t: line.t,
                    e: Number.isFinite(line.e) && line.e > line.t ? line.e : 0,
                    x: line.x,
                    w: wordsFor(line),
                    voice: typeof line.voice === "string" ? line.voice : "",
                    background: line.background === true,
                    group: Number.isInteger(line.group) && line.group > 0 ? line.group : 0
                })).sort((a, b) => a.t - b.t);
        const singers = [...new Set(parts.filter(part => part.voice && !part.background && voices[part.voice]?.type !== "group").map(part => part.voice))];
        // [patch lokal] Hitung kecepatan nyanyi median lagu ini (detik/karakter) dari
        // jarak antar baris normal, untuk mendeteksi baris LRC yang `e`-nya melar masuk ke jeda instrumental.
        const rates = [];
        let totalCjk = 0;
        let totalChars = 0;
        for (let i = 0; i < parts.length; i++) {
            const raw = (parts[i].x || "").replace(/\s+/g, " ").trim();
            if (raw.length < 4)
                continue;
            totalChars += raw.length;
            totalCjk += (raw.match(/[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]/g) || []).length;
            const endT = parts[i].e > parts[i].t ? parts[i].e : (i + 1 < parts.length ? parts[i + 1].t : 0);
            const dur = endT - parts[i].t;
            if (dur >= 0.8 && dur <= 10.0)
                rates.push(dur / raw.length);
        }
        rates.sort((a, b) => a - b);
        const isCjkSong = totalChars > 0 && totalCjk >= totalChars * 0.35;
        const rawRate = rates.length >= 3 ? rates[Math.floor(rates.length / 2)] : (isCjkSong ? 0.26 : 0.10);
        const secPerChar = isCjkSong
            ? Math.max(0.11, Math.min(0.42, rawRate))
            : Math.max(0.045, Math.min(0.16, rawRate));
        const nextStarts = new Map();
        const events = new Set();
        for (let i = parts.length - 1; i >= 0; i--) {
            const part = parts[i];
            const lane = part.voice + "\u0000" + part.background;
            const following = nextStarts.get(lane);
            const next = following?.t === part.t ? following.next : following?.t ?? Infinity;
            const cues = part.w.slice().sort((a, b) => a.t - b.t);
            const last = cues[cues.length - 1];
            if (part.e <= part.t) {
                const trackEnd = track?.length > part.t ? track.length : Infinity;
                part.e = last?.e > last?.t ? Math.max(...cues.map(word => word.e)) : next > part.t ? Math.min(next, trackEnd) : trackEnd;
            }
            if (last && part.e <= last.t)
                part.e = next > last.t ? next : Infinity;
            if (next > part.t)
                part.e = Math.min(part.e, next);
            // [patch lokal] LRC berbasis baris (tanpa timestamp per kata) sering meregangkan
            // `e` sampai baris berikutnya melintasi jeda instrumental/nafas. Potong `e` ke
            // estimasi durasi nyanyi berdasarkan tempo lagu ini (`secPerChar`) agar sweep karaoke
            // selesai tepat saat vokal habis dan tidak merayap selama instrumental.
            if (cues.length === 0 && Number.isFinite(part.e) && part.e > part.t) {
                const rawText = (part.x || "").replace(/\s+/g, " ").trim();
                const estDur = Math.max(2.2, Math.min(8.5, rawText.length * secPerChar + 0.75));
                if (part.e - part.t > estDur + 1.2)
                    part.e = part.t + estDur;
            }
            nextStarts.set(lane, {
                t: part.t,
                next
            });
            const voice = voices[part.voice];
            const singerIndex = singers.indexOf(part.voice);
            part.voiceIndex = Math.max(0, singerIndex);
            part.chorus = singers.length > 1 && singerIndex < 0 && voice?.type === "group";
            part.side = singers.length > 1 && singerIndex >= 0 ? (singerIndex % 2 === 0 ? -1 : 1) : 0;
            part.voiceName = typeof voice?.name === "string" ? voice.name : "";
            events.add(part.t);
            if (Number.isFinite(part.e))
                events.add(part.e);
            for (const word of cues)
                events.add(word.t);
        }
        const groups = new Map();
        for (const part of parts) {
            const key = part.group ? "group:" + part.group : "time:" + part.t;
            let group = groups.get(key);
            if (!group) {
                group = {
                    t: part.t,
                    e: part.e,
                    parts: [],
                    x: ""
                };
                groups.set(key, group);
            }
            group.t = Math.min(group.t, part.t);
            group.e = Math.max(group.e, part.e);
            group.parts.push(part);
        }
        const prepared = [...groups.values()].sort((a, b) => a.t - b.t);
        for (let i = 0; i < prepared.length; i++) {
            const group = prepared[i];
            group.parts.sort((a, b) => Number(a.background) - Number(b.background) || a.t - b.t);
            group.x = group.parts.map(part => part.x).join("\n");
            // A line moves into the centre over a share of the time since the line before it, so the
            // view paces itself to the song instead of a global animation speed.
            const since = i > 0 ? group.t - prepared[i - 1].t : Infinity;
            group.move = Math.min(DashMetrics.lyricsMoveMax, Math.max(DashMetrics.lyricsMoveMin, since * DashMetrics.lyricsMoveShare));
        }
        cueTimes = [...events].sort((a, b) => a - b).map(t => ({
                    t
                }));
        return prepared;
    }

    function wordsFor(line) {
        if (!Array.isArray(line.w) || !line.w.every(word => Number.isFinite(word.t) && word.t >= line.t && typeof word.x === "string"))
            return [];
        if (line.w.map(word => word.x).join("") !== line.x)
            return [];
        return line.w.map(word => ({
                    t: word.t,
                    e: Number.isFinite(word.e) && word.e > word.t ? word.e : word.t,
                    x: word.x
                }));
    }

    function useEmbeddedText(fallback) {
        if (!embeddedText.trim()) {
            state = fallback;
            return;
        }
        contentRevision++;
        plainLines = embeddedText.trim().split("\n");
        synced = false;
        shownSong = requestedSong;
        state = "ready";
        romanizeContent();
    }

    function mapAudioToLrc(pos) {
        const anchors = syncAnchors;
        if (!anchors || anchors.length < 2)
            return pos * syncScale + syncOffset;
        if (pos <= anchors[0][0])
            return anchors[0][1] + (pos - anchors[0][0]);
        const last = anchors.length - 1;
        if (pos >= anchors[last][0])
            return anchors[last][1] + (pos - anchors[last][0]);
        for (let i = 0; i < last; i++) {
            const a0 = anchors[i][0];
            const a1 = anchors[i + 1][0];
            if (pos <= a1) {
                const l0 = anchors[i][1];
                const l1 = anchors[i + 1][1];
                return l0 + (pos - a0) * (l1 - l0) / (a1 - a0);
            }
        }
        return pos * syncScale + syncOffset;
    }

    function mapLrcToAudio(lrcTime) {
        const anchors = syncAnchors;
        if (!anchors || anchors.length < 2)
            return (lrcTime - syncOffset) / (syncScale || 1.0);
        if (lrcTime <= anchors[0][1])
            return anchors[0][0] + (lrcTime - anchors[0][1]);
        const last = anchors.length - 1;
        if (lrcTime >= anchors[last][1])
            return anchors[last][0] + (lrcTime - anchors[last][1]);
        for (let i = 0; i < last; i++) {
            const l0 = anchors[i][1];
            const l1 = anchors[i + 1][1];
            if (lrcTime <= l1) {
                const a0 = anchors[i][0];
                const a1 = anchors[i + 1][0];
                return a0 + (lrcTime - l0) * (a1 - a0) / (l1 - l0);
            }
        }
        return (lrcTime - syncOffset) / (syncScale || 1.0);
    }

    function syncRateAt(pos) {
        const anchors = syncAnchors;
        if (!anchors || anchors.length < 2)
            return syncScale || 1.0;
        const last = anchors.length - 1;
        if (pos <= anchors[0][0] || pos >= anchors[last][0])
            return 1.0;
        for (let i = 0; i < last; i++) {
            const a0 = anchors[i][0];
            const a1 = anchors[i + 1][0];
            if (pos <= a1) {
                const s = (anchors[i + 1][1] - anchors[i][1]) / (a1 - a0);
                return s > 0.2 ? s : 1.0;
            }
        }
        return syncScale || 1.0;
    }

    function seekToTime(time) {
        if (!canSeekLines || !Number.isFinite(time))
            return false;
        const targetPos = mapLrcToAudio(time);
        player.position = Math.max(0.1, Math.min(targetPos, duration * 0.99));
        positionTrusted = true;
        clockStalled = false;
        probeStall = false;
        reanchor();
        return true;
    }

    function seekToLine(index) {
        return seekToTime(lines[index]?.t);
    }

    function currentTime() {
        if (!anchorPlaying || clockStalled)
            return anchorPosition;
        return anchorPosition + (Date.now() - anchorWall) * anchorRate / 1000;
    }

    // The time the views show: nothing while a restart may still turn out to be a track change.
    function shownTime() {
        return Date.now() < restartHoldUntil ? -1 : mapAudioToLrc(currentTime());
    }

    function noteRestart(observed) {
        if (observed >= DashMetrics.mediaLyricsTrackStartSlack || observed >= currentTime() - DashMetrics.mediaLyricsPositionTolerance)
            return;
        if (Date.now() - trackChangedWall < DashMetrics.mediaLyricsRestartHold)
            return;
        restartHoldUntil = Date.now() + DashMetrics.mediaLyricsRestartHold;
    }

    function updatePlaybackClock() {
        noteRestart(position);
        const predicted = currentTime();
        const sampled = position + (anchorPlaying ? (Date.now() - positionWall) * anchorRate / 1000 : 0);
        const pendingSeek = !stopped && anchorUpdate.running && Math.abs(sampled - predicted) >= DashMetrics.mediaLyricsPositionTolerance && reachable(sampled);
        anchorUpdate.stop();
        clockStalled = false;
        probeStall = false;
        anchorPosition = pendingSeek ? sampled : predicted;
        anchorWall = Date.now();
        anchorPlaying = playing;
        anchorRate = rate;
        if (pendingSeek)
            jump();
        else
            resync();
    }

    // Quickshell fetches Position only on track, state and seek events and extrapolates from there,
    // so a player whose Position lagged at that moment stays off until the next seek (#3650).
    function probePosition() {
        const token = serial;
        const name = busName;
        DMSService.dbusGetProperty("session", name, "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player", "Position", response => root.receivePosition(token, name, response));
    }

    function receivePosition(token, name, response) {
        if (token !== serial || name !== busName || !playing || response.error)
            return;
        const observed = Number(response.result?.value) / 1e6;
        if (!Number.isFinite(observed) || observed < 0)
            return;
        const wall = Date.now();
        const previous = probe;
        probe = {
            position: observed,
            wall
        };
        if (!previous)
            return;
        const elapsed = (wall - previous.wall) / 1000;
        const delta = observed - previous.position;
        const advanced = previous.position + elapsed * rate;
        // [patch lokal] Jika MPRIS Position berhenti maju walau status Playing (mis. buffering),
        // bekukan jam lirik di posisi terakhir dan pulihkan saat audio jalan lagi.
        if (elapsed >= 0.8 && Math.abs(delta) <= 0.15) {
            positionTrusted = true;
            probeStall = false;
            if (!clockStalled || Math.abs(observed - anchorPosition) >= DashMetrics.mediaLyricsPositionTolerance) {
                clockStalled = true;
                anchorPosition = observed;
                anchorWall = wall;
                anchorPlaying = playing;
                anchorRate = rate;
                jump();
            }
            return;
        }
        if (clockStalled && delta > 0.15) {
            clockStalled = false;
            probeStall = false;
            positionTrusted = true;
            noteRestart(observed);
            anchorPosition = observed;
            anchorWall = wall;
            anchorPlaying = playing;
            anchorRate = rate;
            jump();
            return;
        }
        if (Math.abs(observed - advanced) > DashMetrics.mediaLyricsPositionProbeDrift) {
            if (observed < currentTime() - DashMetrics.mediaLyricsPositionProbeThreshold)
                probeStall = true;
            return;
        }
        probeStall = false;
        clockStalled = false;
        positionTrusted = true;
        if (Math.abs(observed - currentTime()) < DashMetrics.mediaLyricsPositionProbeThreshold)
            return;
        noteRestart(observed);
        anchorPosition = observed;
        anchorWall = wall;
        anchorPlaying = playing;
        anchorRate = rate;
        jump();
    }

    // pear-desktop floors Position to whole seconds on pause, resume and track events.
    function flooredEcho() {
        const lead = currentTime() - position;
        const whole = Math.abs(position - Math.round(position)) < DashMetrics.mediaLyricsWholeSecondSlack;
        return whole && lead >= 0 && lead < 1 + DashMetrics.mediaLyricsPositionTolerance;
    }

    function scheduleAnchor() {
        positionWall = Date.now();
        if (enabled && synced && !stopped && !anchorUpdate.running)
            anchorUpdate.start();
    }

    // the Position Get quickshell issues on a track change can still answer with the old track (#4025)
    function reachable(observed) {
        return positionTrusted || observed <= currentTime() + DashMetrics.mediaLyricsTrackStartSlack;
    }

    function reanchor(force = true) {
        anchorUpdate.stop();
        if (!force && clockStalled)
            return false;
        if (force) {
            clockStalled = false;
            probeStall = false;
        }
        const sampled = player?.position ?? 0;
        const observed = reachable(sampled) ? sampled : currentTime();
        if (!force && anchorPlaying && Math.abs(observed - currentTime()) < DashMetrics.mediaLyricsPositionTolerance)
            return false;
        if (!force)
            noteRestart(observed);
        anchorPosition = observed;
        anchorWall = Date.now();
        anchorPlaying = playing;
        anchorRate = rate;
        jump();
        return true;
    }

    function jump() {
        jumping = true;
        resync();
        jumping = false;
    }

    function resync() {
        tick.stop();
        if (!enabled || !synced)
            return;
        const holdLeft = restartHoldUntil - Date.now();
        if (holdLeft > 0) {
            sampleTime = -1;
            activeIndex = -1;
            followIndex = -1;
            wordRevision++;
            tick.interval = holdLeft;
            tick.start();
            return;
        }
        const rawPos = currentTime();
        const at = mapAudioToLrc(rawPos);
        sampleTime = at;
        const nextIndex = indexFor(at, lines);
        activeIndex = nextIndex;
        const upcoming = lines[nextIndex + 1];
        const leadIn = upcoming ? upcoming.t - upcoming.move * DashMetrics.lyricsLineLeadIn : Infinity;
        followIndex = at >= leadIn ? nextIndex + 1 : nextIndex;
        const next = Math.min(cueTimes[indexFor(at, cueTimes) + 1]?.t ?? Infinity, leadIn > at ? leadIn : Infinity);
        wordRevision++;
        const effRate = rate * syncRateAt(rawPos);
        if (!playing || clockStalled || effRate <= 0 || !Number.isFinite(next))
            return;
        tick.interval = Math.max(1, Math.min(2147483647, (next - at) * 1000 / effRate));
        tick.start();
    }

    function indexFor(at, timeline) {
        let low = 0;
        let high = timeline.length - 1;
        let found = -1;
        while (low <= high) {
            const mid = (low + high) >> 1;
            if (timeline[mid].t <= at) {
                found = mid;
                low = mid + 1;
                continue;
            }
            high = mid - 1;
        }
        return found;
    }

    property Timer tick: Timer {
        onTriggered: {
            if (root.anchorUpdate.running && root.reanchor(false))
                return;
            root.resync();
        }
    }

    property Timer anchorUpdate: Timer {
        interval: 0
        onTriggered: root.reanchor(false)
    }

    property Timer positionProbe: Timer {
        interval: (root.positionTrusted && !root.clockStalled && !root.probeStall) ? DashMetrics.mediaLyricsPositionProbeInterval : DashMetrics.mediaLyricsPositionSettleInterval
        repeat: true
        triggeredOnStart: true
        running: root.enabled && root.synced && root.playing && !root.stopped && root.busName !== "" && DMSService.isConnected
        onTriggered: root.probePosition()
    }

    property Timer requestDelay: Timer {
        interval: DashMetrics.mediaLyricsLoadingDelay
        onTriggered: root.request()
    }
}
