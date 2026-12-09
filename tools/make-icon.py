"""Draws icon/MacroBuddy_icon.svg (reuses the filters and gradients of Trainer Buddy's icon).

    python3 tools/make-icon.py [path/to/TrainerBuddy_icon.svg]
    then render: Playwright screenshot of the SVG at 512x512 -> icon/MacroBuddy_icon_512.png
    and: convert icon/MacroBuddy_icon_512.png -resize 128x128 -alpha on -depth 8 -define tga:rle=false -flip icon.tga
"""
import os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "..", "trainer-buddy", "icon", "TrainerBuddy_icon.svg")
src=open(SRC).read()
head=src[:src.index('</defs>')]
tail=src[src.index('<!-- grain over everything -->'):]
extra='''
    <linearGradient id="keytop" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#fdfbf3"/><stop offset="0.55" stop-color="#e6e0cf"/><stop offset="1" stop-color="#b9b199"/>
    </linearGradient>
    <linearGradient id="keyside" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#b3ab93"/><stop offset="1" stop-color="#5d5744"/>
    </linearGradient>
    <radialGradient id="keydish" cx="0.5" cy="0.4" r="0.7">
      <stop offset="0" stop-color="#fff" stop-opacity="0.3"/><stop offset="1" stop-color="#000" stop-opacity="0.14"/>
    </radialGradient>
'''
def key(cx,cy,w,h,legend=None,big=False):
    x=cx-w/2; y=cy-h/2; r=int(w*0.2)
    o=''
    if big:
        o+=f'<rect x="{x-8}" y="{y+22}" width="{w+16}" height="{h+16}" rx="{r+6}" fill="#000" opacity="0.6" filter="url(#shadow)" transform="translate(10 16)"/>\n'
    sd=34 if big else 26
    o+=f'<rect x="{x-5}" y="{y+sd}" width="{w+10}" height="{h}" rx="{r+4}" fill="url(#keyside)" stroke="#1d1a10" stroke-width="5"/>\n'
    o+=f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="url(#keytop)" stroke="#1d1a10" stroke-width="5"/>\n'
    o+=f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="#000" filter="url(#stain)" opacity="0.2"/>\n'
    o+=f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="#000" filter="url(#scuff)" opacity="0.18"/>\n'
    o+=f'<rect x="{x+16}" y="{y+16}" width="{w-32}" height="{h-32}" rx="{r-8}" fill="url(#keydish)" stroke="#8d8570" stroke-width="2.5" opacity="0.9"/>\n'
    o+=f'<path d="M{x+8} {y+8} L{x+w*0.6} {y+8} L{x+8} {y+h*0.5} Z" fill="#fff" opacity="0.28"/>\n'
    return o+(legend or '')
def dash(cx,cy,l=34):
    return f'<path d="M{cx-l/2} {cy} L{cx+l/2} {cy}" stroke="#4a463a" stroke-width="8" stroke-linecap="round" opacity="0.6"/>\n'
def dots(cx,cy):
    return f'<circle cx="{cx-12}" cy="{cy}" r="5" fill="#4a463a" opacity="0.6"/><circle cx="{cx+12}" cy="{cy}" r="5" fill="#4a463a" opacity="0.6"/>\n'
PX,PY=214,246
OFF={-1:72,0:0,1:-58}
keys=''
for ry in (-1,0,1):
    for rx in (-2,-1,0,1,2):
        if (rx,ry)==(0,0): continue
        cx=256+rx*PX+OFF[ry]; cy=236+ry*PY
        keys+=key(cx,cy,196,206)
keys+=key(256,236,196,206,big=True)
eyes='''
      <g transform="translate(0 -26)">
      <ellipse cx="212" cy="248" rx="31" ry="38" fill="url(#eyew)" stroke="#1d1a10" stroke-width="5"/>
      <ellipse cx="300" cy="248" rx="31" ry="38" fill="url(#eyew)" stroke="#1d1a10" stroke-width="5"/>
      <circle cx="219" cy="256" r="15" fill="url(#iris)"/><circle cx="307" cy="256" r="15" fill="url(#iris)"/>
      <g fill="none" stroke-linecap="round" filter="url(#fuzz)">
        <path d="M182 195 Q211 174 240 190 M272 190 Q301 174 330 195" stroke="#0e0c06" stroke-width="17" opacity="0.5" transform="translate(0 3)"/>
        <path d="M182 195 Q211 174 240 190 M272 190 Q301 174 330 195" stroke="#1d1a10" stroke-width="16"/>
        <path d="M182 195 Q211 174 240 190 M272 190 Q301 174 330 195" stroke="#7a7360" stroke-width="9"/>
        <path d="M182 195 Q211 174 240 190 M272 190 Q301 174 330 195" stroke="#cfc8b2" stroke-width="3" transform="translate(0 -2)" opacity="0.85"/>
      </g>
      <circle cx="226" cy="248" r="5.5" fill="#fff"/><circle cx="307" cy="248" r="5.5" fill="#fff"/>
      </g>'''
svg=head+extra+'''
  </defs>

  <g clip-path="url(#sq)">
    <rect width="512" height="512" fill="url(#bg)"/>
    <rect width="512" height="512" filter="url(#mottle)" opacity="0.55"/>
    <g transform="rotate(-6 256 256)" filter="url(#rough)">
'''+keys+'''    </g>
    <g transform="rotate(-6 256 256)">'''+eyes+'''
    </g>

    '''+tail
open(os.path.join(ROOT, 'icon', 'MacroBuddy_icon.svg'),'w').write(svg)
