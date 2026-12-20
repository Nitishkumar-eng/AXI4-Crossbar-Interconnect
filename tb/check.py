"""Drive Icarus over stdin and check handshakes independently of RTL state."""
import os
import random
import shlex
import subprocess
from collections import Counter
from pathlib import Path
from ports import INPUTS, OUTPUTS

FIELDS = dict(aw="id addr len size burst prot", ar="id addr len size burst prot",
              w="data strb last", b="id resp", r="id resp last data")
PORTS = range(2)


def cycle(sim, pins):
    word = 0
    for name, width in INPUTS:
        for i in (1, 0):
            word = (word << width) | pins.get((name, i), 0)
    print(hex(word)[2:], file=sim.stdin, flush=True)
    line = sim.stdout.readline()
    while line.startswith("VCD"):
        line = sim.stdout.readline()
    assert line.startswith("@"), line
    bits = line[1:].strip()
    for name, width in OUTPUTS:
        for i in (1, 0):
            field, bits = bits[:width], bits[width:]
            pins[name, i] = int(field, 2) if set(field) <= set('01') else None
            if name.endswith(("valid", "ready")):
                assert pins[name, i] is not None, name
    assert not bits


def run(seed):
    rng = random.Random(seed)
    cmd = shlex.split(os.getenv("VVP", "vvp")) + ["build/sim"]
    if seed == 17:
        cmd.append("+trace")
    sim = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    stats = Counter()
    turn = Counter()
    trace = []
    held = {}
    for batch in range(64):
        # Both initiators launch a read and a write. Reuse the same ID deliberately.
        address, writes, replies, queues = {}, {}, {}, {}
        for ch in ("aw", "ar"):
            for t in PORTS:
                queues[ch,t] = []
            for i in PORTS:
                t = [0,0,1,1,i,1-i,0,1][batch] if batch < 8 else rng.randrange(2)
                n = [2,1,4,3,8,256,2,2][batch] if batch < 8 else rng.randint(1,16)
                mode = 'ok' if batch < 6 else ('cross' if batch == 6 else
                       rng.choice(['ok']*10 + ['miss','cross','size','burst','align','slave']))
                offset = 4096-4*n if batch == 5 else 0
                if mode == 'cross':
                    offset, n = 4092, max(n,2)
                addr = (t<<28) | (i<<24) | (batch<<12) | offset
                if mode == 'miss':
                    addr |= 1<<31
                if mode == 'align':
                    addr += 1
                ident = batch % 16
                address[ch,i] = (ident,addr,n-1,1 if mode=='size' else 2,
                                 0 if mode=='burst' else 1,rng.randrange(8))
                code = {'ok':0, 'slave':2}.get(mode,3)
                if code != 3:
                    queues[ch,t].append(i)
                else:
                    stats["decerr"] += 1
                if ch == 'aw':
                    writes[i] = [(rng.getrandbits(32),rng.randrange(16),int(j==n-1))
                                 for j in range(n)]
                    replies['b',i] = [(ident,code)]
                else:
                    replies['r',i] = [(ident,code,int(j==n-1),0 if code==3 else addr+4*j)
                                      for j in range(n)]
            for t in PORTS:
                q = queues[ch,t]
                if len(q)==2:
                    stats["ties"] += 1
                    q.sort(key=lambda i: i!=turn[ch,t])
                if q:
                    turn[ch,t] = 1-q[-1]

        accepted, issued, done = set(), set(), set()
        win, wout, sent, recv = Counter(), Counter(), Counter(), Counter()
        live = set()
        for tick in range(5000):
            p = {}
            def drive(port, ch, i, values):
                p[port+ch+'valid',i] = 1
                for field, value in zip(FIELDS[ch].split(),values):
                    p[port+ch+field,i] = value

            for i in PORTS:
                for ch in ('aw','ar'):
                    if (ch,i) not in accepted and not (batch==4 and ch=='aw' and tick<3):
                        drive('s_',ch,i,address[ch,i])
                if win[i]<len(writes[i]):
                    drive('s_','w',i,writes[i][win[i]])
                for ch in ('b','r'):
                    p['s_'+ch+'ready',i] = int(rng.random()<0.65)
            for t in PORTS:
                for ch,ret in [('aw','b'),('ar','r')]:
                    q = queues[ch,t]
                    if not q:
                        continue
                    i = q[0]
                    if (ch,i) not in issued:
                        p['m_'+ch+'ready',t] = int(rng.random()<0.7)
                    if ch=='aw':
                        # First batch waits for a W transfer before accepting AW.
                        if batch==0 and not wout[i]:
                            p['m_awready',t] = 0
                        p['m_wready',t] = int(rng.random()<0.6)
                    if (ch,i) in issued and (ch=='ar' or wout[i]==len(writes[i])):
                        if sent[ret,i]<len(replies[ret,i]):
                            if rng.random()<0.8:
                                live.add((ret,i))
                            if (ret,i) in live:
                                drive('m_',ret,t,replies[ret,i][sent[ret,i]])
            cycle(sim,p)
            fired = set()
            for port in ('s_','m_'):
                for ch in FIELDS:
                    for j in PORTS:
                        key = port+ch,j
                        valid = p.get((port+ch+'valid',j),0)
                        payload = tuple(p.get((port+ch+f,j)) for f in FIELDS[ch].split())
                        if key in held:
                            assert valid and held.pop(key)==payload, ("unstable",key,batch,tick)
                        if not valid:
                            continue
                        if not p.get((port+ch+'ready',j),0):
                            held[key] = payload
                            stats['stalls'] += 1
                            continue
                        fired.add(key)
                        if port=='s_':
                            if ch in ('aw','ar'):
                                accepted.add((ch,j))
                            elif ch=='w':
                                win[j] += 1
                            else:
                                assert payload == replies[ch,j][recv[ch,j]], (key,batch,tick,payload)
                                recv[ch,j] += 1
                                if recv[ch,j]==len(replies[ch,j]):
                                    assert (ch,j) not in done
                                    assert ('aw' if ch=='b' else 'ar',j) in accepted
                                    if ch=='b':
                                        assert win[j]==len(writes[j])
                                    done.add((ch,j))
                                    stats['bursts'] += 1
                            if ch in ('w','r'):
                                stats['beats'] += 1
                        else:
                            a = 'aw' if ch in ('aw','w','b') else 'ar'
                            assert queues[a,j], ("unexpected target",key,batch,tick)
                            i = queues[a,j][0]
                            assert (a,i) in accepted
                            if ch in ('aw','ar'):
                                assert (ch,i) not in issued and payload==address[ch,i], (key,batch,tick,payload)
                                issued.add((ch,i))
                            elif ch=='w':
                                assert payload==writes[i][wout[i]]
                                wout[i] += 1
                            else:
                                live.remove((ch,i))
                                sent[ch,i] += 1
                                if sent[ch,i]==len(replies[ch,i]):
                                    queues[a,j].pop(0)
            stats['cycles'] += 1
            if ('m_w',0) in fired and ('m_w',1) in fired:
                stats['dual_w'] += 1
            if seed==17 and batch==0:
                trace.append([int(k in fired) for k in [('s_aw',0),('s_aw',1),('m_w',0),
                             ('m_aw',0),('s_b',0),('s_b',1),('m_ar',0),('s_r',0),('s_r',1)]])
            if len(done)==4:
                assert not any(queues.values()) and not held
                break
        else:
            raise RuntimeError(("timeout",seed,batch))
    sim.stdin.close()
    assert sim.wait(timeout=5)==0 and stats['dual_w']>0
    if trace:
        Path("build/events.txt").write_text(''.join(''.join(map(str,row))+'\n' for row in trace))
    print("PASS",seed,*(f"{k}={v}" for k,v in sorted(stats.items())))


if __name__ == '__main__':
    for seed in (17,2027,65537):
        run(seed)
