"""Digest the project inputs and reject stale or mixed simulation results."""
from pathlib import Path
import hashlib
import json

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]

def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def sources(project):
    return {p.relative_to(project).as_posix():digest(p) for p in sorted(project.rglob('*'))
            if p.is_file() and not {'.godot','.git','__pycache__'}.intersection(p.relative_to(project).parts)}


def lock(folder, record):
    path = folder / 'inputs.json'
    if path.exists():
        if json.loads(path.read_bytes()) != record:
            raise ValueError('Changed source, engine, or schedule. Use a new output directory.')
    else:
        if any(folder.iterdir()):
            raise ValueError('Cannot adopt existing results without a lock')
        with path.open('x', encoding='utf8') as f:
            json.dump(record, f, ensure_ascii=False, indent=1)
