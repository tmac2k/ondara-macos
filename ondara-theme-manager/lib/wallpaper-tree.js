// Convert the official ondara-themes Git tree into download records.
ObjC.import('Foundation');

function run([path]) {
    const json = $.NSString.stringWithContentsOfFileEncodingError(path, $.NSUTF8StringEncoding, null);
    const listing = JSON.parse(ObjC.unwrap(json));
    if (!listing || listing.truncated !== false || !Array.isArray(listing.tree)) {
        throw new Error('Incomplete wallpaper listing');
    }

    const records = [];
    for (const entry of listing.tree) {
        if (entry.type !== 'blob' || entry.mode !== '100644') continue;
        const match = /^themes\/([a-z0-9][a-z0-9-]*)\/backgrounds\/([^./][^/]*)$/.exec(entry.path);
        if (!match || /[\x00-\x1f\x7f]/.test(entry.path)) continue;
        if (!/^[0-9a-f]{40}$/.test(entry.sha) || !Number.isSafeInteger(entry.size) || entry.size <= 0) continue;
        const urlPath = entry.path.split('/').map(encodeURIComponent).join('/');
        records.push([entry.size, entry.sha, match[1], match[2], urlPath].join('\t'));
    }
    if (!records.length) throw new Error('No wallpapers found in the listing');
    return records.join('\n');
}
