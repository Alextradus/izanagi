    echo "-- {{component}}: integration"
    godot_run integration --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://test/integration -gexit
