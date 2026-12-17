from pathlib import Path
import json, hashlib, re, sys, urllib.request
mapping = json.loads(Path('source-mapping.json').read_text())
for item in mapping:
    rev, path = item['revision'], item['path']
    if not re.fullmatch('[a-f0-9]{40}', rev): raise ValueError(rev)
    p = Path('.src')/rev/path
    if not p.exists() or '--remote' in sys.argv:
        repository = item.get('repository', 'https://raw.githubusercontent.com/slachiewicz/flink')
        url = f'{repository}/{rev}/{path}'
        data = urllib.request.urlopen(url,timeout=45).read()
        if hashlib.sha256(data).hexdigest()!=item['sha256']: raise ValueError(url)
        if not p.exists():
            p.parent.mkdir(parents=True,exist_ok=True)
            p.write_bytes(data)
    if hashlib.sha256(p.read_bytes()).hexdigest()!=item['sha256']: raise ValueError(p)
    for name, line in item['methods'].items():
        if not re.search(r'\b'+name+r'\s*\(',p.read_text().splitlines()[line-1]): raise ValueError(name)
print(len(mapping),'source snapshots checked')
