import hashlib, pathlib, urllib.request, os
paths = []
for line in pathlib.Path('java/classpath.lock').read_text().splitlines():
    digest, name = line.split()
    p = pathlib.Path.home()/'.m2/repository'/name
    if not p.exists():
        p = pathlib.Path('.build/maven')/name
        if not p.exists():
            p.parent.mkdir(parents=True,exist_ok=True)
            data = urllib.request.urlopen('https://repo.maven.apache.org/maven2/'+name,timeout=60).read()
            if hashlib.sha256(data).hexdigest()!=digest: raise ValueError(name)
            p.write_bytes(data)
    if hashlib.sha256(p.read_bytes()).hexdigest()!=digest: raise ValueError(name)
    paths.append(str(p.absolute()))
print(os.pathsep.join(paths))
