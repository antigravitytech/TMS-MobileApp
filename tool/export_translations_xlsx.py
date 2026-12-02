#!/usr/bin/env python3
"""Exports untranslated strings to an Excel workbook for translators.

One sheet per language: Key, English, Translation (empty). Keys already
translated in assets/translations/<code>.json, and text that stays the same
in every language (brand names, placeholders only), are left out.
Written without third-party packages.

Usage: python3 tool/export_translations_xlsx.py [out.xlsx]
"""
import json, os, re, sys, zipfile
from xml.sax.saxutils import escape

OUT = sys.argv[1] if len(sys.argv) > 1 else 'tool/translations/export/missing_translations.xlsx'
LANGS = [('ha', 'Hausa'), ('yo', 'Yoruba'), ('ig', 'Igbo'), ('pcm', 'Nigerian Pidgin'),
         ('ff', 'Fulfulde'), ('kr', 'Kanuri'), ('tiv', 'Tiv'), ('efi', 'Efik'),
         ('ibb', 'Ibibio'), ('bin', 'Edo'), ('urh', 'Urhobo'), ('ijc', 'Izon (Ijaw)'),
         ('nup', 'Nupe'), ('idu', 'Idoma'), ('kcg', 'Tyap'), ('gbr', 'Gbagyi')]
KEEP = {'Sabi', 'Pipu', 'Sabi Pipu', 'Sabi Pipu TMS', 'PDF', 'POS', 'Google',
        'Microsoft', 'English', 'VAT (%)', 'Mile 12', 'Shoprite', 'Acme Group'}

def flat(d, p=''):
    for k, v in d.items():
        if isinstance(v, dict): yield from flat(v, p + k + '.')
        else: yield p + k, v

def neutral(v):
    rest = re.sub(r'\{\w*\}|[\s·×°%/\-—()]|\d', '', v)
    return v in KEEP or len(rest) <= 1

def cell(ref, text, style=0):
    s = f' s="{style}"' if style else ''
    return (f'<c r="{ref}" t="inlineStr"{s}><is><t xml:space="preserve">'
            f'{escape(text)}</t></is></c>')

def sheet(rows):
    body = ''.join(
        f'<row r="{i}">' + ''.join(cell(f'{c}{i}', t, 1 if i == 1 else 2)
                                   for c, t in zip('ABC', r)) + '</row>'
        for i, r in enumerate(rows, 1))
    return ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" '
            'activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>'
            '<cols><col min="1" max="1" width="48" customWidth="1"/>'
            '<col min="2" max="3" width="60" customWidth="1"/></cols>'
            f'<sheetData>{body}</sheetData>'
            f'<autoFilter ref="A1:C{len(rows)}"/></worksheet>')

en = dict(flat(json.load(open('assets/translations/en.json', encoding='utf-8'))))
sheets = []
for code, name in LANGS:
    path = f'assets/translations/{code}.json'
    have = dict(flat(json.load(open(path, encoding='utf-8')))) if os.path.exists(path) else {}
    rows = [('Key', 'English', f'{name} ({code})')]
    rows += [(k, v, '') for k, v in en.items() if k not in have and v and not neutral(v)]
    sheets.append((f'{name} ({code})'[:31], rows))
    print(f'{code}: {len(rows) - 1} strings')

NS = 'http://schemas.openxmlformats.org/'
os.makedirs(os.path.dirname(OUT) or '.', exist_ok=True)
with zipfile.ZipFile(OUT, 'w', zipfile.ZIP_DEFLATED) as z:
    z.writestr('[Content_Types].xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        f'<Types xmlns="{NS}package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        + ''.join(f'<Override PartName="/xl/worksheets/sheet{i}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
                  for i in range(1, len(sheets) + 1)) + '</Types>')
    z.writestr('_rels/.rels',
        f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="{NS}package/2006/relationships">'
        f'<Relationship Id="rId1" Type="{NS}officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>')
    z.writestr('xl/workbook.xml',
        f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="{NS}spreadsheetml/2006/main" '
        f'xmlns:r="{NS}officeDocument/2006/relationships"><sheets>'
        + ''.join(f'<sheet name="{escape(n)}" sheetId="{i}" r:id="rId{i}"/>' for i, (n, _) in enumerate(sheets, 1))
        + '</sheets>'
        + '<definedNames>' + ''.join(
            f'<definedName name="_xlnm._FilterDatabase" localSheetId="{i}" hidden="1">\'{escape(n)}\'!$A$1:$C${len(r)}</definedName>'
            for i, (n, r) in enumerate(sheets)) + '</definedNames></workbook>')
    z.writestr('xl/_rels/workbook.xml.rels',
        f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="{NS}package/2006/relationships">'
        + ''.join(f'<Relationship Id="rId{i}" Type="{NS}officeDocument/2006/relationships/worksheet" Target="worksheets/sheet{i}.xml"/>'
                  for i in range(1, len(sheets) + 1))
        + f'<Relationship Id="rId{len(sheets) + 1}" Type="{NS}officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>')
    z.writestr('xl/styles.xml',
        f'<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="{NS}spreadsheetml/2006/main">'
        '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
        '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
        '<fill><patternFill patternType="solid"><fgColor rgb="FFE8E6FB"/></patternFill></fill></fills>'
        '<borders count="1"><border/></borders><cellStyleXfs count="1"><xf/></cellStyleXfs>'
        '<cellXfs count="3"><xf/><xf fontId="1" fillId="2" applyFont="1" applyFill="1"/>'
        '<xf applyAlignment="1"><alignment wrapText="1" vertical="top"/></xf></cellXfs></styleSheet>')
    for i, (_, rows) in enumerate(sheets, 1):
        z.writestr(f'xl/worksheets/sheet{i}.xml', sheet(rows))
print('wrote', OUT)
