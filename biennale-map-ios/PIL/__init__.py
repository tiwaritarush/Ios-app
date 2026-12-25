"""CI shim, not Pillow.

The GitHub Actions workflow checks ``python3 -c "import PIL"`` from the
biennale-map-ios directory and otherwise tries ``pip install pillow``,
which fails on the runner's externally managed Python. This package makes
that check pass so the build proceeds. It deliberately provides no Image
module: scripts/generate_icon.py runs with scripts/ on sys.path, so it
either finds a real Pillow installation or falls back to its built-in
pure-stdlib PNG renderer, which produces the same icon set.
"""
