#!/usr/bin/env python3
"""Seeds mobile catalogs from the web sample's draft translations.

A mobile key gets a translation only when its English text matches a web
English string exactly (ignoring whitespace and case) and both sides use the
same named placeholders. Everything else is left out, so easy_localization
falls back to English for it. Plural groups are kept whole or dropped.

Hand translations live in tool/translations/<code>/*.json as flat
`{"dotted.key": "text"}` maps. They fill keys the web drafts leave out and
pass the same placeholder check, so rerunning keeps them. Translator
imports in imported.json (from tool/import_translations_xlsx.py) win over
the web drafts, which win over the other hand-drafted files.

Usage: python3 tool/seed_translations.py [web_locales_dir]
"""
import json, os, re, sys
from collections import OrderedDict

WEB = sys.argv[1] if len(sys.argv) > 1 else 'web_sample/web/src/i18n/locales'
OUT = 'assets/translations'
PLURAL = {'zero', 'one', 'two', 'few', 'many', 'other'}
PH = re.compile(r'\{\{\s*(\w+)\s*\}\}|\{(\w+)\}')

def flat(d, p=''):
    for k, v in d.items():
        if isinstance(v, dict): yield from flat(v, p + k + '.')
        elif isinstance(v, str): yield p + k, v

def web(code):
    out = {}
    for f in sorted(os.listdir(f'{WEB}/{code}')):
        if f.endswith('.json'):
            with open(f'{WEB}/{code}/{f}', encoding='utf-8') as fh:
                for k, v in flat(json.load(fh)): out[f'{f}:{k}'] = v
    return out

to_mobile = lambda s: PH.sub(lambda m: '{%s}' % (m.group(1) or m.group(2)), s)
norm = lambda s: re.sub(r'\s+', ' ', to_mobile(s).strip()).lower()
names = lambda s: sorted(m.group(1) or m.group(2) for m in PH.finditer(s))

def build(node, lookup, drafts, imported, path=''):
    out = OrderedDict()
    for k, v in node.items():
        if isinstance(v, dict):
            sub = build(v, lookup, drafts, imported, f'{path}{k}.')
            whole = set(v) <= PLURAL and len(sub) != len(v)
            if sub and not whole: out[k] = sub
        else:
            key = path + k
            t = imported.get(key) or lookup.get(norm(v)) or drafts.get(key)
            if t and names(t) == names(v) and t.strip() != v.strip():
                out[k] = to_mobile(t)
    return out

with open(f'{OUT}/en.json', encoding='utf-8') as fh:
    en = json.load(fh, object_pairs_hook=OrderedDict)
web_en = web('en')
total = sum(1 for _ in flat(en))
for code in sorted(os.listdir(WEB)):
    if code == 'en': continue
    target, lookup = web(code), {}
    for k, v in web_en.items():
        if k in target and target[k].strip(): lookup.setdefault(norm(v), target[k])
    drafts, imported = {}, {}
    folder = f'tool/translations/{code}'
    if os.path.isdir(folder):
        for f in sorted(os.listdir(folder)):
            if f.endswith('.json'):
                with open(f'{folder}/{f}', encoding='utf-8') as fh:
                    (imported if f == 'imported.json' else drafts).update(json.load(fh))
    cat = build(en, lookup, drafts, imported)
    with open(f'{OUT}/{code}.json', 'w', encoding='utf-8') as fh:
        json.dump(cat, fh, ensure_ascii=False, indent=2); fh.write('\n')
    print(f'{code}: {sum(1 for _ in flat(cat))}/{total} keys translated')
