# Search the repository's own files, the ones git tracks and the new ones it does not ignore.
#
# The checkers report defects that are the same on every machine, so they read only this
# repository's source, never what git ignores, such as a Swift build folder or plugins tpm
# installed. Filtering grep's hits afterwards is not enough, since grep -r still walks an ignored
# folder first, and Olm.app's build folder alone took the dependency check from seconds to two
# minutes. So git lists the files and grep reads only those.
#
#   mdj_scan ERE PATHSPEC...
#
# Prints path:line:text for every hit, the path absolute under ROOT, the shape grep -rn gives.
# A pathspec is relative to ROOT and may use git's glob magic, ':(glob)dotfiles/**/*.lua'.
# ROOT must be set by the caller.

mdj_scan() {
    local pattern="$1"; shift
    git -C "$ROOT" ls-files -z -co --exclude-standard -- "$@" \
        | (cd "$ROOT" && xargs -0 grep -nHIE -e "$pattern" 2>/dev/null) \
        | sed "s|^|$ROOT/|"
}
