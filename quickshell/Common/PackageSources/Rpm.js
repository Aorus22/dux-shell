.pragma library

// RPM backend (Fedora and other dnf based distros).
// Source ids are produced by ~/.local/bin/aorus/aorus-app-sources.
//   rpm-repo   installed from a repository
//   copr       installed from a COPR repository
//   rpm-local  installed from a standalone .rpm (no repository: cannot be updated)

var SOURCES = ["rpm-repo", "copr", "rpm-local"];
var UPDATABLE = ["rpm-repo", "copr"];

function handles(source) {
    return SOURCES.indexOf(source) >= 0;
}

function canCheckUpdate(source) {
    return UPDATABLE.indexOf(source) >= 0;
}

function uninstallArgv(target) {
    return ["pkexec", "dnf", "remove", "-y", target];
}
