#!/bin/bash
# Show a local HTML page in the browser without piling up tabs.
# If Chrome already shows the page, reload that tab and bring it to the front. Otherwise open it.
# Usage: open-or-reload.sh <path to html>
set -eu
page="$1"
url=$(python3 -c 'import pathlib,sys; print(pathlib.Path(sys.argv[1]).resolve().as_uri())' "$page")
reloaded=""
# Every running Chrome is asked by process id, because a test browser may run beside the everyday one
for pid in $(pgrep -x "Google Chrome" || true); do
  reloaded=$(osascript -l JavaScript - "$pid" "$url" 2>/dev/null <<'JXA'
function run(argv) {
  const chrome = Application(Number(argv[0]));
  for (const win of chrome.windows()) {
    const tabs = win.tabs();
    for (let n = 0; n < tabs.length; n++) {
      // A tab opened from a link to one post has "#..." at the end
      if (tabs[n].url().split('#')[0] === argv[1]) {
        tabs[n].reload();
        win.activeTabIndex = n + 1;
        win.index = 1;
        chrome.activate();
        return "yes";
      }
    }
  }
  return "";
}
JXA
) || true
  [ "$reloaded" = "yes" ] && break
done
[ "$reloaded" = "yes" ] || open "$page"
