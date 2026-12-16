#!/bin/bash
# Puts files on the clipboard the way Finder's Copy does, so one paste attaches
# all of them in Slack or JIRA. A web page cannot do this: browsers only let a
# page copy text and a single image.
#
# Usage: copy-files.sh <file>...
set -euo pipefail
[ $# -gt 0 ] || { echo "usage: copy-files.sh <file>..." >&2; exit 1; }
paths=()
for file in "$@"; do
  [ -f "$file" ] || { echo "not a file: $file" >&2; exit 1; }
  paths+=("$(cd "$(dirname "$file")" && pwd)/$(basename "$file")")
done
osascript -l JavaScript - "${paths[@]}" <<'JXA'
ObjC.import('AppKit');
function run(argv) {
  const clipboard = $.NSPasteboard.generalPasteboard;
  clipboard.clearContents;
  const urls = $.NSMutableArray.alloc.init;
  argv.forEach(path => urls.addObject($.NSURL.fileURLWithPath(path)));
  if (!clipboard.writeObjects(urls)) throw new Error('the clipboard refused the files');
  // Finder also writes the plain list of paths, and some apps read only that list
  clipboard.addTypesOwner($(['NSFilenamesPboardType']), null);
  clipboard.setPropertyListForType($(argv), 'NSFilenamesPboardType');
  return `${argv.length} 個のファイルをコピーしました。投稿先で貼り付けてください`;
}
JXA
