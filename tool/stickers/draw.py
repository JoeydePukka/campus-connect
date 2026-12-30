"""Draws the Campus Connect sticker pack as SVG. All artwork is original.

    python tool/stickers/draw.py <folder>

The app uses the PNGs in assets/stickers, which are these at 320 x 320.
"""
import pathlib
import sys

INK = '#1B1533'
YELLOW, VIOLET, BLUE, JADE, PINK, ORANGE, TEAL, LIME = (
    '#FFC93C', '#A98BFF', '#6FB4FF', '#4FD1A1', '#FF9CC2', '#FF9A62', '#56D3DB', '#BCDD4E')

BODY = ('M100 36C150 36 176 64 176 102C176 142 146 166 104 166C92 166 80 164 70 160'
        'C60 170 47 175 33 175C41 166 44 156 43 145C31 135 24 120 24 102C24 64 50 36 100 36Z')


def line(d, width=6, color=INK, fill='none'):
    return (f'<path d="{d}" fill="{fill}" stroke="{color}" stroke-width="{width}" '
            'stroke-linecap="round" stroke-linejoin="round"/>')


def dot(x, y, r, color=INK):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{color}"/>'


def body(color):
    shine = line('M46 84C50 68 62 57 78 53', 7, '#fff')
    return line(BODY, 6, INK, color) + f'<g opacity=".55">{shine}</g>'


def cheeks(y=112, color='#FF6F91'):
    return ''.join(f'<ellipse cx="{x}" cy="{y}" rx="11" ry="7" fill="{color}" opacity=".6"/>' for x in (56, 144))


def eyes(y=94):
    return ''.join(dot(x, y, 9) + dot(x + 3, y - 3, 3, '#fff') for x in (74, 126))


HAPPY = line('M64 97C67 86 81 86 84 97') + line('M116 97C119 86 133 86 136 97')
SMILE = line('M84 114C90 126 110 126 116 114')
GRIN = line('M78 110H122C122 132 112 140 100 140C88 140 78 132 78 110Z', 6, INK, '#7A1F3D') + \
    '<path d="M86 132C92 126 108 126 114 132C110 137 105 139 100 139C95 139 90 137 86 132Z" fill="#FF7A9A"/>'


def heart(x, y, s, color='#FF4F79', width=6):
    d = 'M0 9C-4 -8 -26 -6 -24 11C-22 24 -8 32 0 40C8 32 22 24 24 11C26 -6 4 -8 0 9Z'
    return (f'<g transform="translate({x} {y}) scale({s})">'
            f'{line(d, width / s if s < 1 else width, INK, color)}</g>')


def star(x, y, s, color=YELLOW):
    return (f'<g transform="translate({x} {y}) scale({s})">'
            + line('M0 -22L6 -7L22 -6L10 5L14 21L0 12L-14 21L-10 5L-22 -6L-6 -7Z', 6 / s * .8, INK, color) + '</g>')


def drop(x, y, s=1.0):
    return (f'<g transform="translate({x} {y}) scale({s})">'
            + line('M0 -14C8 -3 11 3 11 9C11 16 6 20 0 20C-6 20 -11 16 -11 9C-11 3 -8 -3 0 -14Z', 5, INK, '#8FD3FF') + '</g>')


def hand(x, y, color, r=13):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{color}" stroke="{INK}" stroke-width="6"/>'


STICKERS = {
    'hello': body(YELLOW) + HAPPY + cheeks() + GRIN + hand(172, 58, YELLOW, 15)
        + line('M186 28C192 32 195 38 196 45') + line('M158 26C162 24 166 23 170 23'),
    'thanks': body(PINK) + HAPPY + cheeks(110, '#E0406B') + line('M90 110C94 117 106 117 110 110')
        + heart(100, 128, .95) + hand(70, 146, PINK) + hand(130, 146, PINK),
    'haha': body(ORANGE) + line('M62 86L82 95L62 104') + line('M138 86L118 95L138 104')
        + '<g transform="translate(0 2)">' + GRIN + '</g>' + drop(40, 100, .95) + drop(160, 100, .95),
    'love': body(VIOLET) + heart(72, 76, .8) + heart(128, 76, .8) + cheeks(120) + SMILE
        + heart(168, 28, .6) + heart(30, 44, .45),
    'cry': body(BLUE) + line('M62 92C66 100 80 100 84 92') + line('M116 92C120 100 134 100 138 92')
        + '<path d="M66 102H80V150C80 157 66 157 66 150Z" fill="#D9F1FF"/><path d="M120 102H134V150C134 157 120 157 120 150Z" fill="#D9F1FF"/>'
        + line('M62 80L80 72') + line('M138 80L120 72')
        + line('M86 134C90 120 110 120 114 134C108 130 92 130 86 134Z', 6, INK, '#7A1F3D'),
    'wow': body(TEAL) + ''.join(
        f'<circle cx="{x}" cy="90" r="16" fill="#fff" stroke="{INK}" stroke-width="6"/>' + dot(x, 90, 6) for x in (72, 128))
        + cheeks(118) + f'<ellipse cx="100" cy="130" rx="11" ry="15" fill="#7A1F3D" stroke="{INK}" stroke-width="6"/>'
        + line('M172 20L166 38') + line('M194 42L178 50') + line('M28 20L34 38') + line('M6 42L22 50'),
    'cheer': line('M34 92L14 58', 22) + line('M34 92L14 58', 10, LIME) + line('M166 92L186 58', 22) + line('M166 92L186 58', 10, LIME)
        + body(LIME) + HAPPY + cheeks() + GRIN + star(14, 40, .8) + star(186, 40, .8, ORANGE) + star(100, 18, .7, PINK),
    'shy': body(PINK) + line('M64 84C68 90 80 90 84 84') + line('M116 84C120 90 132 90 136 84')
        + cheeks(106, '#E0406B') + cheeks(106, '#E0406B') + line('M92 112C96 116 104 116 108 112')
        + hand(82, 136, PINK, 12) + hand(118, 136, PINK, 12) + line('M94 134H106', 7),
    'sleepy': body(BLUE) + line('M62 94C66 102 80 102 84 94') + line('M116 94C120 102 134 102 138 94') + cheeks()
        + f'<ellipse cx="100" cy="122" rx="8" ry="9" fill="#7A1F3D" stroke="{INK}" stroke-width="6"/>'
        + f'<circle cx="124" cy="126" r="15" fill="#E6F7FF" fill-opacity=".9" stroke="{INK}" stroke-width="5"/>'
        + line('M146 14H168L146 38H168', 7) + line('M178 42H192L178 58H192', 6),
    'study': body(JADE)
        + ''.join(f'<circle cx="{x}" cy="86" r="19" fill="#fff" stroke="{INK}" stroke-width="6"/>' + dot(x, 90, 6) for x in (73, 127))
        + line('M92 86H108') + cheeks(114) + line('M92 113C96 118 104 118 108 113')
        + line('M100 134C84 124 62 124 42 130V174C62 168 84 168 100 178C116 168 138 168 158 174V130C138 124 116 124 100 134Z', 6, INK, '#fff')
        + line('M100 134V176') + line('M56 142C66 140 76 141 86 145', 5, VIOLET) + line('M56 155C66 153 76 154 86 158', 5, VIOLET)
        + line('M114 145C124 141 134 140 144 142', 5, VIOLET) + line('M114 158C124 154 134 153 144 155', 5, VIOLET),
    'noodles': '<g transform="translate(0 -14)">' + body(YELLOW) + HAPPY + cheeks(108)
        + f'<ellipse cx="100" cy="114" rx="9" ry="8" fill="#7A1F3D" stroke="{INK}" stroke-width="6"/></g>'
        + ''.join(line(f'M{x} 112V146', 9) + line(f'M{x} 112V146', 4, '#FFE9A8') for x in (94, 106))
        + line('M112 142L186 84', 9) + line('M112 142L186 84', 3, ORANGE)
        + line('M118 150L194 100', 9) + line('M118 150L194 100', 3, ORANGE)
        + f'<ellipse cx="100" cy="146" rx="58" ry="14" fill="#FFE9A8" stroke="{INK}" stroke-width="6"/>'
        + line('M62 146C70 140 78 152 86 146C94 140 102 152 110 146C118 140 126 152 136 146', 4, ORANGE)
        + line('M42 148C44 176 66 190 100 190C134 190 156 176 158 148C146 164 54 164 42 148Z', 6, INK, '#F2555A')
        + line('M80 176H120', 5, '#fff'),
    'tea': line('M112 50L126 10', 14) + line('M112 50L126 10', 5, PINK)
        + line('M50 56H150L138 174C137 182 132 186 124 186H76C68 186 63 182 62 174Z', 6, INK, '#E9C39B')
        + '<path d="M54 60H146L143 88C120 96 80 80 57 88Z" fill="#FFF3E2"/>'
        + line('M44 56C44 44 52 42 60 42H140C148 42 156 44 156 56Z', 6, INK, VIOLET)
        + ''.join(dot(x, 110, 8) + dot(x + 3, 107, 2.6, '#fff') for x in (82, 118))
        + ''.join(f'<ellipse cx="{x}" cy="123" rx="8" ry="5" fill="#FF6F91" opacity=".6"/>' for x in (72, 128))
        + line('M92 122C95 129 105 129 108 122', 5)
        + ''.join(dot(x, y, 7, '#4A2A2A') for x, y in ((76, 172), (92, 175), (108, 173), (124, 170), (84, 158), (101, 159), (117, 157))),
}


def svg(name):
    # A white edge, as on a cut-out sticker, so it stands out on every colour.
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="-14 -10 228 228" width="320" height="320">'
            '<filter id="edge" x="-10%" y="-10%" width="120%" height="120%"><feMorphology in="SourceAlpha" '
            'operator="dilate" radius="6"/><feGaussianBlur stdDeviation="1"/><feComponentTransfer>'
            '<feFuncA type="linear" slope="4" intercept="-1.2"/></feComponentTransfer>'
            '<feComposite in2="SourceGraphic" operator="over" result="shape"/><feFlood flood-color="#fff"/>'
            '<feComposite in2="shape" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>'
            f'<g filter="url(#edge)">{STICKERS[name]}</g></svg>')


if __name__ == '__main__':
    folder = pathlib.Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for name in STICKERS:
        (folder / f'{name}.svg').write_text(svg(name), encoding='utf-8')
