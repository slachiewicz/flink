"""Single-process only. Remove unused RMI export from FPSet constructor."""
import zipfile, pathlib
p = pathlib.Path('.build/tlc2/tool/fp/FPSet.class')
p.parent.mkdir(parents=True, exist_ok=True)
data = zipfile.ZipFile('tla2tools.jar').read('tlc2/tool/fp/FPSet.class')
def utf(s):
    return len(s).to_bytes(2,'big') + s
old = utf(b'java/rmi/server/UnicastRemoteObject')
assert data.count(old) == 1
p.write_bytes(data.replace(old, utf(b'java/lang/Object')))
