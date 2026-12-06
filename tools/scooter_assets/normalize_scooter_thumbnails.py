#!/usr/bin/env python3
"""
Normalize ScooterCheck vehicle thumbnail PNGs (reproducible).

- Alpha bbox (threshold >= 32)
- Crop excess transparent padding
- Scale into 900×900 with ~5% margin (4–6% band)
- Horizontal center + shared ground line (wheel contact)
- Midtone / shadow lift for dark UI backgrounds (#12171C / #1D232A)
- Optional GT3 handlebar completion when stem tip lacks bars

No neon outlines, no white borders, no background squares.
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

CANVAS = 900
ALPHA_THR = 32
MARGIN = 0.05  # 5% safety — mid of 4–6%
GROUND_FROM_BOTTOM = 0.05
ASSETS_ROOT = (
    Path(__file__).resolve().parents[2]
    / "ios"
    / "ScooterCheck"
    / "ScooterCheck"
    / "Assets.xcassets"
)

DISPLAY_NAMES = {
    "scooter_generic": "Generic",
    "scooter_zt3pro": "ZT3 Pro",
    "scooter_max_g2": "Max G2",
    "scooter_max_g30": "Max G30",
    "scooter_max_g3": "Max G3",
    "scooter_gt3": "GT3",
    "scooter_f_series": "F-Serie",
    "scooter_f3pro": "F3 Pro",
    "scooter_e_series": "E-Serie",
    "scooter_d_series": "D-Serie",
    "scooter_xiaomi_classic": "Xiaomi Classic",
    "scooter_xiaomi_recent": "Xiaomi Recent",
}


def alpha_bbox(im: Image.Image, thr: int = ALPHA_THR):
    a = im.split()[-1]
    return a.point(lambda v: 255 if v >= thr else 0).getbbox()


def measure(path: Path) -> dict:
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    bbox = alpha_bbox(im)
    if not bbox:
        return {"path": str(path), "error": "empty"}
    bw, bh = bbox[2] - bbox[0], bbox[3] - bbox[1]
    return {
        "path": str(path),
        "name": path.parent.name.replace(".imageset", ""),
        "size": [w, h],
        "bbox": list(bbox),
        "fill_w_pct": round(100 * bw / w, 1),
        "fill_h_pct": round(100 * bh / h, 1),
        "margin_l_pct": round(100 * bbox[0] / w, 1),
        "margin_r_pct": round(100 * (w - bbox[2]) / w, 1),
        "margin_t_pct": round(100 * bbox[1] / h, 1),
        "margin_b_pct": round(100 * (h - bbox[3]) / h, 1),
        "ground_y": bbox[3],
    }


def enhance_visibility(im: Image.Image) -> Image.Image:
    """Lift shadows/midtones for dark UI; keep alpha; no outlines."""
    r, g, b, a = im.split()
    rgb = Image.merge("RGB", (r, g, b))

    # Stronger shadow lift — dark matte scooters on #12171C / #1D232A.
    def lift(c: int) -> int:
        x = c / 255.0
        y = x + 0.34 * ((1 - x) ** 2.0) + 0.16 * x * (1 - x)
        y = min(1.0, y * 1.12)
        return int(round(y * 255))

    rgb = rgb.point(lift)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.14)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.18)
    rgb = ImageEnhance.Color(rgb).enhance(1.05)
    rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.35, percent=110, threshold=3))
    r2, g2, b2 = rgb.split()
    return Image.merge("RGBA", (r2, g2, b2, a))


def repair_gt3_handlebars(im: Image.Image) -> Image.Image:
    """
    GT3 asset historically ends the stem without a usable T-bar / grips.
    Paint a side-profile bar + levers using stem-sampled colors (no neon).
    """
    bbox = alpha_bbox(im)
    if not bbox:
        return im
    px = im.load()
    top_y = bbox[1]
    xs = []
    for y in range(top_y, min(top_y + 24, bbox[3])):
        for x in range(bbox[0], bbox[2]):
            if px[x, y][3] >= ALPHA_THR:
                xs.append(x)
        if xs:
            break
    if not xs:
        return im
    stem_x = int(sum(xs) / len(xs))
    samples = []
    for y in range(top_y, min(top_y + 50, bbox[3])):
        for dx in range(-6, 7):
            x = stem_x + dx
            if bbox[0] <= x < bbox[2]:
                c = px[x, y]
                if c[3] >= 160:
                    samples.append(c[:3])
    if not samples:
        return im
    base = tuple(int(sum(c[i] for c in samples) / len(samples)) for i in range(3))
    hi = tuple(min(255, int(v * 1.45 + 28)) for v in base)
    mid = tuple(min(255, int(v * 1.15 + 12)) for v in base)
    lo = tuple(max(0, int(v * 0.45)) for v in base)
    grip_c = tuple(max(0, int(v * 0.35)) for v in base)

    out = im.copy()
    draw = ImageDraw.Draw(out)
    stem_w = max(14, int((bbox[2] - bbox[0]) * 0.042))
    # Raise stem and place a proper T-bar above the former tip
    bar_y = max(6, top_y - 38)
    draw.rectangle(
        [stem_x - stem_w // 2, bar_y + 10, stem_x + stem_w // 2, top_y + 4],
        fill=base + (255,),
    )
    # console block
    draw.rounded_rectangle(
        [stem_x - stem_w // 2 - 2, bar_y + 8, stem_x + stem_w // 2 + 2, bar_y + 18],
        radius=2,
        fill=mid + (255,),
    )
    bar_half = max(48, int((bbox[2] - bbox[0]) * 0.14))
    bar_thick = max(9, stem_w - 2)
    draw.rounded_rectangle(
        [stem_x - bar_half, bar_y, stem_x + bar_half, bar_y + bar_thick],
        radius=4,
        fill=mid + (255,),
    )
    # top highlight ridge
    draw.line(
        [(stem_x - bar_half + 6, bar_y + 2), (stem_x + bar_half - 6, bar_y + 2)],
        fill=hi + (200,),
        width=2,
    )
    grip = max(14, bar_half // 4)
    for gx in (stem_x - bar_half, stem_x + bar_half - grip):
        draw.rounded_rectangle(
            [gx, bar_y - 2, gx + grip, bar_y + bar_thick + 2],
            radius=4,
            fill=grip_c + (255,),
        )
    # brake levers (side profile — short forward stubs)
    lever_y = bar_y + bar_thick // 2
    draw.line(
        [(stem_x - 8, lever_y), (stem_x - bar_half + grip + 2, lever_y + 10)],
        fill=hi + (230,),
        width=3,
    )
    draw.line(
        [(stem_x + 8, lever_y), (stem_x + bar_half - grip - 2, lever_y + 10)],
        fill=hi + (230,),
        width=3,
    )
    return out


def normalize_image(im: Image.Image, *, repair_gt3: bool = False) -> Image.Image:
    im = im.convert("RGBA")
    if repair_gt3:
        im = repair_gt3_handlebars(im)

    bbox = alpha_bbox(im)
    if not bbox:
        raise ValueError("empty alpha")

    # Small pad so antialias fringe isn't clipped
    pad = 2
    l = max(0, bbox[0] - pad)
    t = max(0, bbox[1] - pad)
    r = min(im.width, bbox[2] + pad)
    b = min(im.height, bbox[3] + pad)
    cropped = im.crop((l, t, r, b))
    cropped = enhance_visibility(cropped)

    cw, ch = cropped.size
    usable = CANVAS * (1 - 2 * MARGIN)
    scale = min(usable / cw, usable / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    scaled = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    ground_y = int(round(CANVAS * (1 - GROUND_FROM_BOTTOM)))
    x = (CANVAS - nw) // 2
    y = ground_y - nh
    top_min = int(round(CANVAS * MARGIN))
    if y < top_min:
        # Must shrink to keep top margin + ground line.
        avail_h = ground_y - top_min
        scale2 = avail_h / nh
        nw2 = max(1, int(round(nw * scale2)))
        nh2 = max(1, int(round(nh * scale2)))
        scaled = scaled.resize((nw2, nh2), Image.Resampling.LANCZOS)
        nw, nh = nw2, nh2
        x = (CANVAS - nw) // 2
        y = ground_y - nh

    canvas.alpha_composite(scaled, (x, y))
    return canvas


def iter_asset_pngs(root: Path = ASSETS_ROOT):
    for imageset in sorted(root.glob("scooter_*.imageset")):
        pngs = list(imageset.glob("*.png"))
        if not pngs:
            continue
        yield imageset.name.replace(".imageset", ""), pngs[0]


def run_normalize(write: bool) -> dict:
    report = {"margin": MARGIN, "canvas": CANVAS, "assets": []}
    for name, path in iter_asset_pngs():
        before = measure(path)
        im = Image.open(path)
        out = normalize_image(im, repair_gt3=(name == "scooter_gt3"))
        after_path_stats = None
        if write:
            out.save(path, optimize=True)
            after_path_stats = measure(path)
        else:
            # measure in-memory
            tmp = Path("/tmp") / f"_norm_{name}.png"
            out.save(tmp)
            after_path_stats = measure(tmp)
            tmp.unlink(missing_ok=True)
        report["assets"].append(
            {
                "name": name,
                "display": DISPLAY_NAMES.get(name, name),
                "before": before,
                "after": after_path_stats,
            }
        )
    return report


def assert_quality(report: dict) -> list[str]:
    """Return list of failure strings (empty = ok)."""
    fails = []
    for a in report["assets"]:
        aft = a["after"]
        if "error" in aft:
            fails.append(f"{a['name']}: empty")
            continue
        if aft["size"] != [CANVAS, CANVAS]:
            fails.append(f"{a['name']}: size {aft['size']}")
        fw, fh = aft["fill_w_pct"], aft["fill_h_pct"]
        # At least one axis uses the usable band; area not tiny.
        if max(fw, fh) < 84:
            fails.append(f"{a['name']}: max fill {max(fw, fh)} < 84")
        if (fw * fh) / 10000.0 < 0.42:
            fails.append(f"{a['name']}: area fill {fw * fh / 100:.1f}% too small")
        # Horizontal centering
        if abs(aft["margin_l_pct"] - aft["margin_r_pct"]) > 3.5:
            fails.append(
                f"{a['name']}: not centered L={aft['margin_l_pct']} R={aft['margin_r_pct']}"
            )
        # Ground line near bottom (4–6% target, tolerance)
        if aft["margin_b_pct"] < 3.5 or aft["margin_b_pct"] > 8.5:
            fails.append(f"{a['name']}: ground margin_b={aft['margin_b_pct']}")
        # Limiting-axis margin should sit near the safety band
        if fw >= fh:
            for key in ("margin_l_pct", "margin_r_pct"):
                if aft[key] < 3.0 or aft[key] > 10.0:
                    fails.append(f"{a['name']}: {key}={aft[key]} out of band")
        else:
            if aft["margin_t_pct"] < 3.0 or aft["margin_t_pct"] > 12.0:
                fails.append(f"{a['name']}: margin_t={aft['margin_t_pct']} out of band")
    return fails


def contact_sheet(
    png_dir: Path,
    out_path: Path,
    *,
    bg: tuple[int, int, int],
    cell: int = 220,
    label: str = "",
    thumb_pt: tuple[int, int] | None = None,
):
    """Raster of all 12 assets on app background colors."""
    names = list(DISPLAY_NAMES.keys())
    cols = 4
    rows = math.ceil(len(names) / cols)
    pad = 16
    label_h = 28
    W = cols * cell + (cols + 1) * pad
    H = rows * (cell + label_h) + (rows + 1) * pad + 36
    sheet = Image.new("RGB", (W, H), bg)
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 10), label or f"bg={bg}", fill=(147, 161, 174))

    by_name = {}
    for p in png_dir.glob("scooter_*.png"):
        key = p.stem
        by_name[key] = p

    for i, name in enumerate(names):
        r, c = divmod(i, cols)
        x0 = pad + c * (cell + pad)
        y0 = 36 + pad + r * (cell + label_h + pad)
        # cell background card
        card = (29, 35, 42) if bg[0] < 30 else (18, 23, 28)
        draw.rounded_rectangle([x0, y0, x0 + cell, y0 + cell], radius=12, fill=card)
        src = by_name.get(name)
        if src and src.exists():
            im = Image.open(src).convert("RGBA")
            if thumb_pt:
                # simulate SwiftUI scaledToFit into pt box (2x for retina-ish)
                tw, th = thumb_pt[0] * 2, thumb_pt[1] * 2
                im_fit = ImageOps.contain(im, (tw, th), Image.Resampling.LANCZOS)
                # center in cell
                paste = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
                px = (cell - im_fit.width) // 2
                py = (cell - im_fit.height) // 2
                paste.alpha_composite(im_fit, (px, py))
                sheet.paste(paste, (x0, y0), paste)
            else:
                im_fit = ImageOps.contain(im, (cell - 12, cell - 12), Image.Resampling.LANCZOS)
                paste = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
                px = (cell - im_fit.width) // 2
                py = (cell - im_fit.height) // 2
                paste.alpha_composite(im_fit, (px, py))
                sheet.paste(paste, (x0, y0), paste)
        draw.text(
            (x0 + 8, y0 + cell + 6),
            DISPLAY_NAMES.get(name, name),
            fill=(244, 247, 250),
        )
    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_path, optimize=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true", help="Overwrite asset PNGs")
    ap.add_argument("--audit-only", action="store_true")
    ap.add_argument("--report", type=Path, default=None)
    ap.add_argument("--fail-on-quality", action="store_true")
    args = ap.parse_args()

    if args.audit_only:
        report = {
            "assets": [
                {"name": n, "display": DISPLAY_NAMES.get(n, n), "after": measure(p), "before": measure(p)}
                for n, p in iter_asset_pngs()
            ]
        }
    else:
        report = run_normalize(write=args.write)

    fails = assert_quality(
        {"assets": [{"name": a["name"], "after": a.get("after") or a.get("before")} for a in report["assets"]]}
    )
    report["quality_failures"] = fails

    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(report, indent=2))
        print(f"wrote {args.report}")

    print(json.dumps({"count": len(report["assets"]), "failures": fails}, indent=2))
    if args.fail_on_quality and fails:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
