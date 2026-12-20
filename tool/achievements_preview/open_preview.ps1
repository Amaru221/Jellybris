# Regenerates catalog.js from the Dart catalogue and opens the local preview.
python "$PSScriptRoot\generate_catalog.py"
Start-Process (Resolve-Path "$PSScriptRoot\index.html").Path
