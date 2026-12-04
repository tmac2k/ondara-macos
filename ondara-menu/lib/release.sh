# Distribution bundles require the configured Apple Developer ID team and
# must pass macOS's distribution assessment, including notarization.
verify_release_app() {
    local app="$1" team="$2" requirement
    [[ "$team" =~ ^[A-Z0-9]{10}$ ]] || {
        echo "No release signing team is configured. Build locally with ./build.sh or use a signed release." >&2
        return 1
    }
    [[ -d "$app" && ! -L "$app" ]] || return 1
    requirement="anchor apple generic and identifier \"io.github.tmac2k.ondara.menu\" and certificate leaf[subject.OU] = \"$team\" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate 1[field.1.2.840.113635.100.6.2.6] exists"
    /usr/bin/codesign --verify --strict --all-architectures "-R=$requirement" "$app" || return 1
    /usr/bin/syspolicy_check distribution "$app"
}
