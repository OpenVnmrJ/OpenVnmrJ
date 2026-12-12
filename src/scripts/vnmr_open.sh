#! /bin/bash
#
# open a file based on type and default application for that type
#
if [ -z "$vnmrsystem" ] ; then
   vnmrsystem="/vnmr"
fi
ostype=$(uname -s)
path="$1"
url=$(perl $vnmrsystem/bin/addhttp.pl $1)
if [ ! -z "$url" ] ; then
   path=$url
fi
case "$ostype" in
   *inux*)   # Linux, linux, etc.
      # echo "linux"
      # opencmd="gnome-open"  deprecated
      # check for the replacement, if not present fail-back to gnome-open
      if [ -x /usr/bin/gio ]; then
         opencmd="gio open"
      elif [ -x /usr/bin/xdg-open ]; then
         opencmd="xdg-open"
      else 
         opencmd="gnome-open"
      fi
      path=$(readlink -f $path)
      # Firefox (and Chromium) on Ubuntu are snaps. On Ubuntu 26.04, gio and
      # xdg-open hand a snap a local file through the document portal
      # (/run/user/<uid>/doc/...), which shares only that one file, so the
      # help's links to its other pages fail with "File not found". Give a
      # local HTML file to the default browser's snap command instead: the
      # snap can read the real path itself.
      case "$path" in
         /*.htm|/*.html|/*.HTM|/*.HTML)
            desk=$(xdg-mime query default text/html 2>/dev/null)
            if [ -n "$desk" ] && [ -f "/var/lib/snapd/desktop/applications/$desk" ]; then
               snapcmd=$(grep -m 1 '^Exec=' "/var/lib/snapd/desktop/applications/$desk" | \
                         grep -o '/snap/bin/[^ ]*' | head -n 1)
               if [ -n "$snapcmd" ] && [ -x "$snapcmd" ]; then
                  # like gio open, don't wait for the browser to close
                  "$snapcmd" "$path" >/dev/null 2>&1 &
                  exit 0
               fi
            fi
            ;;
      esac

        ;;
   *arwin*)  # Darwin, darwin
      opencmd="open"
        ;;
      *)
       # echo "default"
       if [ -x /usr/bin/gio ]; then
         opencmd="gio open"
       elif [ -x /usr/bin/xdg-open ]; then
         opencmd="xdg-open"
       else 
         opencmd="gnome-open"
       fi
       ;;
esac

$opencmd "$path"

