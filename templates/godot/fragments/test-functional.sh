    echo "-- {{component}}: functional"
    # The functional tests run the game with arguments outside play (`--version`,
    # a file) through OS.execute.
    godot_run functional --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/functional -gexit
