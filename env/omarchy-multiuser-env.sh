# omarchy-multiuser environment guard.
# If /etc/omarchy.conf (e.g. from `omarchy dev link`) sets OMARCHY_PATH to a
# directory this user cannot read (such as another user's 0700 home directory),
# strip the unreadable bin dir from PATH and fall back to /usr/share/omarchy.
if [ -n "${OMARCHY_PATH:-}" ] && [ ! -r "${OMARCHY_PATH}/default/hypr/bootstrap.lua" ]; then
  _omarchy_bad_bin="${OMARCHY_PATH%/}/bin"
  if [ -n "${PATH:-}" ]; then
    _omarchy_new_path=""
    _omarchy_old_ifs=$IFS
    IFS=':'
    for _omarchy_p in $PATH; do
      if [ "$_omarchy_p" != "$_omarchy_bad_bin" ]; then
        _omarchy_new_path="${_omarchy_new_path:+${_omarchy_new_path}:}${_omarchy_p}"
      fi
    done
    IFS=$_omarchy_old_ifs
    export PATH="$_omarchy_new_path"
    unset _omarchy_new_path _omarchy_old_ifs _omarchy_p
  fi
  unset _omarchy_bad_bin
  export OMARCHY_PATH="/usr/share/omarchy"
fi
