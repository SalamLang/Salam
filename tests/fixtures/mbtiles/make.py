import sqlite3, zlib, struct, gzip, sys, hashlib, os
def png(w,h,rgb):
    raw=b''.join(b'\x00'+bytes(rgb)*w for _ in range(h))
    def ch(t,d):
        c=struct.pack('>I',len(d))+t+d
        return c+struct.pack('>I',zlib.crc32(t+d)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+ch(b'IDAT',zlib.compress(raw))+ch(b'IEND',b'')
def make(path, fmt, tiles, meta):
    if os.path.exists(path): os.remove(path)
    d=sqlite3.connect(path)
    d.execute("create table metadata (name text, value text)")
    d.execute("create table tiles (zoom_level integer, tile_column integer, tile_row integer, tile_data blob)")
    d.execute("create unique index tile_index on tiles (zoom_level, tile_column, tile_row)")
    for k,v in meta.items(): d.execute("insert into metadata values (?,?)",(k,v))
    for z,x,y,data in tiles:
        d.execute("insert into tiles values (?,?,?,?)",(z,x,(1<<z)-1-y,data))
    d.commit(); d.close()
if __name__=='__main__':
    out=sys.argv[1]
    t=[(0,0,0,png(4,4,(255,0,0))),(1,0,0,png(4,4,(0,255,0))),(1,1,1,png(4,4,(0,0,255))),(2,3,2,png(4,4,(9,8,7)+())[:0] if False else png(4,4,(9,8,7)))]
    make(out+'/raster.mbtiles','png',t,{'name':'Test Raster','format':'png','attribution':'Test data','minzoom':'0','maxzoom':'2','bounds':'-10,-20,30,40','center':'5,10,1'})
    pb=[(3,2,5,gzip.compress(b'\x1a\x05hello\x00world',mtime=0)),(3,2,6,gzip.compress(b'second',mtime=0))]
    make(out+'/vector.mbtiles','pbf',pb,{'name':'Vec','format':'pbf'})
    for f,tl in (('raster',t),('vector',pb)):
        for z,x,y,dd in tl: print(f,z,x,y,len(dd),hashlib.sha256(dd).hexdigest())
