"""Generate three simple PNG logo assets for the MSIX manifest."""
from PIL import Image, ImageDraw
from pathlib import Path
p=Path(__file__).resolve().parent/"Assets"
p.mkdir(exist_ok=True)
for name,n in [("StoreLogo",50),("Square150x150Logo",150),("Square44x44Logo",44)]:
    im=Image.new("RGBA",(n,n),(23,22,39,255));d=ImageDraw.Draw(im)
    w=max(2,n//14);m=n//5
    d.ellipse((m,m,n-m,n-m),outline=(170,131,255,255),width=w)
    d.line([(n//2,n//5),(n*3//5,n//2),(n//2,n*4//5),(n*2//5,n//2),(n//2,n//5)],fill=(255,209,127,255),width=w)
    im.save(p/(name+".png"))
