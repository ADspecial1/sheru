from PIL import Image,ImageFilter,ImageOps,ImageEnhance,ImageDraw
S='/private/tmp/claude-501/s/475392478730/scratchpad/'
a=Image.open(S+'art/monsoon1.webp').convert('RGB'); W,H=a.size
m=ImageOps.mirror(a.crop((0,0,int(W*.785),H)))
k=1440/H; m=m.resize((int(m.width*k),1440),Image.LANCZOS)
# canvas 2560x1440: painting on the left, its own street stretched and blurred to the right edge
bg=ImageOps.mirror(m.crop((int(m.width*.62),0,m.width,1440))).resize((2560-m.width+500,1440)).filter(ImageFilter.GaussianBlur(26))
o=Image.new('RGB',(2560,1440)); o.paste(bg,(m.width-500,0))
mask=Image.new('L',m.size,255); d=ImageDraw.Draw(mask)
for x in range(500): d.line([(m.width-500+x,0),(m.width-500+x,1440)],fill=int(255*(1-x/500)))
o.paste(m,(0,0),mask); o=ImageEnhance.Contrast(o).enhance(1.06); o.save(S+'up2/bg.jpg',quality=88)
o.resize((1280,720)).filter(ImageFilter.GaussianBlur(14)).save(S+'up2/blur.jpg',quality=85)
f=lambda b,n,s:a.crop([int(v*(W if i%2==0 else H)) for i,v in enumerate(b)]).resize(s,Image.LANCZOS).save(S+'up2/'+n,quality=90)
f((.12,.42,.325,.62),'street.jpg',(1120,520)); f((.285,.12,.52,.36),'eye.jpg',(1120,650))
print(o.size,m.size)
