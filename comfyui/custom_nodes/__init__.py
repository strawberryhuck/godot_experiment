import torch
import numpy as np
from PIL import Image
from collections import deque

GUIDE = ('Exactly one full-body game character, front-facing south, straight-on orthographic projection, symmetric T-pose, arms horizontal at shoulder height, legs straight, hands and feet fully visible. Preserve reference identity, hair and clothing unless appearance changes are requested. Flat pixel-art sprite, hard edges, limited palette, minimal shading, no painterly texture, no perspective, no floor or shadow. Entire figure centered with generous margins. Solid uniform pure magenta (#FF00FF) background, no magenta on character. No text, no panels, no other figures. Technical requirements take priority over appearance changes.')
class NedePrompt:
    @classmethod
    def INPUT_TYPES(cls): return {'required': {'appearance': ('STRING', {'multiline':True,'default':''})}}
    RETURN_TYPES=('STRING',); FUNCTION='run'; CATEGORY='Nede'
    def run(self,appearance): return (GUIDE+'\nAppearance changes: '+appearance,)

class NedeSprite:
    @classmethod
    def INPUT_TYPES(cls): return {'required': {'image':('IMAGE',), 'key_tolerance':('INT',{'default':65,'min':0,'max':150}), 'white_outline':('BOOLEAN',{'default':True})}}
    RETURN_TYPES=('IMAGE',); RETURN_NAMES=('sprite_rgba',); FUNCTION='run'; CATEGORY='Nede'
    def run(self,image,key_tolerance,white_outline):
        a=(image[0,:,:,:3].detach().cpu().numpy().clip(0,1)*255).round().astype(np.uint8)
        # Key only background connected to the image perimeter; reject ambiguous results.
        d=a.astype(np.int32)-np.array([255,0,255],dtype=np.int32)
        key=(d*d).sum(axis=2)<=key_tolerance**2
        h,w=key.shape; seen=np.zeros_like(key); q=deque()
        for y,x in [(0,x) for x in range(w)]+[(h-1,x) for x in range(w)]+[(y,0) for y in range(h)]+[(y,w-1) for y in range(h)]:
            if key[y,x] and not seen[y,x]: seen[y,x]=True;q.append((y,x))
        while q:
            y,x=q.popleft()
            for yy,xx in ((y-1,x),(y+1,x),(y,x-1),(y,x+1)):
                if 0<=yy<h and 0<=xx<w and key[yy,xx] and not seen[yy,xx]: seen[yy,xx]=True;q.append((yy,xx))
        # Also remove enclosed key-colored gaps (e.g. between limbs); magenta clothing is unsupported.
        if seen.mean()<0.15: raise ValueError('Nede: background is not sufficiently uniform magenta; regenerate or adjust key tolerance.')
        alpha=~key
        if alpha[0].any() or alpha[-1].any() or alpha[:,0].any() or alpha[:,-1].any(): raise ValueError('Nede: foreground touches image edge; regenerate with more margin or adjust key tolerance.')
        ys,xs=np.where(alpha)
        if not len(xs): raise ValueError('Nede: empty foreground')
        rgba=np.dstack((a,alpha.astype(np.uint8)*255)); crop=Image.fromarray(rgba).crop((xs.min(),ys.min(),xs.max()+1,ys.max()+1))
        scale=min(88/crop.width,112/crop.height); size=(max(1,round(crop.width*scale)),max(1,round(crop.height*scale)))
        crop=crop.resize(size,Image.Resampling.NEAREST); cell=Image.new('RGBA',(96,128)); cell.paste(crop,((96-size[0])//2,120-size[1]))
        arr=np.array(cell); mask=arr[:,:,3]>0
        if white_outline:
            p=np.pad(mask,1); outline=(p[:-2,1:-1]|p[2:,1:-1]|p[1:-1,:-2]|p[1:-1,2:])&~mask; arr[outline]=[255,255,255,255]
        arr[arr[:,:,3]==0]=0
        return (torch.from_numpy(arr.copy()).float().unsqueeze(0)/255,)
NODE_CLASS_MAPPINGS={'NedePrompt':NedePrompt,'NedeSprite':NedeSprite}
NODE_DISPLAY_NAME_MAPPINGS={'NedePrompt':'Nede Appearance Prompt','NedeSprite':'Nede Single Sprite'}
