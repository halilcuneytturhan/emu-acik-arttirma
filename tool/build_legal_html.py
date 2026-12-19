"""lib/legal/legal_texts.dart -> docs/privacy.html, docs/terms.html (site reposuna kopyalanır)."""
import html, re, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
src = (root / 'lib/legal/legal_texts.dart').read_text(encoding='utf-8')
STR = r"'((?:[^'\\]|\\.)*)'"

def unq(s):
    return s.replace("\\'", "'").replace('\\n', '\n').replace('\\$', '$')

def doc(name):
    m = re.search(r'const LegalDocument ' + name + r' = LegalDocument\((.*?)\n\);', src, re.S)
    body = m.group(1)
    title = unq(re.search(r'title:\s*' + STR, body).group(1))
    version = unq(re.search(r'version:\s*' + STR, body).group(1))
    secs = re.findall(r'\(\s*' + STR + r',\s*' + STR + r',?\s*\)', body, re.S)
    out = []
    for t, b in secs:
        parts, items = [], []
        for para in unq(b).split('\n\n'):
            if para.startswith('• '):
                items.append(f'<li>{html.escape(para[2:])}</li>')
                continue
            if items:
                parts.append('<ul>' + ''.join(items) + '</ul>'); items = []
            parts.append(f'<p>{html.escape(para)}</p>')
        if items:
            parts.append('<ul>' + ''.join(items) + '</ul>')
        out.append(f'  <section><h2>{html.escape(unq(t))}</h2>{"".join(parts)}</section>')
    return title, version, '\n'.join(out)

PAGE = '''<!doctype html>
<html lang="tr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{t}</title>
<style>
  :root {{ --bg:#14110d; --card:#1f1a14; --text:#f3ead8; --muted:#b4a68c; --accent:#e9b949; }}
  body {{ margin:0; background:var(--bg); color:var(--text); font:16px/1.6 -apple-system, "Segoe UI", Roboto, sans-serif; }}
  main {{ max-width:720px; margin:0 auto; padding:32px 16px 48px; }}
  h1 {{ color:var(--accent); font-size:26px; line-height:1.25; margin:0 0 4px; }}
  .date {{ color:var(--muted); font-size:14px; margin-bottom:24px; }}
  section {{ background:var(--card); border-radius:14px; padding:16px 18px; margin-bottom:12px; }}
  h2 {{ color:var(--accent); font-size:17px; margin:0 0 6px; }}
  p {{ margin:0 0 8px; }} p:last-child {{ margin-bottom:0; }}
  ul {{ margin:0 0 8px; padding-left:20px; }} li {{ margin:6px 0; }}
  p, li {{ overflow-wrap:anywhere; }}
  a {{ color:var(--accent); }}
</style>
</head>
<body>
<main>
  <h1>{t}</h1>
  <div class="date">{v}</div>
{s}
</main>
</body>
</html>
'''

for name, fn in [('privacyPolicy', 'privacy.html'), ('termsOfUse', 'terms.html')]:
    t, v, s = doc(name)
    assert s, name
    (root / 'docs' / fn).write_text(PAGE.format(t=html.escape(t), v=html.escape(v), s=s), encoding='utf-8')
    print(fn, s.count('<section>'), 'bölüm')
