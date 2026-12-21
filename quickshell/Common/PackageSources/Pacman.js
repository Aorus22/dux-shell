.pragma library

// Pacman backend (Arch, CachyOS, EndeavourS, ...).
// Source ids are produced by ~/.local/bin/aorus/aorus-app-sources.

var SOURCES = ["pacman-repo", "aur", "pacman-local"];
var UPDATABLE = ["pacman-repo", "aur"];

function handles(source) {
    return SOURCES.indexOf(source) >= 0;
}

function canCheckUpdate(source) {
    return UPDATABLE.indexOf(source) >= 0;
}

function uninstallArgv(target) {
    return ["pkexec", "pacman", "-Rs", "--noconfirm", target];
}
