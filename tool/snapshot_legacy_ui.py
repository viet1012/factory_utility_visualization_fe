"""Snapshot UI nhanh `main` vao lib/legacy_ui/ (chi file thay doi + file phu thuoc).

Copy file F (ban main) neu F khac HEAD, hoac F import (truc tiep / gian tiep)
mot file da copy. File khong copy giong het o 2 nhanh nen dung chung.
"""
import os
import posixpath
import re
import subprocess
import sys

PKG = 'factory_utility_visualization'
REF = 'main'
LEGACY = 'legacy_ui'
ROOT = sys.argv[1]
DRY = '--dry' in sys.argv

URI_RE = re.compile(
    r"""^(\s*(?:import|export|part)\s+)(['"])([^'"]+)\2""", re.M)
COND_RE = re.compile(r"""(\bif\s*\([^)]*\)\s*)(['"])([^'"]+)\2""")


def git(*args):
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True,
                          check=True).stdout


main_files = [p for p in git('ls-tree', '-r', '--name-only', REF, 'lib')
              .decode().splitlines() if p.endswith('.dart')]
main_files = [p for p in main_files if p != 'lib/main.dart']
ADJ_RE = re.compile(
    r"""^(\s*(?:import|export|part)\s+)'([^']*)'\s*'([^']*)'""", re.M)


def join_adjacent(text):
    # import '../models/'
    #     'x.dart';   -> import '../models/x.dart';
    while True:
        new = ADJ_RE.sub(r"\1'\2\3'", text)
        if new == text:
            return text
        text = new


content = {p: join_adjacent(git('show', f'{REF}:{p}').decode('utf-8'))
           for p in main_files}


def head_content(p):
    full = os.path.join(ROOT, p)
    if not os.path.exists(full):
        return None
    with open(full, encoding='utf-8') as f:
        return join_adjacent(f.read())


def norm(s):
    return s.replace('\r\n', '\n') if s is not None else None


def resolve(src, uri):
    if uri.startswith('dart:'):
        return None
    if uri.startswith('package:'):
        if uri.startswith(f'package:{PKG}/'):
            return 'lib/' + uri[len(f'package:{PKG}/'):]
        return None
    return posixpath.normpath(posixpath.join(posixpath.dirname(src), uri))


def uris(text):
    for m in URI_RE.finditer(text):
        yield m.group(3)
    for m in COND_RE.finditer(text):
        yield m.group(3)


deps = {p: {d for u in uris(t) if (d := resolve(p, u)) in content}
        for p, t in content.items()}

copied = {p for p in main_files if norm(content[p]) != norm(head_content(p))}
changed = set(copied)
grew = True
while grew:
    grew = False
    for p in main_files:
        if p not in copied and deps[p] & copied:
            copied.add(p)
            grew = True


def target_uri(dep):
    rel = dep[len('lib/'):]
    if dep in copied:
        return f'package:{PKG}/{LEGACY}/{rel}'
    return f'package:{PKG}/{rel}'


def rewrite(src, text):
    def sub(m):
        dep = resolve(src, m.group(3))
        if dep is None or dep not in content:
            return m.group(0)
        q = m.group(2)
        return f'{m.group(1)}{q}{target_uri(dep)}{q}'

    text = URI_RE.sub(sub, text)
    return COND_RE.sub(sub, text)


print(f'changed: {len(changed)}  copied (closure): {len(copied)}')
for p in sorted(copied):
    print(('  * ' if p in changed else '  + ') + p)

if not DRY:
    for p in sorted(copied):
        out = os.path.join(ROOT, 'lib', LEGACY, p[len('lib/'):])
        os.makedirs(os.path.dirname(out), exist_ok=True)
        with open(out, 'w', encoding='utf-8', newline='\n') as f:
            f.write(rewrite(p, norm(content[p])))
