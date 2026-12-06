    echo "-- {{component}}: unit"
    # GUT exits with 1 when a test fails and 0 otherwise (`_handle_quit` of
    # addons/gut/gui/GutRunner.gd, the same from GUT 9.4.0 to 9.7.1, read on
    # 2026-12-06). godot_run also fails on a script error that GUT does not count.
    godot_run unit --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/unit -gexit
