"""Render exported Ui.mount fixture trees for layout review.

These are approximate previews, not screenshots: Gotham is substituted and
Roblox's text, corner and stroke rasterisation is not simulated exactly.
"""
import argparse
from pathlib import Path
import json
import math
from PIL import Image, ImageDraw, ImageFont

SCALE=2
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
BOLD='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'

def children(node):
    c=node.get('children',{})
    return [c[k] for k in sorted(c,key=lambda x:int(x))] if isinstance(c,dict) else c

def colour(value,alpha=1):
    return tuple(round(255*value[k]) for k in ('r','g','b'))+(round(255*alpha),)

def box(node,parent,scale):
    px,py,pw,ph=parent
    p=node['position']; s=node['size']; a=node['anchor']
    own_scale=scale*node.get('scale',1)
    w=(pw/scale*s['xs']+s['xo'])*own_scale
    h=(ph/scale*s['ys']+s['yo'])*own_scale
    x=px+pw*p['xs']+p['xo']*scale-a['x']*w
    y=py+ph*p['ys']+p['yo']*scale-a['y']*h
    return (x,y,w,h),own_scale

def node_image(node,rect,scale):
    x,y,w,h=rect
    iw,ih=max(1,round(w)),max(1,round(h))
    layer=Image.new('RGBA',(iw,ih))
    draw=ImageDraw.Draw(layer)
    radius=round(node.get('corner',0)*scale)
    if node.get('background') and node.get('backgroundTransparency',0)<1:
        bg=colour(node['background'],1-node.get('backgroundTransparency',0))
        draw.rounded_rectangle((0,0,iw-1,ih-1),radius=radius,fill=bg)
        if node.get('gradient'):
            g=node['gradient']; a=g['first']; b=g['last']
            grad=Image.new('RGBA',(iw,ih))
            d=ImageDraw.Draw(grad)
            vertical=g['rotation']%180==90
            for pos in range(ih if vertical else iw):
                ratio=pos/max(1,(ih if vertical else iw)-1)
                col=tuple(round(255*(a[k]+(b[k]-a[k])*ratio)) for k in ('r','g','b'))+(bg[3],)
                d.line((0,pos,iw,pos) if vertical else (pos,0,pos,ih),fill=col)
            grad.putalpha(layer.getchannel('A'))
            layer=grad
            draw=ImageDraw.Draw(layer)
    edge=node.get('stroke')
    if edge:
        draw.rounded_rectangle((0,0,iw-1,ih-1),radius=radius,outline=colour(edge['color'],1-edge['alpha']),
            width=max(1,round(edge['width']*scale)))
    if node.get('text'):
        font=ImageFont.truetype(BOLD if 'Bold' in node.get('font','') else FONT,max(1,round(node.get('textSize',14)*scale)))
        txt=node['text']
        lines=[]
        if node.get('wrapped'):
            line=''
            for word in txt.split(' '):
                trial=(line+' '+word).strip()
                if line and draw.textlength(trial,font=font)>iw:
                    lines.append(line); line=word
                else: line=trial
            lines.append(line)
        else:
            if node.get('truncate')=='AtEnd' and draw.textlength(txt,font=font)>iw:
                while txt and draw.textlength(txt+'…',font=font)>iw: txt=txt[:-1]
                txt+='…'
            lines=[txt]
        lineheight=round(node.get('textSize',14)*scale*1.15)
        fullheight=lineheight*len(lines)
        top=0 if node.get('valign')=='Top' else max(0,(ih-fullheight)/2)
        for i,line in enumerate(lines):
            length=draw.textlength(line,font=font)
            left=0 if node.get('align')=='Left' else iw-length if node.get('align')=='Right' else (iw-length)/2
            draw.text((left,top+i*lineheight),line,font=font,fill=colour(node.get('textColor',{'r':1,'g':1,'b':1})),anchor='lt')
    return layer

def render(payload):
    W,H=payload['width']*SCALE,payload['height']*SCALE
    image=Image.new('RGBA',(W,H),(7,11,18,255))
    # The neutral backdrop and footer disclosure are review-only, outside Ui.mount.
    def visit(node,parent,scale,clip):
        if not node.get('visible',True) or not node.get('enabled',True): return
        if node['class']=='ScreenGui':
            rect=(0,0,W,H); local_scale=SCALE
        else:
            rect,local_scale=box(node,parent,scale)
            x,y,w,h=rect
            content=node_image(node,rect,local_scale)
            x0,y0,x1,y1=max(0,clip[0],round(x)),max(0,clip[1],round(y)),min(W,clip[2],round(x+w)),min(H,clip[3],round(y+h))
            if x1>x0 and y1>y0:
                crop=content.crop((x0-round(x),y0-round(y),x1-round(x),y1-round(y)))
                image.alpha_composite(crop,(x0,y0))
        x,y,w,h=rect
        childclip=clip
        if node.get('clip'):
            childclip=(max(clip[0],round(x)),max(clip[1],round(y)),min(clip[2],round(x+w)),min(clip[3],round(y+h)))
        shifted=(x,y-node.get('scrollY',0)*local_scale,w,h)
        ordered=sorted(enumerate(children(node)),key=lambda item:(item[1].get('z',1),item[0]))
        for _,child in ordered: visit(child,shifted,local_scale,childclip)
        if node.get('scrollBar',0)>0 and node.get('canvas'):
            canvas=node['canvas']['yo']*local_scale
            if canvas>h:
                draw=ImageDraw.Draw(image)
                handle=max(12,h*h/canvas)
                draw.rounded_rectangle((x+w-4*local_scale,y,x+w-2*local_scale,y+handle),radius=local_scale,
                    fill=colour(node.get('scrollColor',{'r':.9,'g':.75,'b':.4})))
    visit(payload['tree'],(0,0,W,H),SCALE,(0,0,W,H))
    image=image.resize((payload['width'],payload['height']),Image.Resampling.LANCZOS)
    d=ImageDraw.Draw(image)
    d.text((12,payload['height']-19),'FIXTURE PREVIEW · actual mounted UI tree · approximate fonts · not a live Roblox screenshot',
        font=ImageFont.truetype(FONT,10),fill=(148,160,179))
    return image.convert('RGB')

p=argparse.ArgumentParser()
p.add_argument('directory',type=Path)
a=p.parse_args()
for path in sorted(a.directory.glob('rc32_fixture_*.json')):
    out=path.with_suffix('.png')
    render(json.loads(path.read_text())).save(out)
    print(out)
