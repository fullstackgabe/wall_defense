import zlib, struct
def read(path):
    d=open(path,'rb').read(); assert d[:8]==b'\x89PNG\r\n\x1a\n'
    i=8; idat=b''; plte=None; trns=None
    while i<len(d):
        n=struct.unpack('>I',d[i:i+4])[0]; t=d[i+4:i+8]; c=d[i+8:i+8+n]; i+=12+n
        if t==b'IHDR': w,h,bd,ct,_,_,il=struct.unpack('>IIBBBBB',c)
        elif t==b'PLTE': plte=c
        elif t==b'tRNS': trns=c
        elif t==b'IDAT': idat+=c
    assert bd==8 and il==0, (bd,il)
    ch={6:4,2:3,3:1,0:1,4:2}[ct]; raw=zlib.decompress(idat); s=w*ch; out=[]; prev=bytearray(s); p=0
    for y in range(h):
        f=raw[p]; line=bytearray(raw[p+1:p+1+s]); p+=1+s
        for x in range(s):
            a=line[x-ch] if x>=ch else 0; b=prev[x]; cc=prev[x-ch] if x>=ch else 0
            if f==1: line[x]=(line[x]+a)&255
            elif f==2: line[x]=(line[x]+b)&255
            elif f==3: line[x]=(line[x]+(a+b)//2)&255
            elif f==4:
                pp=a+b-cc; pa,pb,pc=abs(pp-a),abs(pp-b),abs(pp-cc)
                line[x]=(line[x]+(a if pa<=pb and pa<=pc else b if pb<=pc else cc))&255
        prev=line
        for x in range(w):
            q=line[x*ch:(x+1)*ch]
            if ct==6: out.append(tuple(q))
            elif ct==2: out.append((*q,255))
            elif ct==3: k=q[0]; out.append((plte[3*k],plte[3*k+1],plte[3*k+2], trns[k] if trns and k<len(trns) else 255))
            elif ct==0: out.append((q[0],)*3+(255,))
            elif ct==4: out.append((q[0],)*3+(q[1],))
    return w,h,out
def write(path,w,h,px):
    raw=b''.join(b'\x00'+bytes(sum((list(px[y*w+x]) for x in range(w)),[])) for y in range(h))
    ck=lambda t,c: struct.pack('>I',len(c))+t+c+struct.pack('>I',zlib.crc32(t+c))
    open(path,'wb').write(b'\x89PNG\r\n\x1a\n'+ck(b'IHDR',struct.pack('>IIBBBBB',w,h,8,6,0,0,0))+ck(b'IDAT',zlib.compress(raw,9))+ck(b'IEND',b''))
