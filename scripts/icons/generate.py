import re, math, sys, glob, os
W=os.path.dirname(os.path.abspath(__file__))
def tokens(d):
    for m in re.finditer(r'([MmLlHhVvCcSsQqTtAaZz])|(-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)', d):
        yield m.group(1) or float(m.group(2))
def arc(x1,y1,rx,ry,phi,fa,fs,x2,y2):
    if rx==0 or ry==0: return [('l',x2,y2)]
    rx,ry=abs(rx),abs(ry); p=math.radians(phi); cp,sp=math.cos(p),math.sin(p)
    dx,dy=(x1-x2)/2,(y1-y2)/2
    x1p=cp*dx+sp*dy; y1p=-sp*dx+cp*dy
    lam=x1p*x1p/(rx*rx)+y1p*y1p/(ry*ry)
    if lam>1: s=math.sqrt(lam); rx*=s; ry*=s
    num=rx*rx*ry*ry-rx*rx*y1p*y1p-ry*ry*x1p*x1p
    den=rx*rx*y1p*y1p+ry*ry*x1p*x1p
    co=math.sqrt(max(0,num/den)) if den else 0
    if fa==fs: co=-co
    cxp=co*rx*y1p/ry; cyp=-co*ry*x1p/rx
    cx=cp*cxp-sp*cyp+(x1+x2)/2; cy=sp*cxp+cp*cyp+(y1+y2)/2
    def ang(ux,uy,vx,vy):
        a=math.atan2(ux*vy-uy*vx, ux*vx+uy*vy); return a
    t1=ang(1,0,(x1p-cxp)/rx,(y1p-cyp)/ry)
    dt=ang((x1p-cxp)/rx,(y1p-cyp)/ry,(-x1p-cxp)/rx,(-y1p-cyp)/ry)
    if not fs and dt>0: dt-=2*math.pi
    if fs and dt<0: dt+=2*math.pi
    n=max(1,int(math.ceil(abs(dt)/(math.pi/2)-1e-9))); out=[]; d=dt/n
    k=4/3*math.tan(d/4)
    for i in range(n):
        a=t1+i*d; b=a+d
        def pt(t): return (cx+rx*math.cos(t)*cp-ry*math.sin(t)*sp, cy+rx*math.cos(t)*sp+ry*math.sin(t)*cp)
        def dv(t): return (-rx*math.sin(t)*cp-ry*math.cos(t)*sp, -rx*math.sin(t)*sp+ry*math.cos(t)*cp)
        p0=pt(a); p3=pt(b); d0=dv(a); d3=dv(b)
        out.append(('c',p0[0]+k*d0[0],p0[1]+k*d0[1],p3[0]-k*d3[0],p3[1]-k*d3[1],p3[0],p3[1]))
    return out
def parse(d):
    t=list(tokens(d)); i=0; x=y=sx=sy=0.0; segs=[]; cmd=None; pc=None; lastc=None; lastq=None
    def num():
        nonlocal i; v=t[i]; i+=1; return v
    while i<len(t):
        if isinstance(t[i],str): cmd=t[i]; i+=1
        elif cmd in 'Mm': cmd='L' if cmd=='M' else 'l'
        r=cmd.islower(); c=cmd.upper(); nc=nq=None
        if c=='Z': segs.append(('z',)); x,y=sx,sy
        elif c=='M':
            nx,ny=num(),num()
            if r: nx+=x; ny+=y
            x,y=nx,ny; sx,sy=x,y; segs.append(('m',x,y))
        elif c=='L':
            nx,ny=num(),num()
            if r: nx+=x; ny+=y
            x,y=nx,ny; segs.append(('l',x,y))
        elif c=='H':
            nx=num(); x=nx+x if r else nx; segs.append(('l',x,y))
        elif c=='V':
            ny=num(); y=ny+y if r else ny; segs.append(('l',x,y))
        elif c in 'CS':
            if c=='C': x1,y1=num(),num()
            x2,y2,nx,ny=num(),num(),num(),num()
            ox,oy=(x,y) if r else (0,0)
            if c=='C': x1+=ox; y1+=oy
            else: x1,y1=(2*x-lastc[0],2*y-lastc[1]) if lastc else (x,y)
            x2+=ox; y2+=oy; nx+=ox; ny+=oy
            segs.append(('c',x1,y1,x2,y2,nx,ny)); nc=(x2,y2); x,y=nx,ny
        elif c in 'QT':
            ox,oy=(x,y) if r else (0,0)
            if c=='Q': qx,qy=num()+ox,num()+oy
            else: qx,qy=(2*x-lastq[0],2*y-lastq[1]) if lastq else (x,y)
            nx,ny=num()+ox,num()+oy
            segs.append(('c',x+2/3*(qx-x),y+2/3*(qy-y),nx+2/3*(qx-nx),ny+2/3*(qy-ny),nx,ny)); nq=(qx,qy); x,y=nx,ny
        elif c=='A':
            rx,ry,phi,fa,fs,nx,ny=[num() for _ in range(7)]
            if r: nx+=x; ny+=y
            segs+=arc(x,y,rx,ry,phi,int(fa),int(fs),nx,ny); x,y=nx,ny
        lastc,lastq=nc,nq
    return segs
def camel(n):
    p=n.split('-'); return p[0]+''.join(s.capitalize() for s in p[1:])
icons=[]
for f in sorted(glob.glob(W+'/svg/*.svg')):
    base=os.path.basename(f)[:-4]; lib,name=base.split('-',1)
    s=open(f).read(); parts=[]
    for m in re.finditer(r'<path\b([^>]*)>',s,re.S):
        a=m.group(1); d=re.search(r'\bd="([^"]+)"',a,re.S).group(1)
        paint='stroke' if lib=='lucide' else ('evenOdd' if 'evenodd' in a else 'fill')
        parts.append((paint,parse(d)))
    icons.append((lib,name,parts))
def f(v):
    s=('%.3f'%v).rstrip('0').rstrip('.'); return s if s not in('-0','') else '0'
out=['// Generated from Heroicons (24px solid, MIT) SVG files. Do not edit by hand.',
'// Regenerate with scripts/generate-icons.py. Licences: docs/THIRD_PARTY.md.','',
'/// One drawable piece of an icon, in a 24 x 24 box. `ops` holds one letter per segment',
'/// (m move, l line, c cubic curve, z close); `values` holds their coordinates in order.',
'public struct QIconPart: Sendable {','    public enum Paint: Sendable { case fill, evenOdd, stroke }',
'    public let paint: Paint','    public let ops: String','    public let values: [Double]','}','',
'/// Every icon in the app. All of them are Heroicons (24px solid).',
'public enum QIcon: String, CaseIterable, Sendable {']
names=[camel(n) for _,n,_ in icons]
for i in range(0,len(names),6): out.append('    case '+', '.join(names[i:i+6]))
out+=['','    /// Side of the square the path data is drawn in.','    public static let box: Double = 24','',
'    public var parts: [QIconPart] {','        switch self {']
for (lib,n,parts) in icons: out.append(f'        case .{camel(n)}: return QIconPaths.{camel(n)}')
out+=['        }','    }','}','','enum QIconPaths {']
for (lib,n,parts) in icons:
    out.append(f'    static let {camel(n)}: [QIconPart] = [')
    for paint,segs in parts:
        ops=''.join(s[0] for s in segs); vals=[f(v) for s in segs for v in s[1:]]
        lines=[', '.join(vals[i:i+14]) for i in range(0,len(vals),14)]
        out.append(f'        QIconPart(paint: .{paint}, ops: "{ops}", values: [')
        out+=['            '+l+',' for l in lines]
        out.append('        ]),')
    out.append('    ]')
out.append('}')
open(sys.argv[1],'w').write('\n'.join(out)+'\n')
# sanity: bounds
for lib,n,parts in icons:
    xs=[v for _,segs in parts for s in segs for v in s[1::2]]; ys=[v for _,segs in parts for s in segs for v in s[2::2]]
    if min(xs+ys)<-1 or max(xs+ys)>25: print('OUT OF BOX',n,min(xs),max(xs),min(ys),max(ys))
print(len(icons),'icons')
