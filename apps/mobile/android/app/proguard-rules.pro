# R8 rules for the release build.
#
# Flutter ships its own consumer rules, and the plugins we depend on
# (flutter_tts, file_picker, path_provider, sqlite3_flutter_libs) are covered by
# theirs. Keep this file for the cases that turn up later; an empty file is the
# honest state today, and `-dontwarn` entries should be added with a comment
# explaining which library needs them.
