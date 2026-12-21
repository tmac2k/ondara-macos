// Reads a custom theme collection's ondara-themes.json for theme-sync-custom:
//   osascript -l JavaScript collection.js manifest <ondara-themes.json>
// One record per line, tab-separated, every field checked here so the shell
// only ever sees names it can use as they are:
//   theme    <path> <folder>            a new theme from themes/<slug>
//   extends  <path> <theme>             wallpapers for one of Ondara's themes
//   omarchy  <url> <ref> <path> <folder> an Omarchy theme on GitHub
//   warn     <message>                  an entry that was skipped, and why
// A file that is not a version 1 manifest is an error (exit status 1).
//
// osascript (JXA) is always there on macOS. Elsewhere (the tests on Linux)
// the same file runs under node: node collection.js manifest <file>.

function readText(path) {
    if (typeof ObjC !== 'undefined') {
        ObjC.import('Foundation');
        const text = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
        if (text.isNil()) throw new Error('cannot read ' + path);
        return ObjC.unwrap(text);
    }
    return require('fs').readFileSync(path, 'utf8');
}

const SLUG = /^[a-z0-9][a-z0-9-]*$/;
// The most themes one collection may list: each Omarchy entry is a clone.
const MAX_ENTRIES = 200;
// ondara-theme-<name> is a theme's row in Ondara Menu; these are rows of its own.
const RESERVED = ['refresh', 'bg-next', 'bg-refresh', 'sync-custom'];
function usable(name) { return SLUG.test(name) && name.length <= 64 && RESERVED.indexOf(name) < 0; }

// "Harbor Night" -> "harbor-night", as theme-set's normalize_name, or '' when
// the result could not be a folder name.
function folderName(text) {
    const name = String(text).replace(/<[^>]*>/g, '').trim().toLowerCase().replace(/\s+/g, '-');
    return usable(name) ? name : '';
}

// "omarchy-osaka-jade-theme" -> "osaka-jade".
function repoFolder(repo) {
    let name = repo.toLowerCase().replace(/\.git$/, '').replace(/^omarchy-/, '').replace(/-theme$/, '');
    name = name.replace(/[^a-z0-9-]+/g, '-').replace(/^-+|-+$/g, '');
    return usable(name) ? name : '';
}

function label(entry, index, kind) {
    const what = typeof entry.name === 'string' ? entry.name
        : typeof entry.path === 'string' ? entry.path : typeof entry.url === 'string' ? entry.url : '#' + (index + 1);
    return kind + ' ' + String(what).replace(/[\x00-\x1f\x7f]/g, '?').slice(0, 100);
}

function manifest(path) {
    const data = JSON.parse(readText(path));
    if (!data || typeof data !== 'object' || Array.isArray(data)) throw new Error('ondara-themes.json is not an object');
    if (data.version !== 1) throw new Error('ondara-themes.json has version ' + JSON.stringify(data.version) + '; this Ondara reads version 1');
    const out = [];
    const warn = (message) => out.push('warn\t' + message.replace(/[\t\n]/g, ' '));
    const themes = data.themes === undefined ? [] : data.themes;
    const omarchy = data.omarchy === undefined ? [] : data.omarchy;
    if (!Array.isArray(themes)) throw new Error('themes must be a list');
    if (!Array.isArray(omarchy)) throw new Error('omarchy must be a list');
    if (themes.length + omarchy.length > MAX_ENTRIES) throw new Error('ondara-themes.json lists more than ' + MAX_ENTRIES + ' themes');

    themes.forEach((entry, i) => {
        if (!entry || typeof entry !== 'object') return warn('themes #' + (i + 1) + ' is not an object; skipped');
        const what = label(entry, i, 'themes:');
        const match = typeof entry.path === 'string' && /^themes\/([a-z0-9][a-z0-9-]*)$/.exec(entry.path);
        if (!match) return warn(what + ': path must be themes/<slug>; skipped');
        if (entry.extends !== undefined) {
            if (typeof entry.extends !== 'string' || !SLUG.test(entry.extends)) return warn(what + ': extends must be a theme id such as haze; skipped');
            out.push(['extends', entry.path, entry.extends].join('\t'));
            return;
        }
        let folder = match[1];
        if (entry.name !== undefined) {
            folder = typeof entry.name === 'string' ? folderName(entry.name) : '';
            if (!folder) { warn(what + ': name cannot be a theme name, so the folder name is used'); folder = match[1]; }
        }
        if (!usable(folder)) return warn(what + ': ' + folder + ' cannot be a theme name; give it another name; skipped');
        out.push(['theme', entry.path, folder].join('\t'));
    });

    omarchy.forEach((entry, i) => {
        if (!entry || typeof entry !== 'object') return warn('omarchy #' + (i + 1) + ' is not an object; skipped');
        const what = label(entry, i, 'omarchy:');
        const url = typeof entry.url === 'string' && /^https:\/\/github\.com\/([A-Za-z0-9_.-]+)\/([A-Za-z0-9_.-]+?)\/?$/.exec(entry.url);
        if (!url || /^\.+$/.test(url[1]) || /^\.+$/.test(url[2])) return warn(what + ': url must be https://github.com/<owner>/<repository>; skipped');
        let ref = '';
        if (entry.ref !== undefined) {
            ref = typeof entry.ref === 'string' ? entry.ref : '';
            if (!/^[A-Za-z0-9_][A-Za-z0-9_.\/-]*$/.test(ref) || ref.includes('..') || ref.endsWith('/') || ref.length > 200) {
                return warn(what + ': ref is not a branch, tag or commit name; skipped');
            }
        }
        let sub = '';
        if (entry.path !== undefined) {
            sub = typeof entry.path === 'string' ? entry.path.replace(/^\/+|\/+$/g, '') : '';
            const parts = sub.split('/');
            if (!sub || sub.length > 300 || parts.some((p) => !/^[A-Za-z0-9_. -]+$/.test(p) || /^\.+$/.test(p))) {
                return warn(what + ': path must be a folder inside the repository; skipped');
            }
        }
        let folder = '';
        if (typeof entry.name === 'string') folder = folderName(entry.name);
        if (!folder) folder = repoFolder(sub ? sub.split('/').join('-') : url[2]);
        if (!folder) return warn(what + ': no theme name can be made from it; give it a name; skipped');
        out.push(['omarchy', 'https://github.com/' + url[1] + '/' + url[2].replace(/\.git$/, ''), ref || '-', sub || '-', folder].join('\t'));
    });
    return out.join('\n');
}

function run(argv) {
    if (argv[0] === 'manifest' && argv.length === 2) return manifest(argv[1]);
    throw new Error('usage: collection.js manifest <ondara-themes.json>');
}

if (typeof ObjC === 'undefined' && typeof process !== 'undefined') {
    try {
        const text = run(process.argv.slice(2));
        if (text) process.stdout.write(text + '\n');
    } catch (error) {
        process.stderr.write(error.message + '\n');
        process.exit(1);
    }
}
