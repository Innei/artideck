# shellcheck shell=bash
# Mirrors projectPaths in artifacts/src/cli/paths.ts: hooks must find the server the CLI started.

# Git Bash's pwd prints /c/Users/...; native node.exe only understands C:/Users/...
ryugi_native_path() {
  if command -v cygpath > /dev/null 2>&1; then cygpath -m "$1"; else printf '%s\n' "$1"; fi
}

ryugi_real_dir() {
  local real
  real="$(cd "$1" 2> /dev/null && pwd -P)" || {
    printf '%s\n' "$1"
    return
  }
  ryugi_native_path "$real"
}

ryugi_store() {
  if [ ! -d "$1/.artideck" ] && [ -d "$1/.ryugi" ]; then
    printf '%s\n' "$1/.ryugi"
  else
    printf '%s\n' "$1/.artideck"
  fi
}

# A linked worktree's .git file names a gitdir holding commondir; a submodule's does not.
ryugi_main_checkout() {
  local dir="$1" current="$1" parent pointer gitdir common main
  while :; do
    if [ -e "$current/.git" ]; then
      [ -f "$current/.git" ] || break
      pointer="$(< "$current/.git")"
      gitdir="${pointer#gitdir: }"
      case "$gitdir" in /*) ;; *) gitdir="$current/$gitdir" ;; esac
      [ -r "$gitdir/commondir" ] || break
      common="$(< "$gitdir/commondir")"
      case "$common" in /*) ;; *) common="$gitdir/$common" ;; esac
      common="$(cd "$common" 2> /dev/null && pwd -P)" || break
      case "$common" in */.git) main="${common%/.git}" ;; *) main="$common" ;; esac
      printf '%s\n' "$main${dir#"$current"}"
      return
    fi
    parent="${current%/*}"
    [ -n "$parent" ] || parent=/
    [ "$parent" = "$current" ] && break
    current="$parent"
  done
  printf '%s\n' "$dir"
}

# Claude Code can run hooks with an empty PATH, so the walk uses no external commands.
ryugi_project_root() {
  local dir current parent home saved=""
  dir="$(cd "$1" 2> /dev/null && pwd -P)" || {
    printf '%s\n' "$1"
    return
  }
  home="$(cd "${HOME:-/nonexistent}" 2> /dev/null && pwd -P)"
  current="$dir"
  while :; do
    [ -z "$saved" ] && { [ -d "$current/.artideck/artifacts" ] || [ -d "$current/.ryugi/artifacts" ]; } && saved="$current"
    if [ -e "$current/.git" ] && { [ "$current" != "$home" ] || [ "$dir" = "$home" ]; }; then
      ryugi_native_path "$(ryugi_main_checkout "${saved:-$current}")"
      return
    fi
    parent="${current%/*}"
    [ -n "$parent" ] || parent=/
    [ "$parent" = "$current" ] && break
    current="$parent"
  done
  ryugi_native_path "$dir"
}

# Resolve a live checkout in a single subshell on the hot path. Keep the
# existing walk for nested directories, linked worktrees and legacy stores.
ryugi_active_project() (
  local dir
  if [ -d "$1/.git" ] && [ -f "$1/.artideck/artifacts/.state/server-info" ]; then
    CDPATH='' cd -P -- "$1" 2> /dev/null || return 1
    ryugi_native_path "$PWD"
    return
  fi
  dir="$(ryugi_project_root "$1")"
  [ -f "$(ryugi_store "$dir")/artifacts/.state/server-info" ] || [ -f "$dir/.git" ] || return 1
  printf '%s\n' "$dir"
)
