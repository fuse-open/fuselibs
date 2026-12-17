#!/bin/bash
# build.sh native|graphics [1|2|3|4]: writes MainView.ux from cells.xml (page 1), cells2.xml (page 2) or cells3.xml (page 3)
here=$(cd "$(dirname "$0")" && pwd)
cells="$here/cells.xml"
[ "$2" = 2 ] && cells="$here/cells2.xml"
[ "$2" = 3 ] && cells="$here/cells3.xml"
[ "$2" = 4 ] && cells="$here/cells4.xml"
if [ "$1" = graphics ]; then
	{ echo '<App Background="#ffffff"><ClientPanel><GraphicsView Color="#ffffff">'; cat "$cells"; echo '</GraphicsView></ClientPanel></App>'; } > "$here/MainView.ux"
else
	{ echo '<App Background="#ffffff"><ClientPanel>'; cat "$cells"; echo '</ClientPanel></App>'; } > "$here/MainView.ux"
fi
