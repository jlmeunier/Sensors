"""Generates the Google Play feature graphic (1024x500) from the store icon. Run after make_icon.py."""
from PIL import Image, ImageDraw, ImageFont

W, H, SS = 1024, 500, 2                          # drawn at 2x, then reduced
BG = '#00695C'                                   # same as the icon background
FONT = '/System/Library/Fonts/HelveticaNeue.ttc' # macOS
REGULAR, BOLD = 0, 1


def font(size, index=REGULAR):
    return ImageFont.truetype(FONT, size * SS, index=index)


im = Image.new('RGB', (W * SS, H * SS), BG)
d = ImageDraw.Draw(im)


def text(x, y, s, size, index=REGULAR, fill='white'):
    d.text((x * SS, y * SS), s, font=font(size, index), fill=fill)


# The icon has the same background color, so the gauge blends in.
icon = Image.open('store/play-store-icon-512.png').resize((230 * SS, 230 * SS), Image.LANCZOS)
im.paste(icon, (50 * SS, 28 * SS))
text(80, 262, 'Sensors', 76, BOLD)
text(82, 358, 'Air quality and weather', 29, fill='#D5EFEA')
text(82, 396, 'on your home screen', 29, fill='#D5EFEA')

# Widget illustration (example values).
x, y, w, h = 540, 116, 410, 268
d.rounded_rectangle((x * SS, y * SS, (x + w) * SS, (y + h) * SS), 40 * SS, fill='#263238')
for i, (label, value) in enumerate([('PM2.5', '4 µg/m³'), ('PM10', '8 µg/m³'), ('Temp', '21 °C')]):
    text(x + 36, y + 36 + i * 58, label, 30, fill='#C3CCD0')
    text(x + 166, y + 32 + i * 58, value, 36, BOLD)
text(x + 166, y + 214, '14:44', 25, fill='#C3CCD0')

im.resize((W, H), Image.LANCZOS).save('store/feature-graphic-1024x500.png')
print('ok')
