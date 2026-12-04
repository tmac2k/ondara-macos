// Reads GitHub's answers about ondara-themes for theme-bg-refresh:
//   osascript -l JavaScript wallpaper-tree.js tag <tags.json>
//     the newest release tag (vX.Y.Z) and its commit: "<tag>\t<sha>"
//   osascript -l JavaScript wallpaper-tree.js tree <tree.json>
//     the wallpapers in that commit's tree, one download record per line
ObjC.import('Foundation');

function readJSON(path) {
    const text = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
    return JSON.parse(ObjC.unwrap(text));
}

function newer(a, b) {
    for (let i = 0; i < 3; i++) if (a[i] !== b[i]) return a[i] > b[i];
    return false;
}

// Only released wallpapers are downloaded: the newest vX.Y.Z tag, by version
// number, pinned to its commit so a tag moved mid-refresh cannot mix two.
function latestTag(listing) {
    if (!Array.isArray(listing)) throw new Error('Unexpected tag listing');
    let best = null;
    for (const tag of listing) {
        const match = /^v(\d{1,4})\.(\d{1,4})\.(\d{1,4})$/.exec(tag && tag.name);
        const sha = tag && tag.commit && tag.commit.sha;
        if (!match || !/^[0-9a-f]{40}$/.test(sha)) continue;
        const version = match.slice(1).map(Number);
        if (!best || newer(version, best.version)) best = { name: tag.name, sha, version };
    }
    if (!best) throw new Error('No release tags found');
    return best.name + '\t' + best.sha;
}

// Still images only (PNG, JPEG, WebP): what the Omarchy import accepts too.
function wallpapers(listing) {
    if (!listing || listing.truncated !== false || !Array.isArray(listing.tree)) {
        throw new Error('Incomplete wallpaper listing');
    }
    const records = [];
    for (const entry of listing.tree) {
        if (entry.type !== 'blob' || entry.mode !== '100644') continue;
        const match = /^themes\/([a-z0-9][a-z0-9-]*)\/backgrounds\/([^./][^/]*\.(?:png|jpe?g|webp))$/i.exec(entry.path);
        if (!match || /[\x00-\x1f\x7f]/.test(entry.path)) continue;
        if (!/^[0-9a-f]{40}$/.test(entry.sha) || !Number.isSafeInteger(entry.size) || entry.size <= 0) continue;
        const urlPath = entry.path.split('/').map(encodeURIComponent).join('/');
        records.push([entry.size, entry.sha, match[1], match[2], urlPath].join('\t'));
    }
    if (!records.length) throw new Error('No wallpapers found in the listing');
    return records.join('\n');
}

function run([mode, path]) {
    if (mode === 'tag') return latestTag(readJSON(path));
    if (mode === 'tree') return wallpapers(readJSON(path));
    throw new Error('usage: wallpaper-tree.js tag|tree <file.json>');
}
