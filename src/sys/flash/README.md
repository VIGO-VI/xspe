# src/sys/flash: Adobe Flash Player (AVM1 and AVM2)

Package `SYS.FLASH` (uses `CL`, `CORE`, `LIB`). Loads SWF containers (`FWS` uncompressed, `CWS` zlib-compressed and `ZWS` LZMA-compressed via `src/lib/swf.lisp`) and dispatches automatically between ActionScript 1/2 (`src/isa/avm1`) and ActionScript 3 ABC v46.16 (`src/isa/avm2` via `src/lib/abc.lisp`).

| File | Contents |
| --- | --- |
| `link.lisp` | SWF loading, `CWS`/`ZWS` inflation, ABC parsing, AVM1/AVM2 initial frame setup, HLE hooks. |
| `movie.lisp` | SWF movies: the character dictionary, the depth-ordered display list and the timeline of the root and of each placed sprite. |
| `shape.lisp` | `SHAPEWITHSTYLE` edges, the matrix stack, and the scanline software rasterizer into an RGBA picture in guest memory. |
| `draw.lisp` | AVM1 MovieClip drawing API paths per clip, rendered through the shape rasterizer. |
| `bitmap.lisp` | `DefineBitsLossless(2)` bitmaps (palette, RGB15, XRGB/ARGB), decoded once into the heap and sampled through the inverse matrix. |
| `font.lisp` | `DefineFont`/`DefineFont2`/`DefineFont3` glyphs and `DefineText`/`DefineText2` records, drawn by the shape rasterizer. |
| `rt.lisp` | Multiname/global resolution, native call dispatch, `rt-slice`, `rt-run`, `rt-report`. |
| `main.lisp` | Machine entry for `kit` (`-DXSPE_MACHINE=flash`). |
| `hle/flash.lisp` | Core builtins (`trace`, `Math`) in `hle` mode. |

## Gaps

- No morph shapes, true gradient or bitmap fills, clip depth or masks, audio mixer, or button events yet. AVM1 drawing and AVM2 Graphics rasterize solid fills, lines, curves and an averaged gradient fill. Shape and text drawing is a CPU rasterizer; the GPU path through `src/core/gfx` is not wired.
- AVM1 and AVM2 HLE builtins cover display list basics, Graphics fills, lines, curves and path fills, events with one listener per type, Date, SharedObject, ByteArray, String, Array, Vector, Math, JSON, ExternalInterface.call, Font.enumerateFonts, LoaderInfo, AVM2 root/stage binding, AVM2 timeline control for the root movie and the AVM2 Timer class. AVM2 `MovieClip` supports `stop`, `play`, `nextFrame`, `prevFrame`, `gotoAndStop`, `gotoAndPlay`, numeric and label frame targets, `currentFrame`, `totalFrames`, `currentFrameLabel` and `currentLabel`. Frame scripts registered with `addFrameScript` run on the frame they name and after timeline jumps. Placed timeline sprites bind to AVM2 display objects through the SymbolClass class of the character, or the default display class when no class maps the character. Binding sets the instance `name`, its `parent` chain, `root`, `stage` and `loaderInfo`, and adds the instance name as a property of the parent clip. Clip constructors run after the document constructor in placement order. Replacement, removal and AVM2 property transforms of placed clips are not synced to the display list yet. DefineEditText timeline characters render initial text with embedded DefineFont2/3 glyphs, bounds alignment, margins, leading, maxLength, password masking and basic HTML tag stripping. AVM1 variable binding resolves simple and dotted variable paths from globals and the clip parent chain; word wrap, fallback glyphs, HTML entity decoding and font classes are missing. `Loader` decodes a local PNG from `load` or `loadBytes` into a `Bitmap` child with `BitmapData` pixels and sets it as `content` and `loaderInfo.content`; loaded JPEG and SWF data stays a `ByteArray`. Missing: loaded SWF or JPEG display, network loading, filters, AMF readObject/writeObject, Stage3D and full event dispatch.
- AVM2 TextField and TextFormat cover text editing, text metrics and rendering. Text uses a matching embedded DefineFont2/3 glyph or a built-in 3x5 fallback font when no embedded font matches; HTML tags and true glyph advances are approximate. The AVM2 test assembler can append raw SWF tags for font tests.
- `ByteArray` supports read and write of bytes, shorts and ints, `readBytes`/`writeBytes`, the `endian` property, `bytesAvailable`, and zlib `compress`/`uncompress`. LZMA compression is not implemented. `Point`, `Rectangle` and `Matrix` keep their constructor arguments, and `Matrix` supports `identity`, `translate`, `scale`, `rotate`, `concat` and `transformPoint`/`deltaTransformPoint`. `BitmapData` supports fillRect, get/setPixel, get/setPixel32, copyPixels, clone and dispose, and `Bitmap` draws its BitmapData in the display tree. `Sound`, `SoundChannel` and `SoundTransform` play embedded DefineSound characters, with play/stop, length, bytes, position, volume, pan and channel transforms. The mixer does not apply transform volume or pan yet, and SoundChannel does not fire SOUND_COMPLETE. `URLRequest`, `URLLoader`, `URLVariables` and `Loader` read local files and ByteArray input, with text, binary and variables data formats, and complete/ioError events, including a pending event when the listener is added after the call. Loaded Loader content is a ByteArray, not a decoded SWF or image display object, events dispatch after the current frame returns, and progress and open events are not dispatched. `XML` and `XMLList` parse markup for name, localName, child, children, elements, attribute, attributes, text, length, toString, toXMLString, copy and appendChild, with QNameA attribute access and whitespace-only text skipped. Namespaces, descendants, entity decoding and comments are approximate or missing. `RegExp` compiles patterns into a guest-heap NFA and supports literals, classes, ranges, escapes, groups, alternation, anchors, word boundaries and greedy counted repetition with g, i, m and s flags. String match, search, replace and split accept RegExp values. Lookahead, backreferences and capture extraction are not implemented, and matches use the longest alternative. Compilation refuses patterns over 4096 bytes or 512 states and logs a one-time warning.
- AVM2 Graphics lacks `beginBitmapFill` and true gradient rendering. AVM1 `createTextField` creates dynamic text fields that render text with the 3x5 fallback font and `textColor`, positioned and scaled through the clip parent chain, and AVM1 `variable` binding resolves a field's variable path. HTML text, background and border, word wrap, TextFormat and embedded fonts are missing. AVM1 `Sound` supports `new Sound`, `attachSound` on exported DefineSound characters, `start`, `stop`, `setVolume`/`getVolume` and `setPan`/`getPan`; the mixer does not apply volume or pan yet, and offsets, loops, `loadSound`, `position`/`duration`, ID3 and `onSoundComplete` are approximate or missing. AVM1 still lacks drag and hit testing, full onClipEvent coverage, and bitmap fills.

## The command line

`kit [options] IMAGE`. The options and settings of every machine, what the
command line refuses and what a run says first are in
[docs/run.md](../../../docs/run.md#options-of-every-machine). This page has
the machine's own.

<!-- modes -->
Modes: `hle`, `lle` (the first is the default; `-DXSPE_MODE`).

The machine declares no option of its own.
