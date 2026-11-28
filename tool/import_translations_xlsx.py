#!/usr/bin/env python3
"""Imports translator workbooks into tool/translations/<code>/imported.json.

Reads sheets made by tool/export_translations_xlsx.py (Key, English,
Translation; sheet names end in "(code)"), after editing in Excel, Google
Sheets or LibreOffice. A row is accepted when the key still exists in
en.json, the translation is not empty, and it uses the same placeholders as
the English. Rows whose English changed since export are skipped as stale.
Accepted rows are merged into each language's imported.json; then the
catalogs are rebuilt with tool/seed_translations.py.

Usage: python3 tool/import_translations_xlsx.py WORKBOOK.xlsx [...]
       [--dry-run] [--no-seed]
"""
import json, os, re, subprocess, sys, zipfile
import xml.etree.ElementTree as ET

NS = {'m': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
      'r': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships',
      'p': 'http://schemas.openxmlformats.org/package/2006/relationships'}
PH = re.compile(r'\{\w*\}')


def flat(d, p=''):
    for k, v in d.items():
        if isinstance(v, dict): yield from flat(v, p + k + '.')
        else: yield p + k, v


def text(node):
    """Joins plain and rich-text runs of a string item."""
    return ''.join(t.text or '' for t in node.iter(f'{{{NS["m"]}}}t'))


def read_sheets(path):
    with zipfile.ZipFile(path) as z:
        names = set(z.namelist())
        shared = []
        if 'xl/sharedStrings.xml' in names:
            shared = [text(si) for si in ET.fromstring(
                z.read('xl/sharedStrings.xml')).findall('m:si', NS)]
        rels = {r.get('Id'): r.get('Target') for r in ET.fromstring(
            z.read('xl/_rels/workbook.xml.rels')).findall('p:Relationship', NS)}
        book = ET.fromstring(z.read('xl/workbook.xml'))
        for s in book.find('m:sheets', NS):
            target = rels[s.get(f'{{{NS["r"]}}}id')].lstrip('/')
            target = target if target.startswith('xl/') else 'xl/' + target
            rows = []
            for row in ET.fromstring(z.read(target)).iter(f'{{{NS["m"]}}}row'):
                cells = {}
                for c in row.findall('m:c', NS):
                    col = re.match(r'[A-Z]+', c.get('r', '')).group(0) if c.get('r') else None
                    kind, v = c.get('t'), c.find('m:v', NS)
                    if kind == 's' and v is not None: val = shared[int(v.text)]
                    elif kind == 'inlineStr': val = text(c.find('m:is', NS))
                    elif v is not None: val = v.text or ''
                    else: val = ''
                    if col: cells[col] = val
                rows.append(cells)
            yield s.get('name'), rows


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    dry, seed = '--dry-run' in sys.argv, '--no-seed' not in sys.argv
    if not args: sys.exit(__doc__)
    en = dict(flat(json.load(open('assets/translations/en.json', encoding='utf-8'))))
    found = {}
    for path in args:
        for name, rows in read_sheets(path):
            m = re.search(r'\(([a-z]{2,3})\)\s*$', name)
            if not m:
                print(f'skip sheet "{name}": no "(code)" in its name'); continue
            code, ok, issues = m.group(1), {}, []
            for i, r in enumerate(rows[1:], 2):
                key, eng, tr = (r.get(c, '').strip() for c in 'ABC')
                if not key or not tr: continue
                if key not in en: issues.append(f'row {i}: unknown key {key}')
                elif eng and eng != en[key].strip():
                    issues.append(f'row {i}: English changed since export, skipped {key}')
                elif sorted(PH.findall(tr)) != sorted(PH.findall(en[key])):
                    issues.append(f'row {i}: placeholders differ in {key} '
                                  f'(need {" ".join(PH.findall(en[key])) or "none"})')
                else: ok[key] = tr
            found.setdefault(code, {}).update(ok)
            print(f'{code}: {len(ok)} accepted, {len(issues)} skipped ({os.path.basename(path)})')
            for msg in issues[:50]: print('   ', msg)
            if len(issues) > 50: print(f'    … {len(issues) - 50} more')
    if dry: print('dry run: nothing written'); return
    for code, rows in found.items():
        if not rows: continue
        folder = f'tool/translations/{code}'
        os.makedirs(folder, exist_ok=True)
        out = f'{folder}/imported.json'
        merged = json.load(open(out, encoding='utf-8')) if os.path.exists(out) else {}
        merged.update(rows)
        with open(out, 'w', encoding='utf-8') as fh:
            json.dump(dict(sorted(merged.items())), fh, ensure_ascii=False, indent=0)
            fh.write('\n')
        print(f'wrote {out} ({len(merged)} keys)')
    if seed and any(found.values()):
        subprocess.run([sys.executable, 'tool/seed_translations.py'], check=True)


if __name__ == '__main__':
    main()
