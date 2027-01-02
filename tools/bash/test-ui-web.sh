#!/bin/sh
# Builds gui.ui page tests for the web and replays their .script files in a
# headless browser, so the web build keeps answering like a native window.
#
# Usage:
#   tools/bash/test-ui-web.sh <salam> <en|fa>
#
# Needs playwright-core on NODE_PATH. CHROME picks the browser, otherwise the
# installed Google Chrome or Chromium is used.

set -eu

[ $# -eq 2 ] || {
    echo "usage: $0 <salam> <en|fa>" >&2
    exit 2
}

SALAM=$1
LANG_CODE=$2
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DIR=$(mktemp -d)
trap 'rm -rf "$DIR"' EXIT

status=0
for name in bind canvas_keep canvas_size component_pub_file dir_attr dir_component draw element_keep \
    each_row_handlers each_fixed_list each_then_index element_names element_open element_page event_capture event_each_param event_keys event_object events_bubble \
    events_callback events_rows grid_table input_clear_bound input_first_line input_push_reset \
    input_value lang_attr list live_numbers live_open live_state loop_key_use null_attr page_values reactive_chain row_param_state \
    scope_components scope_counter scope_invalidate scope_keyed scope_list \
    scope_state scope_state_ops; do
    src="$ROOT/tests/$LANG_CODE/ui/$name.salam"
    if "$SALAM" build "$src" --platform=web --output="$DIR/$name.html" > "$DIR/build.log" 2>&1; then
        node "$ROOT/tools/js/test-ui-web.js" "$DIR/$name.html" "$src" || status=1
    else
        echo "FAIL $src (build)"
        cat "$DIR/build.log"
        status=1
    fi
done
exit "$status"
