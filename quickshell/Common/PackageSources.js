.pragma library

// Distro package-manager sources, one file per backend:
//   PackageSources/Pacman.js   Arch / CachyOS
//   PackageSources/Rpm.js      Fedora / RHEL ...
// Display strings stay in QML (I18n.tr) next to where they are shown.

.import "PackageSources/Pacman.js" as Pacman
.import "PackageSources/Rpm.js" as Rpm

var BACKENDS = [Pacman, Rpm];

// True for any source that comes from the system package manager.
function isPackageSource(source) {
    return BACKENDS.some(b => b.handles(source));
}

function canCheckUpdate(source) {
    return BACKENDS.some(b => b.canCheckUpdate(source));
}

// Command that removes one package, or [] when the source is not a package source.
function uninstallArgv(source, target) {
    for (let i = 0; i < BACKENDS.length; i++) {
        if (BACKENDS[i].handles(source))
            return BACKENDS[i].uninstallArgv(target);
    }
    return [];
}
