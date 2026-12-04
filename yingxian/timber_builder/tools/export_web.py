#!/usr/bin/env python3
"""Export with Godot 4.5.1 and its official single-thread Web template."""
import argparse
import gzip
from pathlib import Path
import shutil
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default='godot', help='Godot 4.5.1 executable')
    parser.add_argument('--template', type=Path, help='Optional web_nothreads_release.zip; otherwise use installed export templates')
    parser.add_argument('--project', type=Path, default=Path(__file__).resolve().parents[1] / 'godot')
    args = parser.parse_args()
    project = args.project.resolve()
    web = project.parent / 'web'
    web.mkdir(exist_ok=True)
    preset = project / 'export_presets.cfg'
    original = preset.read_text()
    try:
        if args.template:
            template = args.template.resolve()
            if not template.is_file():
                parser.error('Template does not exist')
            preset.write_text(original.replace('custom_template/release=""', f'custom_template/release="{template}"'))
        subprocess.run([args.godot, '--headless', '--path', str(project), '--editor', '--import', '--quit', '--log-file', str(web / 'import.log')], check=True)
        subprocess.run([args.godot, '--headless', '--path', str(project), '--export-release', 'Web', str(web / 'index.html'), '--log-file', str(web / 'export.log')], check=True)
    finally:
        preset.write_text(original)
    for path in web.iterdir():
        if path.suffix in ('.js', '.pck', '.wasm'):
            path.with_suffix(path.suffix + '.gz').write_bytes(gzip.compress(path.read_bytes(), compresslevel=9, mtime=0))
    print(f'Export complete. Run: python3 "{web / "serve.py"}"')


if __name__ == '__main__':
    main()
