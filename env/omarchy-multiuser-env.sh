# omarchy-multiuser environment guard.
# If /etc/omarchy.conf (e.g. from `omarchy dev link`) sets OMARCHY_PATH to a
# directory this user cannot read (such as another user's 0700 home directory),
# fall back cleanly to the packaged system path /usr/share/omarchy.
if [ -n "${OMARCHY_PATH:-}" ] && [ ! -r "${OMARCHY_PATH}/default/hypr/bootstrap.lua" ]; then
  export OMARCHY_PATH="/usr/share/omarchy"
fi
