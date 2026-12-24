"""CI shim: makes `import PIL` succeed so the workflow does not try to
pip-install Pillow into the macOS runner's externally managed Python.
scripts/generate_icon.py then falls back to its pure-stdlib PNG writer
because PIL.Image is not available here.
"""
