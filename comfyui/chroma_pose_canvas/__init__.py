import torch
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

class ChromaPoseCanvas:
    @classmethod
    def INPUT_TYPES(cls):
        return {"required":{"reference":("IMAGE",),"head_blend":("FLOAT",{"default":0.8,"min":0.0,"max":1.0,"step":0.05})}}
    RETURN_TYPES=("IMAGE","IMAGE")
    RETURN_NAMES=("prepared_canvas","mannequin")
    FUNCTION="run"
    CATEGORY="Chroma"
    def run(self,reference,head_blend):
        # Estimate visible skin color from the central face crop, not the background.
        arr=(reference[0,:,:,:3].detach().cpu().numpy().clip(0,1)*255).round().astype(np.uint8)
        h,w=arr.shape[:2]
        region=arr[int(h*.32):max(int(h*.72),int(h*.32)+1),int(w*.28):max(int(w*.72),int(w*.28)+1)]
        pixels=region.reshape(-1,3).astype(np.float32)
        if not len(pixels):
            pixels=arr.reshape(-1,3).astype(np.float32)
        red,green,blue=pixels.T
        chroma=pixels.max(axis=1)-pixels.min(axis=1)
        candidates=pixels[(red>=green-5)&(red>blue+5)&(chroma>8)&(red>25)&(red<252)]
        if len(candidates)>=max(8,len(pixels)*.05):
            pixels=candidates
        tone=np.median(pixels,axis=0)
        def shade(factor):
            return tuple(np.clip(np.round(tone*factor),0,255).astype(int).tolist())
        body=shade(1.0)
        # Draw at double resolution for antialiasing.
        s=2
        im=Image.new("RGB",(1536,1536),(190,190,190))
        d=ImageDraw.Draw(im)
        def ellipse(box,color):
            d.ellipse(tuple(int(x*s) for x in box),fill=color)
        def poly(points,color):
            d.polygon([(int(x*s),int(y*s)) for x,y in points],fill=color)
        def limb(a,b,wa,wb):
            dx,dy=b[0]-a[0],b[1]-a[1]
            length=(dx*dx+dy*dy)**0.5
            nx,ny=-dy/length,dx/length
            poly([(a[0]+nx*wa,a[1]+ny*wa),(b[0]+nx*wb,b[1]+ny*wb),(b[0]-nx*wb,b[1]-ny*wb),(a[0]-nx*wa,a[1]-ny*wa)],body)
            ellipse((b[0]-wb,b[1]-wb,b[0]+wb,b[1]+wb),body)
        ellipse((337,43,431,164),shade(1.04))
        poly([(363,145),(405,145),(410,188),(358,188)],shade(0.96))
        for side in (-1,1):
            a=(384+side*64,204); b=(384+side*178,204); c=(384+side*277,204)
            limb(a,b,27,19);limb(b,c,19,13)
            ellipse((c[0]-23,c[1]-13,c[0]+23,c[1]+13),shade(1.02))
            hip=(384+side*40,423); knee=(384+side*46,554); ankle=(384+side*51,681)
            limb(hip,knee,40,25);limb(knee,ankle,25,15)
            ellipse((ankle[0]-23,674,ankle[0]+23,712),body)
        poly([(320,180),(355,168),(413,168),(448,180),(445,250),(425,320),(440,392),(425,443),(343,443),(328,392),(343,320),(323,250)],body)
        im=im.resize((768,768),Image.Resampling.LANCZOS)
        mannequin=im.copy()
        # A tight head crop is required; ellipse suppresses corners, not semantic segmentation.
        crop=ImageOps.fit(Image.fromarray(arr),(110,132),method=Image.Resampling.LANCZOS)
        mask=Image.new("L",(110,132),0)
        ImageDraw.Draw(mask).ellipse((8,4,102,128),fill=round(255*head_blend))
        mask=mask.filter(ImageFilter.GaussianBlur(7))
        im.paste(crop,(329,36),mask)
        def tensor(x):
            return torch.from_numpy(np.array(x).copy()).float().unsqueeze(0)/255
        return tensor(im),tensor(mannequin)

NODE_CLASS_MAPPINGS={"ChromaPoseCanvas":ChromaPoseCanvas}
NODE_DISPLAY_NAME_MAPPINGS={"ChromaPoseCanvas":"Chroma T-pose Reference Canvas"}
