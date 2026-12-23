"""Clean the villager sheet: ragged outline and specks, pasted-square faces. Run from project root."""
import numpy as np
from PIL import Image
from scipy import ndimage as nd
CW,CH=80,64
INK=(34,22,20,255)
CROSS=nd.generate_binary_structure(2,1)
FULL=np.ones((3,3),bool)

def clean(c):
    mask=c[...,3]>0
    if not mask.any(): return c
    rgb=c[...,:3].astype(float)
    lum=rgb@[.299,.587,.114]
    grey=(rgb.max(2)-rgb.min(2))<28
    near=nd.binary_dilation(~mask,FULL,iterations=2)&mask
    # junk = dark blobs and white crumbs along the border; keep what is really part of the body
    junk=near&((lum<48)|((lum>185)&grey&~nd.binary_opening(mask&(lum>150),CROSS)))
    core=mask&~junk
    lab,n=nd.label(core,FULL)
    if n:
        size=nd.sum(core,lab,range(1,n+1))
        core=np.isin(lab,1+np.flatnonzero(size>=9))
    body=nd.binary_dilation(core,FULL)&mask
    body=nd.binary_closing(body,CROSS)|body
    out=c.copy()
    out[~body]=0
    holes=body&~mask
    out[holes]=INK
    edge=body&nd.binary_dilation(~body,CROSS)
    out[edge&((lum<95)|((lum>185)&grey)|holes)]=INK
    # one even outline around light edges too
    ring=nd.binary_dilation(body,CROSS)&~body
    bright=nd.binary_dilation(edge&(out[...,:3].astype(float)@[.299,.587,.114]>=95),CROSS)
    out[ring&bright]=INK
    return out

def main():
    a=np.array(Image.open('tools/art_src/ultra_people_raw.png').convert('RGBA'))
    rows=a.shape[0]//CH
    out=np.zeros_like(a)
    cell=lambda s,r,p:s[r*CH:(r+1)*CH,p*CW:(p+1)*CW]
    for r in range(rows):
        for p in range(a.shape[1]//CW):
            cell(out,r,p)[:]=clean(cell(a,r,p))
    for role in range(rows//5):
        for p in range(4):
            side=cell(out,role*5,p)
            # front/back frames were faked with a pasted square: reuse the clean 3/4 view
            cell(out,role*5+3,p)[:]=side
            cell(out,role*5+4,p)[:]=side
    Image.fromarray(out).save('assets/ultra_people.png')
main()
