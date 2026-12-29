pragma Singleton
import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import qs

// Built-in media player (Qt Multimedia / FFmpeg): local files, folders, stream URLs,
// and - if yt-dlp is installed - YouTube & co. Playback lives here so it keeps going
// whichever widget (desktop, dashboard, fullscreen) currently shows the video.
Singleton {
    id: root

    property var playlist: []        // [{ url, title }]
    property int index: -1
    property bool shuffle: false
    property int repeatMode: 0       // 0 off, 1 all, 2 one
    property string status: ""
    property real lastActiveAt: 0      // last time the built-in player played or was used
    property bool ytdlp: false
    property real volume: 0.8
    property bool muted: false
    property var outputs: []         // [{ item, prio }]
    property bool restored: false
    property real pendingSeek: -1

    readonly property alias mediaPlayer: mp
    readonly property bool playing: mp.playbackState === MediaPlayer.PlayingState
    readonly property bool hasMedia: index >= 0 && index < playlist.length
    readonly property bool hasVideo: mp.hasVideo
    readonly property real position: mp.position / 1000
    readonly property real duration: mp.duration / 1000
    readonly property string trackTitle: {
        const t = mp.metaData.value(MediaMetaData.Title);
        if (t) return String(t);
        return hasMedia ? playlist[index].title : "";
    }
    readonly property string trackArtist: {
        const a = mp.metaData.value(MediaMetaData.ContributingArtist) || mp.metaData.value(MediaMetaData.AlbumArtist);
        return a ? String(a) : "";
    }

    readonly property var mediaRe: /\.(mp3|flac|ogg|oga|opus|m4a|aac|wav|wma|mka|mp4|m4v|mkv|webm|avi|mov|ts|mpg|mpeg|wmv|m3u8|mpd)(\?|#|$)/i
    readonly property string filter: "*.mp3 *.flac *.ogg *.oga *.opus *.m4a *.aac *.wav *.wma *.mka *.mp4 *.m4v *.mkv *.webm *.avi *.mov *.ts *.mpg *.mpeg *.wmv"

    signal pickerStarted()
    signal pickerFinished()

    // ---------------------------------------------------------------- outputs
    function registerOutput(item, prio) {
        const o = outputs.filter(x => x.item !== item);
        o.push({ item: item, prio: prio });
        outputs = o;
        pickOutput();
    }
    function unregisterOutput(item) {
        outputs = outputs.filter(x => x.item !== item);
        pickOutput();
    }
    function pickOutput() {
        let best = null;
        for (const o of outputs) if (!best || o.prio > best.prio) best = o;
        mp.videoOutput = best ? best.item : null;
    }
    function isOutput(item) { return mp.videoOutput === item; }

    // ---------------------------------------------------------------- playlist
    function titleFor(url) {
        let s = decodeURIComponent(String(url).replace(/[?#].*$/, ""));
        s = s.substring(s.lastIndexOf("/") + 1) || String(url);
        return s.replace(/\.[A-Za-z0-9]{2,4}$/, "");
    }
    function toUrl(path) {
        if (/^[a-z][a-z0-9+.-]*:/i.test(path)) return path;
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }
    function add(paths, play) {
        const items = paths.filter(p => p && p.trim().length).map(p => ({ url: toUrl(p.trim()), title: titleFor(p.trim()) }));
        if (!items.length) return;
        const start = playlist.length;
        playlist = playlist.concat(items);
        if (play || index < 0) playIndex(start);
        save();
    }
    function replaceWith(paths) {
        playlist = [];
        index = -1;
        mp.stop();
        add(paths, true);
    }
    function removeAt(i) {
        if (i < 0 || i >= playlist.length) return;
        const p = playlist.slice();
        p.splice(i, 1);
        const wasCurrent = i === index;
        playlist = p;
        if (wasCurrent) {
            if (p.length) playIndex(Math.min(i, p.length - 1)); else clear();
        } else if (i < index) {
            index--;
        }
        save();
    }
    function clear() {
        mp.stop();
        mp.source = "";
        playlist = [];
        index = -1;
        status = "";
        save();
    }
    function playIndex(i) {
        if (i < 0 || i >= playlist.length) return;
        index = i;
        status = "";
        lastActiveAt = Date.now();
        const it = playlist[i];
        if (it.url.startsWith("http") && !mediaRe.test(it.url) && ytdlp && !it.resolved) {
            resolve(i);
            return;
        }
        mp.source = it.resolved || it.url;
        mp.play();
        save();
    }

    // ---------------------------------------------------------------- transport
    function play() {
        lastActiveAt = Date.now();
        if (!hasMedia) { if (playlist.length) playIndex(0); return; }
        if (mp.source == "") { playIndex(index); return; }
        mp.play();
    }
    function pause() { mp.pause(); }
    function toggle() { if (playing) pause(); else play(); }
    function stop() { mp.stop(); }
    function next() {
        if (!playlist.length) return;
        if (shuffle && playlist.length > 1) {
            let j = index;
            while (j === index) j = Math.floor(Math.random() * playlist.length);
            playIndex(j);
        } else if (index + 1 < playlist.length) playIndex(index + 1);
        else if (repeatMode === 1) playIndex(0);
    }
    function prev() {
        if (mp.position > 4000) { mp.position = 0; return; }
        if (index > 0) playIndex(index - 1);
        else if (repeatMode === 1 && playlist.length) playIndex(playlist.length - 1);
        else mp.position = 0;
    }
    function seekBy(sec) { if (mp.seekable) mp.position = Math.max(0, Math.min(mp.duration, mp.position + sec * 1000)); }
    function seekTo(sec) { if (mp.seekable) mp.position = Math.max(0, Math.min(mp.duration, sec * 1000)); }
    function setVolume(v) { volume = Math.max(0, Math.min(1, v)); save(); }
    function cycleRepeat() { repeatMode = (repeatMode + 1) % 3; save(); }
    function toggleShuffle() { shuffle = !shuffle; save(); }

    // ---------------------------------------------------------------- pickers
    function openFiles() {
        pickerStarted();
        filePicker.command = ["zenity", "--file-selection", "--multiple", "--separator=\n", "--title=Open media",
                              "--filename=" + Config.musicDir + "/", "--file-filter=Media | " + filter, "--file-filter=All files | *"];
        filePicker.running = true;
    }
    function openFolder() {
        pickerStarted();
        folderPicker.command = ["zenity", "--file-selection", "--directory", "--title=Play folder",
                                "--filename=" + Config.musicDir + "/"];
        folderPicker.running = true;
    }
    function openUrl(u) {
        u = (u || "").trim();
        if (!u) return;
        if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(u)) u = "https://" + u;
        add([u], true);
    }
    function scanFolder(dir) {
        scanner.command = ["sh", "-c", "find \"$1\" -maxdepth 4 -type f \\( " +
            filter.split(" ").map(e => "-iname '" + e + "'").join(" -o ") + " \\) | sort -V", "sh", dir];
        scanner.running = true;
    }
    function resolve(i) {
        status = "Resolving stream…";
        resolver.idx = i;
        resolver.command = ["yt-dlp", "--no-warnings", "--no-playlist", "-f", "b[height<=720]/b",
                            "--print", "title", "--print", "urls", playlist[i].url];
        resolver.running = true;
    }

    Process {
        id: filePicker
        stdout: StdioCollector { id: fileOut }
        onExited: (code, st) => {
            root.pickerFinished();
            if (code === 0) root.add(fileOut.text.split("\n"), true);
        }
    }
    Process {
        id: folderPicker
        stdout: StdioCollector { id: folderOut }
        onExited: (code, st) => {
            root.pickerFinished();
            const d = folderOut.text.trim();
            if (code === 0 && d) root.scanFolder(d);
        }
    }
    Process {
        id: scanner
        stdout: StdioCollector { id: scanOut }
        onExited: (code, st) => {
            const files = scanOut.text.split("\n").filter(l => l.length);
            if (files.length) root.replaceWith(files);
            else root.status = "No media files in that folder";
        }
    }
    Process {
        id: resolver
        property int idx: -1
        stdout: StdioCollector { id: resOut }
        onExited: (code, st) => {
            const lines = resOut.text.split("\n").filter(l => l.length);
            const i = resolver.idx;
            if (code !== 0 || lines.length < 2 || i < 0 || i >= root.playlist.length) {
                root.status = "Could not resolve that link";
                return;
            }
            const p = root.playlist.slice();
            p[i] = { url: p[i].url, title: lines[0], resolved: lines[1] };
            root.playlist = p;
            if (root.index === i) { root.status = ""; mp.source = lines[1]; mp.play(); }
        }
    }
    Process {
        command: ["sh", "-c", "command -v yt-dlp"]
        running: true
        onExited: (code, st) => root.ytdlp = code === 0
    }

    // ---------------------------------------------------------------- player
    MediaPlayer {
        id: mp
        audioOutput: AudioOutput { volume: root.volume; muted: root.muted }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia) {
                if (root.repeatMode === 2) { position = 0; play(); }
                else root.next();
            } else if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) && root.pendingSeek >= 0) {
                if (seekable) position = root.pendingSeek * 1000;
                root.pendingSeek = -1;
            }
        }
        onErrorOccurred: (error, errorString) => root.status = errorString || "Playback error"
        onPlaybackStateChanged: { if (playbackState === MediaPlayer.PlayingState) Media.localStarted(); }
    }

    // ---------------------------------------------------------------- persistence
    function save() { if (restored) saveTimer.restart(); }
    Timer {
        id: saveTimer
        interval: 1500
        onTriggered: store.setText(JSON.stringify({
            playlist: root.playlist.map(x => ({ url: x.url, title: x.title })),
            index: root.index, position: root.position, volume: root.volume,
            shuffle: root.shuffle, repeatMode: root.repeatMode
        }))
    }
    Timer { interval: 10000; repeat: true; running: root.playing; onTriggered: { root.lastActiveAt = Date.now(); root.save(); } }

    FileView {
        id: store
        path: Config.stateDir + "/player.json"
        printErrors: false
        onLoaded: {
            try {
                const s = JSON.parse(text());
                root.playlist = Array.isArray(s.playlist) ? s.playlist.filter(x => x && x.url) : [];
                root.volume = typeof s.volume === "number" ? s.volume : 0.8;
                root.shuffle = !!s.shuffle;
                root.repeatMode = s.repeatMode | 0;
                if (s.index >= 0 && s.index < root.playlist.length) {
                    root.index = s.index;
                    const it = root.playlist[s.index];
                    if (!(it.url.startsWith("http") && !root.mediaRe.test(it.url))) {
                        root.pendingSeek = s.position > 0 ? s.position : -1;
                        mp.source = it.url;   // loaded paused at the saved position
                    }
                }
            } catch (e) {}
            root.restored = true;
        }
        onLoadFailed: root.restored = true
    }
}
