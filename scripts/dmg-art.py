from PIL import Image, ImageDraw, ImageFont

icon = Image.new("RGBA", (1024,1024))
d = ImageDraw.Draw(icon)
d.rounded_rectangle((100,100,924,924), radius=185, fill="#111b30",outline="#354660",width=10)
d.rounded_rectangle((182,324,842,700),radius=188,fill="#040914",outline="#354660",width=6)
for i,h in enumerate((58,130,88,198,266,158,74)):
    x=314+i*66
    d.rounded_rectangle((x-19,512-h//2,x+19,512+h//2),19,fill=(76,238-i*4,179+i*12))
icon.save("Resources/AppIcon.icns", format="ICNS")

bg=Image.new("RGB",(1240,660),"#f2f6fb")
d=ImageDraw.Draw(bg)
def label(y,text,size,bold=False):
    font=ImageFont.truetype("/System/Library/Fonts/Supplemental/Arial"+(" Bold" if bold else "")+".ttf",size*2)
    d.text((620,y*2),text,font=font,anchor="mm",fill="#16253a" if bold else "#445875")
label(46,"Install NotchMio",26,True)
label(79,"Drag NotchMio to the Applications folder.",15)
d.line([(546,342),(690,342)],fill="#16877d",width=10)
d.line([(658,310),(690,342),(658,374)],fill="#16877d",width=10,joint="curve")
label(292,"Open NotchMio from Applications, then eject this disk.",14)
bg.save("build/install@2x.png")
bg.resize((620,330),Image.Resampling.LANCZOS).save("build/install.png")
