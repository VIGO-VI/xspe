;;;; globals.lisp - the global variables of the machine, for the roots of the collector (tools/flashgen/globals.py).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Do not edit: run the generator.

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *flash-globals*
    '(isa.avm2::*atom-cap* isa.avm2::*atom-n* isa.avm2::*atom-tab* isa.avm2::*avm2-defined*
      isa.avm2::*avm2-dmem* isa.avm2::*avm2-dmem-len* isa.avm2::*avm2-dom* isa.avm2::*avm2-intfs*
      isa.avm2::*avm2-optab* isa.avm2::*avm2-res-tag* isa.avm2::*avm2-res-val* isa.avm2::*exc-var*
      isa.avm2::*ic-ent* isa.avm2::*ic-key* isa.avm2::*ic-vt* isa.avm2::*mn-atom* isa.avm2::*mn-attr*
      isa.avm2::*mn-idx* isa.avm2::*mn-key* isa.avm2::*mn-ktag* isa.avm2::*mn-kval* isa.avm2::*mn-ns*
      isa.avm2::*mn-set* isa.avm2::*mn-unit* isa.avm2::*str-tmp* isa.avm2::*tr-disp* isa.avm2::*tr-kind*
      isa.avm2::*tr-meta* isa.avm2::*tr-method* isa.avm2::*tr-name* isa.avm2::*tr-slot* isa.avm2::*tr-type*
      isa.avm2::*tr-vindex* isa.avm2::*tr-vkind* *adpcm-idx* *adpcm-idxoff* *adpcm-smp* *adpcm-st* *adpcm-step*
      *amf-objn* *amf-objs* *amf-r-ba* *amf-rbad* *amf-rdat* *amf-rlen* *amf-rpos* *amf-rtag* *amf-rval*
      *amf-strn* *amf-strs* *amf-trait-cls* *amf-trait-cnt* *amf-trait-dyn* *amf-trait-ext* *amf-trait-mem*
      *amf-traitn* *amf-w-cap* *amf-w-dat* *amf-w-len* *amf-w-o* *amf-w-pos* *amf-w-seal-name* *amf-w-seal-slot*
      *amf0-objn* *amf0-objs* *amf0-w-objn* *amf0-w-objs* *atf-at* *atf-end* *audio-on* *audio-phase*
      *audio-rest* *avm1-array-class* *avm1-array-proto* *avm1-bool-class* *avm1-clip-key* *avm1-date-class*
      *avm1-drag-haslim* *avm1-drag-lock* *avm1-drag-mid* *avm1-drag-offx* *avm1-drag-offy* *avm1-drag-x0*
      *avm1-drag-x1* *avm1-drag-y0* *avm1-drag-y1* *avm1-drop-ea* *avm1-drop-len* *avm1-empty-str*
      *avm1-fn-apply-method* *avm1-fn-call-method* *avm1-fn-class* *avm1-fn-proto* *avm1-hover* *avm1-key-alpha*
      *avm1-key-background* *avm1-key-bgcolor* *avm1-key-border* *avm1-key-bordercolor* *avm1-key-droptarget*
      *avm1-key-duration* *avm1-key-fontsize* *avm1-key-htmltext* *avm1-key-lv* *avm1-key-mcl* *avm1-key-ondata*
      *avm1-key-ondragout* *avm1-key-ondragover* *avm1-key-onkeydown* *avm1-key-onkeyup* *avm1-key-onload*
      *avm1-key-onloadcomplete* *avm1-key-onloaderror* *avm1-key-onloadinit* *avm1-key-onloadprogress*
      *avm1-key-onloadstart* *avm1-key-onmousedown* *avm1-key-onmousemove* *avm1-key-onmouseup*
      *avm1-key-onpress* *avm1-key-onrelease* *avm1-key-onreleaseoutside* *avm1-key-onrollout*
      *avm1-key-onrollover* *avm1-key-onsoundcomplete* *avm1-key-onunload* *avm1-key-position* *avm1-key-text*
      *avm1-key-textcolor* *avm1-key-tfhtml* *avm1-key-tfhtmlsrc* *avm1-key-tftext* *avm1-key-variable*
      *avm1-key-visible* *avm1-key-wordwrap* *avm1-key-x* *avm1-key-xmouse* *avm1-key-xscale* *avm1-key-y*
      *avm1-key-ymouse* *avm1-key-yscale* *avm1-lit-cache* *avm1-lit-map* *avm1-lit-next* *avm1-load-buf*
      *avm1-load-len* *avm1-load-mid* *avm1-load-n* *avm1-local-px* *avm1-local-py* *avm1-lv-mid* *avm1-lv-used*
      *avm1-lvq-buf* *avm1-lvq-len* *avm1-lvq-mid* *avm1-lvq-n* *avm1-lvq-obj* *avm1-math-obj*
      *avm1-mcl-listener-n* *avm1-mcl-listeners* *avm1-mcl-lmid* *avm1-mcl-mid* *avm1-mcl-used* *avm1-miss-call*
      *avm1-miss-call-n* *avm1-ml-buf* *avm1-ml-len* *avm1-ml-loader* *avm1-ml-mid* *avm1-ml-n*
      *avm1-mouse-listeners* *avm1-mouse-n* *avm1-mouse-obj* *avm1-mouse-visible* *avm1-movieclip-proto*
      *avm1-num-class* *avm1-object-class* *avm1-object-proto* *avm1-pressed* *avm1-shared-obj* *avm1-str-class*
      *avm1-textformat-proto* *avm1-tf-flag* *avm1-tf-fp-hash* *avm1-tf-fp-len* *avm1-tf-read-has*
      *avm1-tf-read-val* *avm1-tf-span-e* *avm1-tf-span-n* *avm1-tf-span-s* *avm1-tf-span-v* *avm1-xml-class*
      *avm1-xml-depth* *avm1-xml-doc* *avm1-xml-done* *avm1-xml-ent-len* *avm1-xml-ignore* *avm1-xml-len*
      *avm1-xml-open* *avm1-xml-pos* *avm1-xml-proto* *avm1-xml-selfclose* *avm1-xml-status* *avm1-xml-str*
      *avm1-xmlnode-class* *avm1-xmlnode-proto* *avm1-xmlq-buf* *avm1-xmlq-len* *avm1-xmlq-mid* *avm1-xmlq-n*
      *avm1-xmlq-obj* *bd-unpremul-factor* *bdturb-grad* *bdturb-ready* *bdturb-seed* *bdturb-sel*
      *bitmap-dec-h* *bitmap-dec-w* *bits-x* *bits-x1* *bits-y* *bits-y1* *bm-af* *bm-bf* *bm-bh* *bm-bw*
      *bm-cf* *bm-det* *bm-df* *bm-du* *bm-dv* *bm-ef* *bm-ff* *bm-ok* *bm-pic* *bm-rep* *bm-smooth* *btn-aea*
      *btn-alen* *btn-an* *btn-char* *btn-cond* *btn-draw-ent* *btn-flags* *btn-mat* *btn-n* *btn-spr-ent*
      *btn-spr-mid* *btn-spr-rec* *btn-spr-st* *button-rec* *cast-cap* *cast-n* *cast-tab* *cb-any* *cb-maxx*
      *cb-maxy* *cb-minx* *cb-miny* *ch-count* *ch-data* *ch-dict* *ch-ea* *ch-h* *ch-id* *ch-len* *ch-slot*
      *ch-type* *ch-w* *clip-base* *clip-cur* *clip-end* *clip-mask* *clip-mask-ea* *clip-mode* *clip-n*
      *cls-groups* *cls-index* *cls-recs* *cls-table* *color-fields* *cr-n* *cr-over* *cr-w* *cr-x* *cx*
      *date-names* *date-rt* *date-rv* *dl* *dp-d* *dp-h* *dp-mi* *dp-mo* *dp-s* *dp-y* *dp-zone* *dr-cur-f*
      *dr-cur-l* *dr-ef* *dr-el* *dr-en* *dr-fbh* *dr-fbpx* *dr-fbw* *dr-fcol* *dr-fkind* *dr-fmat* *dr-fn*
      *dr-fsmooth* *dr-lcol* *dr-ln* *dr-lw* *dr-open* *dr-sx* *dr-sy* *dr-x* *dr-x0* *dr-x1* *dr-y* *dr-y0*
      *dr-y1* *drag-bound* *drag-dx* *drag-dy* *drag-obj* *drag-x0* *drag-x1* *drag-y0* *drag-y1* *dt-flags*
      *env-l* *env-pos* *env-r* *et-draw-depth* *et-draw-over* *et-draw-stk* *et-draw-tabs* *et-ent-code*
      *et-ent-end* *et-p-self* *et-px-ok* *et-scan-align* *et-scan-avail* *et-scan-cols* *et-scan-depth*
      *et-scan-gaps* *et-scan-indent* *et-scan-leading* *et-scan-left* *et-scan-over* *et-scan-soft*
      *et-scan-stk* *et-scan-stops* *et-scan-tabs* *et-tab-col* *et-tab-delta* *et-tf-b* *et-tf-i* *et-tf-l*
      *et-tf-lead* *et-tf-mask* *et-tf-r* *et-tf-stops* *et-utf8-code* *et-utf8-len* *event-ctors* *event-texts*
      *fa-len* *fa-n* *fa-pay* *fb-ea* *fb-h* *fb-ok* *fb-w* *fg-buf* *fg-ea* *fg-len* *flash-bg* *flash-insns*
      *flash-slices* *flash-stage-h* *flash-stage-w* *g3-tmp* *gc-no-roots* *gd-a* *gd-b* *gd-c* *gd-d* *gd-du*
      *gd-dv* *gd-e* *gd-f* *gd-lut* *gd-ok* *hf-av-end* *hf-av-has* *hf-av-start* *hf-buf* *hf-condense*
      *hf-cur* *hf-depth* *hf-fmt* *hf-int-has* *hf-int-val* *hf-last-newline* *hf-lastspace* *hf-mid*
      *hf-multiline* *hf-node-lastspace* *hf-open* *hf-out* *hf-pending-space* *hf-span-count* *hf-span-start*
      *hf-started* *hf-stk* *hf-swfver* *hf-tags* *hle-aabb-x0* *hle-aabb-x1* *hle-aabb-y0* *hle-aabb-y1*
      *hle-af-buf* *hle-af-cap* *hle-alpha-str* *hle-alphas-str* *hle-amf-alias-n* *hle-amf-alias-rec*
      *hle-amf-alias-str* *hle-angle-str* *hle-array-class* *hle-avm1-atag* *hle-avm1-aval* *hle-avm1-ctor-tag*
      *hle-avm1-effcx* *hle-avm1-ftag* *hle-avm1-fval* *hle-avm1-mx* *hle-avm1-rect* *hle-avm1-trmat*
      *hle-avm1-wtag* *hle-avm1-wval* *hle-avm2-fs-last* *hle-avm2-snap-flabel* *hle-avm2-snap-frame*
      *hle-avm2-snap-label* *hle-avm2-snap-n* *hle-avm2-snap-next* *hle-avm2-snap-obj* *hle-avm2-snap-total*
      *hle-ba-encoding-str* *hle-bd-px-str* *hle-bd-tr-str* *hle-bevelfilter-class* *hle-bfpx-str*
      *hle-bfrep-str* *hle-bfsmo-str* *hle-bh-str* *hle-bias-str* *hle-bitmap-class* *hle-bitmapdata-class*
      *hle-bloaded-str* *hle-blurfilter-class* *hle-blurx-str* *hle-blury-str* *hle-bmpdata-str* *hle-bnd-any*
      *hle-bnd-x0* *hle-bnd-x1* *hle-bnd-y0* *hle-bnd-y1* *hle-botext-str* *hle-bounds-str* *hle-btotal-str*
      *hle-bw-str* *hle-bytearray-class* *hle-bytecode-str* *hle-cb-active* *hle-cb-argc* *hle-cb-argt*
      *hle-cb-argv* *hle-cb-delay* *hle-cb-due* *hle-cb-fn* *hle-cb-id* *hle-cb-n* *hle-cb-repeat*
      *hle-channels-str* *hle-clamp-str* *hle-cli-str* *hle-clip-n* *hle-clip-obj* *hle-clip-rec*
      *hle-cloader-str* *hle-colormatrixfilter-class* *hle-colors-str* *hle-complete-str* *hle-componentx-str*
      *hle-componenty-str* *hle-content-str* *hle-conv-mat* *hle-convolutionfilter-class* *hle-count-str*
      *hle-curcount-str* *hle-data-str* *hle-date-class* *hle-delay-str* *hle-dformat-str* *hle-dict-n*
      *hle-dict-obj* *hle-dict-weak* *hle-dictionary-class* *hle-displacementmapfilter-class*
      *hle-display-class* *hle-distance-str* *hle-divisor-str* *hle-dmem* *hle-dropshadowfilter-class*
      *hle-dtf-str* *hle-due-str* *hle-edit-text-ea* *hle-edit-text-len* *hle-ef-frame*
      *hle-elementformat-class* *hle-error-class* *hle-ev-bubbles-str* *hle-ev-cancelable-str* *hle-ev-ct-str*
      *hle-ev-defprev-str* *hle-ev-path* *hle-ev-phase-str* *hle-ev-plan-ev* *hle-ev-plan-fv* *hle-ev-plan-n*
      *hle-ev-plan-obj* *hle-ev-plan-phase* *hle-ev-relobj-str* *hle-ev-stop-str* *hle-ev-stopimm-str*
      *hle-ev-stopph-str* *hle-ev-target-str* *hle-event-class* *hle-eventobj-class* *hle-fill-str*
      *hle-filtercolor-str* *hle-filtermatrix-str* *hle-filters-str* *hle-first-str* *hle-flt-buf* *hle-flt-cap*
      *hle-flt-level* *hle-fn-str* *hle-focus* *hle-focusin-str* *hle-focusout-str* *hle-font-class*
      *hle-font-list* *hle-font-list-n* *hle-font-reg-max* *hle-font-reg-n* *hle-font-reg-slots*
      *hle-font-slot-str* *hle-font3x5* *hle-font5x7* *hle-fontcolor-str* *hle-fontname-str* *hle-fontsize-str*
      *hle-fs-fn* *hle-fs-frame* *hle-fs-goto* *hle-fs-last-clip* *hle-fs-n* *hle-fs-obj* *hle-fs-play*
      *hle-fs-run* *hle-gb-any* *hle-gb-nostroke* *hle-gb-x0* *hle-gb-x1* *hle-gb-y0* *hle-gb-y1* *hle-gbuf-cap*
      *hle-gbuf-ea* *hle-gfp-str* *hle-glowfilter-class* *hle-gradf-alpha* *hle-gradf-col* *hle-gradf-la*
      *hle-gradf-lb* *hle-gradf-lg* *hle-gradf-lr* *hle-gradf-ratio* *hle-gradientbevelfilter-class*
      *hle-gradientglowfilter-class* *hle-graphics-str* *hle-hideobject-str* *hle-hit-a* *hle-hit-b* *hle-hit-c*
      *hle-hit-d* *hle-hit-lx* *hle-hit-ly* *hle-hit-path* *hle-hit-tx* *hle-hit-ty* *hle-hlalpha-str*
      *hle-hlcolor-str* *hle-html-str* *hle-in-a* *hle-in-b* *hle-in-c* *hle-in-kind* *hle-in-n* *hle-in-obj*
      *hle-in-typ* *hle-index-str* *hle-init-str* *hle-inner-str* *hle-input-def-key* *hle-input-def-kind*
      *hle-input-def-obj* *hle-input-ev* *hle-input-str* *hle-inputs-str* *hle-ioerror-str* *hle-keydown-str*
      *hle-keyfocuschange-str* *hle-keyup-str* *hle-kind-str* *hle-knockout-str* *hle-last-str* *hle-lc-str*
      *hle-leftext-str* *hle-lin-srgb* *hle-loader-class* *hle-loaderinfo* *hle-loaderinfo-class*
      *hle-loadurl-str* *hle-lw-str* *hle-ma-str* *hle-mapbitmap-str* *hle-mappoint-str* *hle-mask-buf*
      *hle-mask-cap* *hle-mask-check-depth* *hle-mask-level* *hle-mask-str* *hle-mask-use-n* *hle-mask-use-obj*
      *hle-mask-use-ready* *hle-mask-walk-left* *hle-matrix-class* *hle-matrixx-str* *hle-matrixy-str*
      *hle-mb-str* *hle-mc-str* *hle-md-str* *hle-mode-str* *hle-more-class* *hle-mousechildren-str*
      *hle-mousedown-str* *hle-mouseenabled-str* *hle-mousefocuschange-str* *hle-mov-path* *hle-mtx-str*
      *hle-mty-str* *hle-name-str* *hle-namespace-class* *hle-netconn-class* *hle-netstream-class*
      *hle-next-str* *hle-nextp-str* *hle-object-class* *hle-onenter-str* *hle-open-str* *hle-os-glyph-adv*
      *hle-params-str* *hle-parent-str* *hle-pend-ev-ev* *hle-pend-ev-fv* *hle-pend-ev-n* *hle-pend-ev-obj*
      *hle-pend-ev-phase* *hle-pend-n* *hle-pend-obj* *hle-pend-obj2* *hle-pend-typ* *hle-pending-str*
      *hle-pf-str* *hle-pl-str* *hle-pn-str* *hle-point-class* *hle-precision-str* *hle-preservealpha-str*
      *hle-progress-str* *hle-qname-class* *hle-quality-str* *hle-ratios-str* *hle-re-best-caps* *hle-re-br-str*
      *hle-re-bt-split-code* *hle-re-bt-split-n* *hle-re-bt-split-pc* *hle-re-bt-split-pos* *hle-re-bt-steps*
      *hle-re-cap-n* *hle-re-code* *hle-re-code-str* *hle-re-cur* *hle-re-cur-caps* *hle-re-da-str*
      *hle-re-flags-str* *hle-re-fo* *hle-re-fs* *hle-re-g-str* *hle-re-global-str* *hle-re-gmap*
      *hle-re-has-backref* *hle-re-hold-caps* *hle-re-ic-str* *hle-re-init-caps* *hle-re-ladepth*
      *hle-re-last-str* *hle-re-mark* *hle-re-matched* *hle-re-mend* *hle-re-ml-str* *hle-re-mstart* *hle-re-n*
      *hle-re-n-str* *hle-re-ngroups* *hle-re-ok* *hle-re-outn* *hle-re-p* *hle-re-pi* *hle-re-plen*
      *hle-re-save-caps* *hle-re-seed* *hle-re-seed-caps* *hle-re-seedn* *hle-re-source-str* *hle-re-stamp*
      *hle-re-sub-caps* *hle-re-sv-cur* *hle-re-sv-cur-caps* *hle-re-sv-mark* *hle-re-sv-work*
      *hle-re-sv-work-caps* *hle-re-undo-n* *hle-re-undo-slot* *hle-re-undo-val* *hle-re-warned* *hle-re-work*
      *hle-re-work-caps* *hle-rect-class* *hle-regexp-class* *hle-render-nodes* *hle-render-sig*
      *hle-render-valid* *hle-repeat-str* *hle-responseurl-str* *hle-rh-str* *hle-rightext-str* *hle-rot-str*
      *hle-running-str* *hle-rw-str* *hle-rx-str* *hle-ry-str* *hle-scalex-str* *hle-scaley-str*
      *hle-scroll-buf* *hle-scroll-cap* *hle-scroll-level* *hle-scrollrect-str* *hle-shader-class*
      *hle-shader-str* *hle-shaderdata-class* *hle-shaderfilter-class* *hle-shaderinput-class*
      *hle-shaderjob-class* *hle-shaderparameter-class* *hle-shalpha-str* *hle-shcolor-str*
      *hle-snd-buffering-str* *hle-snd-bytes-str* *hle-snd-ch-str* *hle-snd-length-str* *hle-snd-loaded-str*
      *hle-snd-pos-str* *hle-snd-slot-str* *hle-snd-sound-str* *hle-snd-trans-str* *hle-sndcomplete-str*
      *hle-sound-class* *hle-soundchannel-class* *hle-soundtransform-class* *hle-srgb-lin* *hle-st-ll-str*
      *hle-st-lr-str* *hle-st-pan-str* *hle-st-rl-str* *hle-st-rr-str* *hle-st-vol-str* *hle-stage*
      *hle-stage-class* *hle-status-str* *hle-strength-str* *hle-string-class* *hle-stylesheet-class*
      *hle-swf-active* *hle-swf-avm1-root* *hle-swf-avm1-skip* *hle-swf-avm1-sv-glob* *hle-swf-avm1-sv-keys*
      *hle-swf-avm1-sv-rtags* *hle-swf-avm1-sv-rvals* *hle-swf-avm1-sv-scalar* *hle-swf-avm1-sv-tags*
      *hle-swf-avm1-sv-tf-flag* *hle-swf-avm1-sv-tf-path* *hle-swf-avm1-sv-tmd* *hle-swf-avm1-sv-tmf*
      *hle-swf-avm1-sv-tmi* *hle-swf-avm1-sv-tmu* *hle-swf-avm1-sv-vals* *hle-swf-avm1-used*
      *hle-swf-avm1-vm-slot* *hle-swf-bd* *hle-swf-bmp* *hle-swf-content* *hle-swf-frame* *hle-swf-h*
      *hle-swf-initdone* *hle-swf-ix* *hle-swf-n* *hle-swf-owner* *hle-swf-playing* *hle-swf-px*
      *hle-swf-save-dl* *hle-swf-sv-audio* *hle-swf-sv-bg* *hle-swf-sv-ch-count* *hle-swf-sv-ch-data*
      *hle-swf-sv-ch-dict* *hle-swf-sv-ch-ea* *hle-swf-sv-ch-h* *hle-swf-sv-ch-id* *hle-swf-sv-ch-len*
      *hle-swf-sv-ch-slot* *hle-swf-sv-ch-type* *hle-swf-sv-ch-w* *hle-swf-sv-clip-cur* *hle-swf-sv-clip-end*
      *hle-swf-sv-clip-mask* *hle-swf-sv-clip-mask-ea* *hle-swf-sv-clip-mode* *hle-swf-sv-clip-n*
      *hle-swf-sv-fb-ea* *hle-swf-sv-fb-h* *hle-swf-sv-fb-ok* *hle-swf-sv-fb-w* *hle-swf-sv-fmt-verbose*
      *hle-swf-sv-ld-bg* *hle-swf-sv-ld-blen* *hle-swf-sv-ld-body* *hle-swf-sv-ld-fps* *hle-swf-sv-ld-frames*
      *hle-swf-sv-ld-has-bg* *hle-swf-sv-ld-ix* *hle-swf-sv-ld-jt-ea* *hle-swf-sv-ld-jt-len*
      *hle-swf-sv-ld-raw-len* *hle-swf-sv-ld-ver* *hle-swf-sv-mv-char* *hle-swf-sv-mv-count*
      *hle-swf-sv-mv-cursor* *hle-swf-sv-mv-depth* *hle-swf-sv-mv-dict* *hle-swf-sv-mv-dict-own*
      *hle-swf-sv-mv-draw-mid* *hle-swf-sv-mv-end* *hle-swf-sv-mv-fb* *hle-swf-sv-mv-frame*
      *hle-swf-sv-mv-fresh* *hle-swf-sv-mv-insns* *hle-swf-sv-mv-obj* *hle-swf-sv-mv-overflow*
      *hle-swf-sv-mv-parent* *hle-swf-sv-mv-pic* *hle-swf-sv-mv-pic-h* *hle-swf-sv-mv-pic-w*
      *hle-swf-sv-mv-playing* *hle-swf-sv-mv-start* *hle-swf-sv-mv-total* *hle-swf-sv-mv-used*
      *hle-swf-sv-mx-base* *hle-swf-sv-stage-h* *hle-swf-sv-stage-w* *hle-swf-sv-swfix* *hle-swf-total*
      *hle-swf-w* *hle-sx-str* *hle-sy-str* *hle-tab-custom* *hle-tab-indexed* *hle-tab-key* *hle-tab-n*
      *hle-tab-obj* *hle-tabchildren-str* *hle-tabenabled-str* *hle-tabindex-str* *hle-tdone-str* *hle-text-str*
      *hle-textblock-class* *hle-textcolor-str* *hle-textfield-class* *hle-textformat-class*
      *hle-textline-class* *hle-tf-alpha* *hle-tf-bh* *hle-tf-bw* *hle-tf-path* *hle-tf-sx* *hle-tf-sy*
      *hle-tf-vis* *hle-tf-wx* *hle-tf-wy* *hle-time-str* *hle-timer-class* *hle-timer-ev-str* *hle-timer-n*
      *hle-timerdone-ev-str* *hle-timers* *hle-topext-str* *hle-type-str* *hle-udata-str* *hle-ureq-str*
      *hle-url-path-len* *hle-url-read-len* *hle-url-str* *hle-urlloader-class* *hle-urlrequest-class*
      *hle-urlvariables-class* *hle-utf8-code* *hle-utf8-len* *hle-value-str* *hle-vector-class*
      *hle-video-class* *hle-visible-str* *hle-wrap-str* *hle-x-str* *hle-x2-str* *hle-xml-class*
      *hle-xmllist-class* *hle-y-str* *hle-y2-str* *hs-a* *hs-b* *hs-buf* *hs-digs* *hs-font* *hs-i* *hs-out*
      *hs-p* *hs-tf* *hs-u* *http-body-len* *http-hdr-skip* *http-remote-warned* *http-tls-warned*
      *key-block-down* *key-block-up* *key-char* *key-down* *key-listeners* *key-lit* *key-n* *key-obj*
      *key-str-down* *key-str-up* *ld-bg* *ld-blen* *ld-body* *ld-doc* *ld-dom* *ld-exp-cid* *ld-exp-ea*
      *ld-exp-len* *ld-exp-n* *ld-fps* *ld-frames* *ld-has-bg* *ld-ix* *ld-jt-ea* *ld-jt-len* *ld-pdom*
      *ld-raw-len* *ld-ver* *listen-any* *loc-a* *loc-b* *loc-c* *loc-d* *loc-tx* *loc-ty* *math-rand*
      *morph-ratio* *mouse-click-at* *mouse-clicked* *mouse-over* *mouse-pressed* *movie-avm2-clip*
      *movie-mask-buf* *movie-mask-cap* *movie-mask-level* *movie-mask-path* *movie-mask-stack*
      *movie-mask-stack-depth* *mv-act-ea* *mv-act-len* *mv-act-state* *mv-char* *mv-count* *mv-cur-dict*
      *mv-cur-movie* *mv-cursor* *mv-cxform* *mv-cxform-on* *mv-depth* *mv-dict* *mv-dict-own* *mv-draw-mid*
      *mv-end* *mv-fb-alloc-p* *mv-frame* *mv-fresh* *mv-gone* *mv-gone-id* *mv-gone-n* *mv-goto-pending*
      *mv-insns* *mv-kept* *mv-label-ea* *mv-label-len* *mv-level-mid* *mv-made* *mv-obj* *mv-overflow*
      *mv-parent* *mv-pic* *mv-pic-h* *mv-pic-w* *mv-playing* *mv-render-nodes* *mv-render-sig*
      *mv-render-valid* *mv-seq* *mv-seq-next* *mv-spare* *mv-start* *mv-sync-on* *mv-sync-props* *mv-total*
      *mv-used* *mx-base* *mx-stack* *nat-pos* *ns-acodec* *ns-conn* *ns-cur* *ns-dur* *ns-ea* *ns-h* *ns-ix*
      *ns-len* *ns-obj* *ns-on* *ns-paused* *ns-remote-warned* *ns-ts* *ns-vcodec* *ns-vid-obj* *ns-w* *oe-mid*
      *oe-seq* *opt-vec2d-aa* *os-glyph-adv-tw* *os-glyph-buf* *pbj-bad* *pbj-coord-flag* *pbj-coord-mask*
      *pbj-coord-reg* *pbj-dkind* *pbj-dmask* *pbj-dmat* *pbj-dst* *pbj-ea* *pbj-else-stack* *pbj-fmax*
      *pbj-freg* *pbj-if-depth* *pbj-if-stack* *pbj-imax* *pbj-imm* *pbj-in-cnt* *pbj-in-kind* *pbj-in-len*
      *pbj-in-mask* *pbj-in-mat* *pbj-in-n* *pbj-in-off* *pbj-in-reg* *pbj-inval* *pbj-ireg* *pbj-job*
      *pbj-job-ea* *pbj-job-nch* *pbj-job-vec* *pbj-jump* *pbj-len* *pbj-meta-count* *pbj-meta-f* *pbj-meta-i*
      *pbj-meta-kind* *pbj-meta-s* *pbj-name* *pbj-name-len* *pbj-nops* *pbj-op* *pbj-out-flag* *pbj-out-kind*
      *pbj-out-mask* *pbj-out-mode* *pbj-out-reg* *pbj-pos* *pbj-samp* *pbj-skind* *pbj-smat* *pbj-src*
      *pbj-ssize* *pbj-sswz* *pbj-tex-ch* *pbj-tex-h* *pbj-tex-index* *pbj-tex-kind* *pbj-tex-le* *pbj-tex-len*
      *pbj-tex-n* *pbj-tex-nch* *pbj-tex-obj* *pbj-tex-off* *pbj-tex-src* *pbj-tex-valid* *pbj-tex-w* *pbj-tf*
      *pbj-tmp16* *pbj-tmp4* *pbj-x1* *pbj-x1k* *pbj-x1w* *pbj-x2* *pbj-x2k* *pbj-x2w* *pick-kids* *pick-n*
      *prop-color* *pt-x* *pt-y* *ptr-down* *ptr-seen* *ptr-x* *ptr-y* *ras-front* *ras-in* *ras-poly* *ras-tag*
      *ras-test-sten* *ras-tri* *ras-vtx* *ras-xy* *ras-z* *row-head* *row-next* *rt-abc-count* *rt-abc-cur*
      *rt-abc-ea* *rt-abc-end* *rt-abc-lazy* *rt-abc-len* *rt-abc-slice* *rt-abcs* *rt-arg* *rt-avm1* *rt-avm2*
      *rt-dir-ea* *rt-dir-len* *rt-doc-done* *rt-find-tag* *rt-find-val* *rt-font-cls-key* *rt-font-cls-slot*
      *rt-heap-warn* *rt-main-abc-n* *rt-main-abcs* *rt-name-attr* *rt-name-ea* *rt-name-len* *rt-snd-cls-key*
      *rt-snd-cls-slot* *rt-stop* *rt-swf-bytes* *rt-swf-path-len* *rt-sym-chars* *rt-sym-dict* *rt-sym-ea*
      *rt-sym-head* *rt-sym-len* *rt-sym-n* *rt-sym-name-ea* *rt-sym-name-len* *rt-sym-next* *rt-sym-of* *rt-vm*
      *s3-gaps* *sc-len* *sc-n* *sc-name* *sc-p* *sc-start* *se-count* *se-cx* *se-head* *se-line* *se-live*
      *se-next* *se-over* *se-step* *se-style* *se-tail* *se-x0* *se-x1* *se-y0* *se-y1* *sf-bh* *sf-bmp*
      *sf-bw* *sf-color* *sf-focal* *sf-gcolor* *sf-gn* *sf-gratio* *sf-kind* *sf-last* *sf-mat* *sf-n*
      *sf-smooth* *sf-spread* *sl-color* *sl-head* *sl-last* *sl-n* *sl-tail* *sl-width* *snd-bits* *snd-ch*
      *snd-co* *snd-done* *snd-ea* *snd-ecount* *snd-loops* *snd-n* *snd-on* *snd-out* *snd-owner* *snd-pan*
      *snd-pos* *snd-rate* *snd-step* *snd-tobj* *snd-vol* *snd-wend* *snd-win* *sort-ftag* *sort-fval*
      *sort-keys* *sort-nf* *sort-opt* *timer-clock* *timer-due* *timer-fn* *timer-int* *timer-used* *tree-area*
      *tree-kid* *tree-loose* *tree-names* *tree-new* *tree-point* *tree-sym-dict* *tx-mat* *v2d-gcol*
      *v2d-grat* *v2d-last-sig* *v2d-mode* *v2d-nedge* *v2d-tried* *v2d-why* *v2d-why-seen* *vf-ea* *vf-full*
      *vf-len* *vf-n* *vf-num* *vf-slot* *vid-named* *vm2-err* *vm2-err-seen* *vm2-err-seen-n* *vm2-miss*
      *vm2-miss-n* *vm2-native-dom* *vm2-sync* *xb-cap* *xb-ea* *xb-n* *xml-gone*)))
