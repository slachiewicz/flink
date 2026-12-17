import hashlib, json, pathlib, platform, re, subprocess, sys, time
P = pathlib.Path
sha = lambda p: hashlib.sha256(P(p).read_bytes()).hexdigest()
model = 'OperatorEventFailure'
out = P('reports')
out.mkdir(exist_ok=True)
original, suppress, propagate, deferred, ordered = policies = 'ORIGINAL SUPPRESS_FAILED PROPAGATE_CAUSE DEFERRED_FAILOVER ORDERED'.split()
rows = []
def check(policy, prop, violation=False, mut='-', n=1, faults=False, restart=False, tolerant=False):
    key = ('' if mode=='all' else mode+'-') + f'{policy}-{prop}-{mut}-{n}-{int(faults)}{int(restart)}{int(tolerant)}'
    cfg, log = [out/(key+x) for x in ('.cfg','.log')]
    kind = 'PROPERTY' if prop in ('Progress','Recognition','General','PublishedCause','PublishedCauseBare','RecognitionByEvent','Publishes') else 'INVARIANT'
    constants = dict(Policy=policy, Mut=mut,N=n,Restart=restart,Faults=faults,Tolerant=tolerant)
    cfg.write_text('SPECIFICATION Spec\nCONSTANTS '+' '.join(k+' = '+(json.dumps(v) if isinstance(v,str) else str(v).upper()) for k,v in constants.items())+f'\n{kind} {prop}\n')
    cmd = f'java -Xmx512m -XX:+UseParallelGC -cp .build:tla2tools.jar tlc2.TLC -metadir states/{key}-{time.time_ns()} -workers 1 -fp 0 -seed 1 -deadlock -config {cfg} {model}'
    start = time.monotonic()
    with log.open('w') as f:
        try:
            rc = subprocess.run(cmd.split(),stdout=f,stderr=subprocess.STDOUT,timeout=90).returncode
        except subprocess.TimeoutExpired:
            rc = -1
    t = log.read_text()
    actual = 'inconclusive'
    if rc == 0 and 'Model checking completed. No error has been found.' in t:
        actual = 'verified'
    elif rc == 12 and kind == 'INVARIANT' and f'Invariant {prop} is violated' in t and 'State 2:' in t:
        actual = 'counterexample'
    elif rc == 13 and kind == 'PROPERTY' and ('Temporal properties were violated' in t or f'Action property {prop} is violated' in t) and 'State 2:' in t:
        actual = 'counterexample'
    elif rc == -1 or 'OutOfMemory' in t:
        actual = 'limit'
    elif 'Parsing or semantic analysis failed' in t:
        actual = 'invalid'
    markers = {'ack':'"ack"', 'unknown':'"unknown"', 'cp':'cp |-> "complete"',
               'stale':'attempt |-> 2', 'early':'early |-> TRUE',
               'ignore':'"required"', 'noTimer':'timer |-> TRUE','strip':'jm |-> "mask"'}
    if violation and actual == 'counterexample' and markers.get(mut,'') not in t.rsplit('State ',1)[-1] and markers.get(mut,'') not in t.split('State 1:')[-1]:
        actual = 'wrong trace'
    expected = 'counterexample' if violation else 'verified'
    def count(pattern):
        m = re.findall(pattern,t)
        return int(m[-1].replace(',','')) if m else None
    row = dict(constants=constants,property=prop,expected=expected,actual=actual,exit=rc,
        generated=count(r'([\d,]+) states generated'),distinct=count(r'([\d,]+) distinct states'),
        depth=count(r'search is (\d+)') or count(r'Progress\((\d+)\)'),seconds=round(time.monotonic()-start,3),command=cmd,
        config=sha(cfg),output=str(log),digest=sha(log),complete=actual=='verified',tool=t.splitlines()[:1])
    if actual == 'verified' and not (row['generated'] >= row['distinct'] > 0): raise ValueError(row)
    rows.append(row)
    print(key,actual,rc,'OK' if expected==actual else 'CHECK',flush=True)

mode = sys.argv[1]
if mode not in ('fast','all','mutations'): raise ValueError(mode)
if mode != 'mutations':
    for p in policies:
        check(p,'Cause',p not in (suppress,ordered))
        check(p,'Safe')
        check(p,'Publishes')
        if mode=='all':
            check(p,'Recognition',p==suppress)
            check(p,'RecognitionByEvent',True)
            check(p,'Safe',n=2,faults=True,restart=True)
            check(p,'Progress',faults=True,restart=True)
            check(p,'Safe',tolerant=True)
    if mode=='all':
        check(propagate,'PublishedCause')
        check(ordered,'PublishedCauseBare')
        check(propagate,'PublishedCauseBare',True)
        check(suppress,'OldEventFenced',faults=True,restart=True)
        check(original,'General',True)
        for w in ['NoGap','NoBlock','NoDrop','NoRecovery','NoPending','NoWaiting','NoAck','NoAbort','NoComplete']:
            check(suppress,w,True,faults=True,restart=True)
        check(suppress,'NoLate',faults=True,restart=True)
        check(suppress,'NoLate',True,'stale',faults=True,restart=True)
        check(suppress,'OldEventFenced',True,'stale',faults=True,restart=True)
if mode!='fast':
    check(original,'Recognition',True,'ignore')
    for m in ['unknown','ack','cp','early','stale']:
        check(original,'Safe',True,m,restart=True)
    check(ordered,'Cause',True,'strip')
    check(propagate,'PublishedCause',True,'strip')
    check(deferred,'Recognition',True,'noTimer')
    check(suppress,'Recognition',False,'clean')
    check(suppress,'Recognition',True,'strong')
    check(original,'Progress',True,'unfair')
    check(propagate,'Cause',False,'late')
manifest = dict(case='FLINK-40078',base='60d21c286de62ac4e5d3ed05dcdc323982dcfe8e',branch='ff24968ae2ea141ee7bf950e5c31911a81207141',
    environment=platform.platform(),python=platform.python_version(),java=subprocess.getoutput('java -version'),
    runtime='local FPSet substitution for RMI-restricted hosts; stock TLC repeated separately (stock/reports/all.json)',
    assumptions='README.md',java_replay='see java.log if separately executed',mutation_key='Mut',workers=1,hashes={str(p):sha(p) for p in [model+'.tla','run.py','local.py','source-mapping.json','tla2tools.jar',*P('.build').rglob('FPSet.class')]},runs=rows)
(out/(mode+'.json')).write_text(json.dumps(manifest,indent=2))
(out/(mode+'.md')).write_text('# FLINK-40078 bounded checks\n\nSee README for assumptions, Java evidence and limitations. Full constants and revisions in sibling JSON.\n\nRun | Expected | Actual | Generated | Distinct | Depth | Seconds\n---|---|---|---|---|---|---\n'+''.join(f"[{P(r['output']).stem}]({P(r['output']).name}) | "+' | '.join(str(r[k]) for k in ('expected','actual','generated','distinct','depth','seconds'))+'\n' for r in rows))
sys.exit(any(r['actual']!=r['expected'] for r in rows))
