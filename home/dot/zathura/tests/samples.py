"""为离屏测试生成合成单页 PDF，不读取用户文档。"""

from pathlib import Path
import random


def stream(data, attr=b""):
    return b"<</Length %d " % len(data) + attr + b">>\nstream\n" + data + b"\nendstream"


def pdf(s):
    objs = [
        b"<</Type/Catalog/Pages 2 0 R>>",
        b"<</Type/Pages/Kids[3 0 R]/Count 1>>",
        b"<</Type/Page/Parent 2 0 R/MediaBox[0 0 612 792]/Resources<</Font<</F 5 0 R>>/XObject<</Im 6 0 R/Fig 7 0 R>>/Shading<</Sh 8 0 R>>>>/Contents 4 0 R>>",
        stream(s.encode()),
        b"<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>",
        stream(
            b"\xff\x00\x00\x00\xff\x00\x00\x00\xff\xff\xff\x00",
            b"/Type/XObject/Subtype/Image/Width 2/Height 2/ColorSpace/DeviceRGB/BitsPerComponent 8",
        ),
        stream(
            plot.encode(),
            b"/Type/XObject/Subtype/Form/BBox[50 290 400 530]/Resources<</Font<</F 5 0 R>>>>",
        ),
        b"<</ShadingType 2/ColorSpace/DeviceRGB/Coords [80 320 350 460]/Function<</FunctionType 2/Domain [0 1]/C0 [1 0 0]/C1 [0 0 1]/N 1>>/Extend[true true]>>",
    ]
    out = b"%PDF-1.6\n"
    xref = b"xref\n0 9\n0000000000 65535 f \n"
    for i, o in enumerate(objs):
        xref += b"%010d 00000 n \n" % len(out)
        out += b"%d 0 obj\n" % (i + 1) + o + b"\nendobj\n"
    return (
        out
        + xref
        + b"trailer\n<</Size 9/Root 1 0 R>>\nstartxref\n%d\n%%%%EOF\n" % len(out)
    )


def txt(x, y, s):
    return f" 0 g BT /F 11 Tf {x} {y} Td ({s}) Tj ET "


body = txt(50, 700, "Ordinary text before the plot.") + txt(
    50, 200, "Ordinary text after the plot."
)
axes = "0 G 1 w 80 500 m 80 320 l 350 320 l S "
labels = (
    txt(58, 490, "50")
    + txt(58, 319, "0")
    + txt(190, 300, "Year")
    + txt(260, 480, "Series A")
)
plot = (
    axes
    + " 1 0 0 RG 2 w 80 330 m 160 420 l 260 370 l 350 490 l S 0 0 1 rg 180 320 30 110 re f 215 320 30 90 re f "
    + labels
)
raster = "q 105 0 0 95 430 400 cm /Im Do Q "
grad = "q 80 320 270 140 re W n /Sh sh Q "
dots = "0 0 1 rg " + "".join(
    f"{x * 2 + 80} {y * 2 + 320} 1 1 re f " for x in range(120) for y in range(80)
)
table = (
    "0 G 0.5 w "
    + "".join(f"80 {y} m 350 {y} l S " for y in range(320, 501, 30))
    + "".join(f"{x} 320 m {x} 500 l S " for x in range(80, 351, 45))
)
underline = txt(65, 501, "One underlined label") + "0 G 0.3 w 65 499 m 170 499 l S "
formula = txt(130, 500, "x + 1") + txt(130, 483, "2 a") + " 0 g 124 497 40 0.6 re f "
cases = {
    "text": body,
    "vector": body + plot,
    "form": body + " /Fig Do ",
    "bitmap": body + raster,
    "grad": body + grad,
    "mixed": body + plot + raster,
    "table": body + table,
    "underline": body + underline,
    "math": body + formula,
    "dense": body + axes + dots + labels,
    "watermark": body + " 0.9 g 0 0 612 792 re f ",
}

rng = random.Random(7)
scatter = "".join(
    f"{rng.choice(['0 0 1', '1 0 0', '0 0.5 0'])} rg {rng.randrange(80, 345)} {rng.randrange(320, 496)} 1 1 re f "
    for _ in range(9600)
)
multicolor = "".join(
    f"{(x + y) % 4 / 4} 0.2 {x % 7 / 7:.3f} rg {x * 2 + 80} {y * 2 + 320} 2 2 re f "
    for x in range(120)
    for y in range(80)
)
cases.update(
    {
        "scatter": body + axes + scatter + labels,
        "heat": body + axes + multicolor + labels,
        "gray": body + plot.replace("1 0 0 RG", "0.2 G").replace("0 0 1 rg", "0.55 g"),
        "x2": body
        + " q .6 0 0 .6 0 120 cm /Fig Do Q q .6 0 0 .6 306 120 cm /Fig Do Q ",
        "line-only": body + axes + labels,
        "single-series": body + "0 G 80 320 m 180 500 l 225 390 l 350 485 l S " + labels,
        "single-curve": body + "0 G 80 320 m 175 510 265 305 350 500 c S " + labels,
        "long-legend": body + plot + txt(100, 448, "Annual production, previous years"),
        "closed": body + "0 G 80 320 m 180 500 l 225 390 l 350 485 l h S " + labels,
        "rotated": body + " q 0 1 -1 0 580 232 cm /Fig Do Q ",
        "bars": body
        + "0 0 1 rg 90 320 20 115 re f 130 320 20 64 re f 170 320 20 86 re f "
        + labels,
        "dense-text": body
        + plot
        + txt(
            54,
            506,
            "Long normal paragraph directly adjacent to graph that should not be included.",
        ),
    }
)

cases.update(
    {
        "grayscale-curve": body
        + axes
        + "0 G 80 350 m 125 470 220 320 330 445 c S "
        + labels,
        "headings": body + txt(100, 541, "Introduction") + plot,
        "diagonal": body + " 0 G 80 320 m 340 485 l S ",
        "filled-table": body
        + table
        + " 0.85 g 80 320 270 30 re f 80 380 270 30 re f 80 440 270 30 re f ",
        "monoline": body + axes + " 0 G 80 440 m 340 440 l S " + labels,
    }
)

positive = {
    "single-series",
    "single-curve",
    "long-legend",
    "rotated",
    "bars",
    "vector",
    "form",
    "mixed",
    "gray",
    "grayscale-curve",
    "headings",
    "monoline",
    "dense",
    "heat",
    "scatter",
}
for name, content in cases.items():
    expected = 2 if name == "x2" else int(name in positive)
    Path(f"{expected}-{name}.pdf").write_bytes(pdf(content))
