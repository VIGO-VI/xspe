# src/lib/svg - pure-Lisp SVG 1.1/2 static parser and path geometry

Package `LIB.SVG` (uses `CL`, `CORE`, `LIB`). Static-subset Common Lisp
(`docs/lisp.md`) over guest memory, with zero external dependencies (part of
upstream issue `#5209`).

This area is intentionally self-contained so it can be split out of the Flash
branch and ingested upstream first.

| File | Contents |
|---|---|
| `package.lisp` | Package definition (`LIB.SVG`). |
| `xml.lisp` | Streaming static-subset XML tokenizer over guest memory: elements, attributes, text, named and numeric entities, and refusal of `<script>` and external URIs (`FMT-E-UNSUPPORTED`). |
| `path.lisp` | SVG path `d` command parser (`M/m`, `L/l`, `H/h`, `V/v`, `C/c`, `S/s`, `Q/q`, `T/t`, `A/a`, `Z/z`) producing absolute segment records into caller-supplied flat typed arrays. |
| `xform.lisp` | 2x3 affine transforms (`matrix`, `translate`, `scale`, `rotate`, `skewX`, `skewY`), range-reduced `cos`/`sin`, and `viewBox` (`xMidYMid meet`) fitting. |
| `color.lisp` | CSS Color 4 parser into extended-range linear sRGB (`#hex`, `rgb`/`rgba`, `color(srgb-linear|display-p3|rec2020 ...)` with gamut matrices, core named colours). |
| `css.lisp` | Zero-allocation inline CSS declaration (`property: value; ...`) iterator over guest memory. |
| `shapes.lisp` | Basic shape emitters (`rect` with optional `rx`/`ry`, `circle`, `ellipse`, `polyline`/`polygon`) feeding into the edge rasteriser. |
| `stroke.lisp` | Stroke expansion (`stroke-width`, `butt`/`round`/`square` caps) for lines and paths. |
| `render.lisp` | End-to-end static SVG document renderer (`svg-render-rgba8`, `svg-render-hdr`) with `<svg>`/`<g>` state stack, `viewBox`, `transform`, presentation attributes, and inline `style="..."`. |
| `rast.lisp` | Zero-allocation analytic scanline coverage rasteriser (non-zero and even-odd fill rules, line/quadratic/cubic flattening) for RGBA8 and linear-light HDR RGBA32F targets. |
| `files.cmake` | Defines `XSPE_SVG` (not appended to `XSPE_LIB` by default). |

## Tests

`lib_svg` and `lower_lib_svg` (`tests/lib/svg/svg.lisp`) verify XML token
parsing, entity decoding, script refusal, and path `d` command parsing across
absolute/relative lines, cubics, quadratics, smooth curves, arcs, and
`Z`/`z`, both evaluated and lowered to C99.

## Gaps

- CSS style declarations (`style="..."`, `<style>`) and CSS Color 4 parsing
  are not implemented yet.
- 2x3 affine transforms, `viewBox` fitting, stroke expansion, analytic
  scanline coverage rasterisation (RGBA8 and linear-light HDR), gradients,
  `clipPath`, `mask`, `<text>` via `src/lib/truetype.lisp`, and optional
  `core:grv` GPU compute offload (`#5213`) are not implemented yet.
