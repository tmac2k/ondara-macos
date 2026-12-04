# Checks a release bundle. With an Apple Developer ID team, it must be signed
# by that team and pass macOS's distribution assessment, including
# notarization. With no team (an ad hoc release), it must carry an intact
# signature for Ondara Menu's bundle ID; install.sh has already checked the
# zip against the SHA-256 pinned next to it, which is what vouches for it.
RELEASE_BUNDLE_ID="io.github.tmac2k.ondara.menu"

verify_release_app() {
    local app="$1" team="$2" requirement
    [[ -d "$app" && ! -L "$app" ]] || return 1
    if [[ -z "$team" ]]; then
        /usr/bin/codesign --verify --strict --all-architectures "-R=identifier \"$RELEASE_BUNDLE_ID\"" "$app"
        return
    fi
    [[ "$team" =~ ^[A-Z0-9]{10}$ ]] || { echo "The release signing team $team is not an Apple team ID." >&2; return 1; }
    requirement="anchor apple generic and identifier \"$RELEASE_BUNDLE_ID\" and certificate leaf[subject.OU] = \"$team\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
    /usr/bin/codesign --verify --strict --all-architectures "-R=$requirement" "$app" || return 1
    /usr/bin/syspolicy_check distribution "$app"
}
