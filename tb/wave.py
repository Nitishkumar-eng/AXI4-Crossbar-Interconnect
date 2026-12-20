"""Render accepted transfers rather than raw VALID levels."""
from pathlib import Path
rows = Path('build/events.txt').read_text().splitlines()
names = ['S0 · AW','S1 · AW','M0 · W','M0 · AW','S0 · B','S1 · B','M0 · AR','S0 · R','S1 · R']
assert all(len(row)==len(names) for row in rows)
w = 132+44*len(rows)
svg = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} 405" width="{w}" height="405">',
       '<rect width="100%" height="100%" rx="12" fill="#101e32"/>',
       '<g fill="#def1ff" font-family="monospace" font-size="14">',
       '<text x="20" y="31" font-size="18">Target 0 contention  /  accepted transfers</text>',
       '<text x="20" y="65">Cycle</text>']
for j in range(len(rows)):
    x = 114+j*44
    svg.append(f'<text x="{x+22}" y="65" text-anchor="middle">{j}</text>')
    svg.append(f'<path d="M{x} 73v290" stroke="#30435b"/>')
for i,name in enumerate(names):
    y = 98+i*32
    color = '#66dec9' if i<6 else '#8dbffa'
    svg.append(f'<text x="20" y="{y-3}">{name}</text>')
    path = f'M114 {y}'
    for row in rows:
        path += 'v-18h44v18' if row[i]=='1' else 'h44'
    svg.append(f'<path d="{path}" fill="none" stroke="{color}" stroke-width="2"/>')
svg.append('<text x="20" y="388">Seed 17   /   Two beats per burst   /   High = VALID and READY</text></g></svg>')
Path('build/wave.svg').write_text('\n'.join(svg)+'\n')
