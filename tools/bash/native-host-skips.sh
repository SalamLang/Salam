#!/bin/sh
# Prints the tests that do not apply when native-built programs run on a
# machine of the given kind, for tools/bash/native-stage-tests.sh.
#
# Only tests whose expected output cannot hold on that kind of machine belong
# here. On Windows, stdlib/os_process_fork, stdlib/log_fatal and stdlib/os_api
# print "fork unavailable" since Windows has no fork, and stdlib/os_shell_demo
# runs fewer checks (the /bin/sh and signal cases are POSIX only), so its count
# differs from the .out file. stdlib/archive_tar, stdlib/archive_zip_upgrade and
# stdlib/rar_links_demo extract symbolic and hard links and check their modes
# and sizes; a Windows account cannot create symlinks without a privilege and
# has no Unix permission bits, so the link results differ from the .out file. The same holds for
# stdlib/archive_safety, stdlib/archive_tar_stream and general/net_http_static_jail,
# which build symbolic links inside archives and web roots, as do
# stdlib/rar_file_more, rar_file_old, sevenzip_create, sevenzip_extract,
# sevenzip_file_demo, tar_file_demo and tar_push_demo, which also check Unix
# modes and owners. stdlib/sshd_basic runs its commands through /bin/sh, which
# Windows lacks (exit 127), and stdlib/gui_window_x11 needs an X11 display.
# The hosted runner has Git's ln on PATH, so stdlib/fs_watcher_shared takes the
# link branch its .windows.out does not have, and
# stdlib/http_multipart_listing_temps creates a file name with < and >, which
# Windows does not allow.
#
# On macOS x64, general/extern_int128 calls a C helper built by the clang 18 of
# the build machine, which passes the argument after an __int128 that went to
# the stack on the stack as well. The System V ABI, gcc and newer clang pass it
# in the last free register, as the native backend does.
#
# Usage: tools/bash/native-host-skips.sh <macos-arm64|macos-x64|windows-x64|windows-arm64|linux-arm64>

case "${1:-}" in
macos-x64) echo "general/extern_int128" ;;
macos-*) echo "" ;;
windows-*)
    echo "stdlib/os_process_fork stdlib/log_fatal stdlib/os_api stdlib/os_shell_demo stdlib/archive_tar"
    echo "stdlib/archive_zip_upgrade stdlib/rar_links_demo stdlib/archive_safety stdlib/archive_tar_stream"
    echo "general/net_http_static_jail stdlib/rar_file_more stdlib/rar_file_old stdlib/sevenzip_create"
    echo "stdlib/sevenzip_extract stdlib/sevenzip_file_demo stdlib/tar_file_demo stdlib/tar_push_demo"
    echo "stdlib/sshd_basic stdlib/gui_window_x11 stdlib/fs_watcher_shared"
    echo "stdlib/http_multipart_listing_temps"
    ;;
*) echo "" ;;
esac
