"""Smooth-trace EIGHT's generated pixel sprites into vector art (issue #13).

For every sprite in eight/assets/art/placeholder/ this:
  1. asks Godot for the imported sheet and its animations (eight/tools/trace_sprites.gd export),
  2. upscales each frame 4x with EPX/Scale2x (twice), which keeps the palette and turns pixel
     diagonals into clean steps,
  3. traces it with potrace one colour layer at a time, stacked: the bottom layer is the whole
     silhouette and each colour's layer also covers every colour above it, so smoothing never
     opens gaps between colours,
  4. writes the vector sheet (eight/assets/art/traced/svg/<name>.svg, 1 unit = 1 source pixel),
  5. rasterizes the curves at 4 texels per source pixel: anti-aliased silhouette, exact palette
     inks inside (the boss recolour and eye-glow shaders match inks exactly),
  6. has Godot bake the result into res://assets/art/traced/<name>.res and <name>.tres.

Requires Python 3 with numpy, opencv-python-headless and potracer (pip install potracer; a
pure-Python port of potrace, GPL-2.0-or-later, used only as a tool: its output is ours).

Usage, from the repository root:
  python tools/trace_sprites.py <godot executable> [--only name,name] [--preview out.png]
--only traces a few sprites without baking; --preview writes a pixel-vs-traced comparison.
"""

import argparse
import json
import math
import pathlib
import subprocess
import sys
import tempfile

import cv2
import numpy as np
import potrace

ROOT = pathlib.Path(__file__).resolve().parent.parent
SVG_DIR = ROOT / "eight" / "assets" / "art" / "traced" / "svg"
UPSCALE = 4  # EPX passes: 2 -> 4x before tracing
TEXELS = 4  # baked texels per source pixel
SUPERSAMPLE = 4  # coverage samples per texel, per axis
PAD = 1  # source pixels of empty margin around each baked frame (no bleeding, even in mips)
# UI copies of sprites, recoloured to the UI theme (white, silver, blood crimson; no yellow).
# The in-world sprite keeps its colours.
UI_COPIES = {
	"pickup_feather": ("ui_feather", {
		(230, 226, 158): (246, 242, 244),  # cream -> UI heading white
		(220, 205, 147): (220, 213, 218),  # sand -> UI body silver
		(183, 131, 107): (154, 143, 151),  # clay -> UI muted grey
		(153, 81, 84): (179, 20, 44),  # rust -> UI blood crimson
	}),
}
TRACE = {"turdsize": 2, "turnpolicy": potrace.POTRACE_TURNPOLICY_MINORITY, "alphamax": 1.2, "opticurve": True, "opttolerance": 0.2}


def epx(keys: np.ndarray) -> np.ndarray:
	"""Scale2x/EPX on a 2D array of colour keys."""
	p = np.pad(keys, 1, mode="edge")
	c, a, b, l, d = p[1:-1, 1:-1], p[:-2, 1:-1], p[1:-1, 2:], p[1:-1, :-2], p[2:, 1:-1]
	out = np.repeat(np.repeat(c, 2, 0), 2, 1)
	out[0::2, 0::2] = np.where((l == a) & (l != d) & (a != b), a, c)
	out[0::2, 1::2] = np.where((a == b) & (a != l) & (b != d), b, c)
	out[1::2, 0::2] = np.where((d == l) & (d != b) & (l != a), l, c)
	out[1::2, 1::2] = np.where((b == d) & (b != a) & (d != l), d, c)
	return out


def trace_frame(rgba: np.ndarray) -> list:
	"""Returns [(rgb, [curve points...]), ...] bottom to top, in source-pixel units."""
	keys = rgba.astype(np.uint32)
	keys = (keys[..., 0] << 24) | (keys[..., 1] << 16) | (keys[..., 2] << 8) | keys[..., 3]
	keys[rgba[..., 3] < 128] = 0
	for _ in range(int(math.log2(UPSCALE))):
		keys = epx(keys)
	inks, counts = np.unique(keys[keys != 0], return_counts=True)
	order = [int(k) for k in inks[np.argsort(-counts, kind="stable")]]
	layers = []
	for index, ink in enumerate(order):
		mask = np.isin(keys, order[index:])
		curves = []
		for curve in potrace.Bitmap(~mask).trace(**TRACE):
			commands = [("M", [curve.start_point])]
			for segment in curve:
				if segment.is_corner:
					commands.append(("L", [segment.c, segment.end_point]))
				else:
					commands.append(("C", [segment.c1, segment.c2, segment.end_point]))
			curves.append([(op, [(pt.x / UPSCALE, pt.y / UPSCALE) for pt in pts]) for op, pts in commands])
		layers.append(((ink >> 24 & 255, ink >> 16 & 255, ink >> 8 & 255), curves))
	return layers


def flatten(curve: list, scale: float) -> np.ndarray:
	points = []
	current = None
	for op, pts in curve:
		if op == "C":
			p0, p1, p2, p3 = (np.array(p) for p in [current, *pts])
			for t in np.linspace(0.0, 1.0, 12)[1:]:
				points.append((1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3)
		else:
			points.extend(np.array(p) for p in pts)
		current = pts[-1]
	# fillPoly works in fixed point (8 fractional bits) for sub-sample precision.
	return np.round(np.array(points) * scale * 256.0).astype(np.int32)


def rasterize(layers: list, size: tuple, texels: int) -> np.ndarray:
	"""RGBA at `texels` per source pixel: AA silhouette alpha, exact inks inside."""
	w, h = size
	fine = texels * SUPERSAMPLE
	coverage = []
	for _, curves in layers:
		canvas = np.zeros((h * fine, w * fine), np.uint8)
		if curves:
			cv2.fillPoly(canvas, [flatten(c, fine) for c in curves], 255, cv2.LINE_8, shift=8)
		coverage.append(cv2.resize(canvas, (w * texels, h * texels), interpolation=cv2.INTER_AREA).astype(np.float32) / 255.0)
	out = np.zeros((h * texels, w * texels, 4), np.uint8)
	if not layers:
		return out
	alpha = coverage[0]
	# Each texel takes the topmost colour that covers most of its covered area.
	pick = np.zeros(alpha.shape, np.int32)
	for index in range(1, len(layers)):
		pick[coverage[index] >= 0.5 * np.maximum(alpha, 1e-6)] = index
	palette = np.array([ink for ink, _ in layers], np.uint8)
	out[..., :3] = palette[pick]
	out[..., 3] = np.round(alpha * 255.0).astype(np.uint8)
	return out


def svg_path(curves: list) -> str:
	parts = []
	for curve in curves:
		for op, pts in curve:
			parts.append(op + " ".join("%.2f,%.2f" % p for p in pts))
		parts.append("Z")
	return "".join(parts)


def trace_sprite(name: str, sheets: pathlib.Path) -> dict:
	data = json.loads((sheets / (name + ".json")).read_text())
	sheet = cv2.cvtColor(cv2.imread(str(sheets / (name + ".png")), cv2.IMREAD_UNCHANGED), cv2.COLOR_BGRA2RGBA)
	regions = []
	for animation in data["animations"]:
		for frame in animation["frames"]:
			region = tuple(int(v) for v in frame["region"])
			if region not in regions:
				regions.append(region)
	cell_w = max(r[2] for r in regions) + 2 * PAD
	cell_h = max(r[3] for r in regions) + 2 * PAD
	columns = math.ceil(math.sqrt(len(regions)))
	rows = math.ceil(len(regions) / columns)
	size = (columns * cell_w, rows * cell_h)
	baked = np.zeros((size[1] * TEXELS, size[0] * TEXELS, 4), np.uint8)
	moved = {}
	traced = {}
	groups = []
	for index, (x, y, w, h) in enumerate(regions):
		cx, cy = (index % columns) * cell_w + PAD, (index // columns) * cell_h + PAD
		moved[(x, y, w, h)] = [cx, cy, w, h]
		layers = trace_frame(sheet[y:y + h, x:x + w])
		traced[(x, y, w, h)] = layers
		baked[cy * TEXELS:(cy + h) * TEXELS, cx * TEXELS:(cx + w) * TEXELS] = rasterize(layers, (w, h), TEXELS)
		paths = "".join('<path fill="#%02x%02x%02x" fill-rule="evenodd" d="%s"/>' % (*ink, svg_path(c)) for ink, c in layers)
		groups.append('<clipPath id="f%d"><rect width="%d" height="%d"/></clipPath><g transform="translate(%d %d)" clip-path="url(#f%d)">%s</g>' % (index, w, h, cx, cy, index, paths))
	for animation in data["animations"]:
		for frame in animation["frames"]:
			frame["region"] = moved[tuple(int(v) for v in frame["region"])]
	data["size"] = list(size)
	svg = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n<!-- Generated by tools/trace_sprites.py from placeholder_%s.aseprite; see CREDITS.md. -->\n%s\n</svg>\n' % (*size, *size, name, "\n".join(groups))
	return {"first": regions[0], "layout": data, "baked": baked, "svg": svg, "traced": traced, "sheet": sheet}


def recolour(result: dict, inks: dict) -> dict:
	baked = result["baked"].copy()
	svg = result["svg"]
	for old, new in inks.items():
		baked[np.all(baked[..., :3] == old, axis=-1), :3] = new
		svg = svg.replace('fill="#%02x%02x%02x"' % old, 'fill="#%02x%02x%02x"' % new)
	return {**result, "baked": baked, "svg": svg}


def preview(results: dict, out: pathlib.Path, scale: int = 8) -> None:
	"""Pixel frame (nearest) beside its traced version, one row per sprite (first frame)."""
	tiles = []
	for name, result in results.items():
		x, y, w, h = result["first"]
		pixel = cv2.resize(result["sheet"][y:y + h, x:x + w], (w * scale, h * scale), interpolation=cv2.INTER_NEAREST)
		smooth = rasterize(result["traced"][result["first"]], (w, h), scale)
		tiles.append(np.concatenate([pixel, np.zeros((h * scale, 16, 4), np.uint8), smooth], axis=1))
	width = max(t.shape[1] for t in tiles)
	rows = [np.pad(t, ((8, 8), (0, width - t.shape[1]), (0, 0))) for t in tiles]
	image = np.concatenate(rows, axis=0)
	background = np.full(image.shape[:2] + (3,), (58, 46, 62), np.float32)
	alpha = image[..., 3:4].astype(np.float32) / 255.0
	flat = (image[..., :3] * alpha + background * (1.0 - alpha)).astype(np.uint8)
	cv2.imwrite(str(out), cv2.cvtColor(flat, cv2.COLOR_RGB2BGR))


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	parser.add_argument("godot")
	parser.add_argument("--only", default="")
	parser.add_argument("--preview", default="")
	args = parser.parse_args()
	with tempfile.TemporaryDirectory() as temp:
		work = pathlib.Path(temp)
		godot = [args.godot, "--headless", "--path", str(ROOT / "eight"), "--script", "res://tools/trace_sprites.gd", "--"]
		subprocess.run(godot + ["export", str(work)], check=True)
		names = sorted(p.stem for p in work.glob("*.json"))
		if args.only:
			names = [n for n in names if n in args.only.split(",")]
		results = {}
		for name in names:
			result = trace_sprite(name, work)
			results[name] = result
			print("traced", name, len(result["traced"]), "frames")
		if args.preview:
			preview(results, pathlib.Path(args.preview))
		if args.only:
			return 0
		for name, (copy, inks) in UI_COPIES.items():
			results[copy] = recolour(results[name], inks)
		SVG_DIR.mkdir(parents=True, exist_ok=True)
		for name, result in results.items():
			(SVG_DIR / (name + ".svg")).write_text(result["svg"], newline="\n")
			cv2.imwrite(str(work / (name + ".traced.png")), cv2.cvtColor(result["baked"], cv2.COLOR_RGBA2BGRA))
			(work / (name + ".traced.json")).write_text(json.dumps(result["layout"]))
		subprocess.run(godot + ["bake", str(work)], check=True)
	return 0


if __name__ == "__main__":
	sys.exit(main())
