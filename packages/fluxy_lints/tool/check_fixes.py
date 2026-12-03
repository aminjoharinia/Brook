# Prints the fluxy_lints diagnostics and quick fixes the Dart analysis server
# offers for one file, by talking LSP to `dart language-server`.
# analyzer_testing has no helpers for plugin fixes; this is how they are checked.
#
# Usage: python3 tool/check_fixes.py <app-dir> <file relative to it>
# The app enables the plugin (plugins: fluxy_lints: path: ...) in its
# analysis_options.yaml.
import json, subprocess, sys, os, threading, queue, time
root = sys.argv[1]; file = os.path.join(root, sys.argv[2])
p = subprocess.Popen(['dart', 'language-server', '--protocol=lsp'], cwd=root,
                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
q = queue.Queue()
def reader():
    while True:
        h = {}
        while True:
            line = p.stdout.readline()
            if not line: return
            line = line.decode().strip()
            if not line: break
            k, v = line.split(':', 1); h[k.lower()] = v.strip()
        body = p.stdout.read(int(h['content-length']))
        q.put(json.loads(body))
threading.Thread(target=reader, daemon=True).start()
nid = [0]
def send(method, params, notify=False):
    msg = {'jsonrpc': '2.0', 'method': method, 'params': params}
    if not notify: nid[0] += 1; msg['id'] = nid[0]
    b = json.dumps(msg).encode()
    p.stdin.write(b'Content-Length: %d\r\n\r\n' % len(b) + b); p.stdin.flush()
    return msg.get('id')
def wait(pred, timeout=120):
    end = time.time() + timeout
    while time.time() < end:
        try: m = q.get(timeout=1)
        except queue.Empty: continue
        if m.get('method') in ('window/workDoneProgress/create', 'client/registerCapability', 'workspace/configuration') and 'id' in m:
            res = [{}] if m['method'] == 'workspace/configuration' else None
            b = json.dumps({'jsonrpc': '2.0', 'id': m['id'], 'result': res}).encode()
            p.stdin.write(b'Content-Length: %d\r\n\r\n' % len(b) + b); p.stdin.flush(); continue
        if pred(m): return m
    raise SystemExit('timeout')
uri = 'file://' + file
i = send('initialize', {'processId': os.getpid(), 'rootUri': 'file://' + root,
    'capabilities': {'textDocument': {'codeAction': {'codeActionLiteralSupport': {'codeActionKind': {'valueSet': ['quickfix']}}}}}})
wait(lambda m: m.get('id') == i)
send('initialized', {}, notify=True)
text = open(file).read()
send('textDocument/didOpen', {'textDocument': {'uri': uri, 'languageId': 'dart', 'version': 1, 'text': text}}, notify=True)
diags = []
end = time.time() + 90
while time.time() < end:
    m = wait(lambda m: m.get('method') == 'textDocument/publishDiagnostics' and m['params']['uri'] == uri, timeout=90)
    diags = [d for d in m['params']['diagnostics'] if 'fluxy' in str(d.get('code'))]
    if diags: break
print('diagnostics:', [(d['code'], d['range']['start']['line'] + 1, d['message'][:40]) for d in diags])
for d in diags:
    i = send('textDocument/codeAction', {'textDocument': {'uri': uri}, 'range': d['range'], 'context': {'diagnostics': [d]}})
    r = wait(lambda m: m.get('id') == i)
    for a in r.get('result') or []:
        edits = []
        for ch in (a.get('edit') or {}).get('documentChanges', []) or []:
            edits += [e['newText'] for e in ch.get('edits', [])]
        for _, es in ((a.get('edit') or {}).get('changes') or {}).items():
            edits += [e['newText'] for e in es]
        if 'onDispose' in a['title'] or edits: print(' line', d['range']['start']['line'] + 1, '->', a['title'], edits)
send('shutdown', {}); p.kill()
