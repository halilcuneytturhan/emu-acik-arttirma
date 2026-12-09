import sys, numpy as np
from PIL import Image
from scipy import ndimage as nd
GOLD=[(0x5E,0x3F,0x06),(0x9A,0x6C,0x0E),(0xD0,0x9D,0x1F),(0xEF,0xC6,0x4A),(0xFB,0xE5,0x8E),(0xFF,0xFB,0xE6)]
BROWN=[(0x2E,0x16,0x06),(0x5A,0x30,0x0F),(0x8A,0x4E,0x1E)]
BAY=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])
def pixelize(src,dst,N):
    im=Image.open(src); W,H=im.size
    rgba=np.asarray(im.convert('RGBA')).astype(float)
    r,g,b,a=[rgba[...,i] for i in range(4)]
    gold=((r>110)&(r-b>45)&(a>100)).astype(float)
    n=N; m=max(1,round(N*H/W))
    cov=np.asarray(Image.fromarray((gold*255).astype(np.uint8)).resize((n,m),Image.BOX)).astype(float)/255
    mask=cov>0.45
    # height from distance (pillow)
    d=nd.distance_transform_edt(mask)
    hgt=np.sqrt(np.clip(d/1.8,0,1))
    gy,gx=np.gradient(hgt)
    nx=-gx*0.9; ny=-gy*0.9; nz=np.ones_like(nx)
    L=np.sqrt(nx*nx+ny*ny+nz*nz); nx/=L; ny/=L; nz/=L
    l=np.array([-0.55,-0.65,0.52]); l=l/np.linalg.norm(l)
    lv=nx*l[0]+ny*l[1]+nz*l[2]
    spec=np.maximum(lv,0)**18
    lv=(lv*.5+.5)*.85+spec*.5+0.05
    jj,ii=np.mgrid[0:m,0:n]
    t=(BAY[jj%4,ii%4]/16-.5)*.5
    idx=np.clip(np.round(lv*5+t),0,5).astype(int)
    out=np.zeros((m,n,4),np.uint8)
    # background
    if im.mode=='RGBA':
        pass
    else:
        bg=np.asarray(im.convert('RGB').resize((n,m),Image.BOX)).astype(float)
        # quantize bg to few levels for pixel feel
        q=np.round(bg/6)*6
        out[...,:3]=np.clip(q,0,255); out[...,3]=255
    outline=nd.binary_dilation(mask,structure=np.ones((3,3)))&~mask
    for j in range(m):
        for i in range(n):
            if mask[j,i]:
                out[j,i,:3]=GOLD[idx[j,i]]; out[j,i,3]=255
            elif outline[j,i]:
                out[j,i,:3]=BROWN[0] if (i+j)%2 or True else BROWN[1]; out[j,i,3]=255
    # shadow under shapes (offset 1 down-right) on opaque bg only
    Image.fromarray(out,'RGBA').resize((W,H),Image.NEAREST).save(dst)
if __name__=='__main__':
    pixelize(sys.argv[1],sys.argv[2],int(sys.argv[3]))
