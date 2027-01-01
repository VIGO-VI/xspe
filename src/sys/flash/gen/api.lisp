;;;; api.lisp - the builtin classes of the Flash API and their members (tools/flashgen/api.py).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Names, types and constant values as [RUFFLE] declares them. Do not edit: run the generator.

(in-package :sys.flash)

(define-builtin-classes
  (""
   ("ArgumentError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("Array" nil (:dynamic) (:static-const "uint" "CASEINSENSITIVE" 1 "DESCENDING" 2 "UNIQUESORT" 4
     "RETURNINDEXEDARRAY" 8 "NUMERIC" 16) (:fn "Array" "concat" "filter" "map" "reverse" "slice")
     (:fn "Boolean" "every" "some") (:fn "void" "forEach" "insertAt") (:fn "int" "indexOf" "lastIndexOf")
     (:fn "String" "join") (:prop "uint" "length") (:fn "*" "pop" "removeAt" "shift" "sort" "sortOn"
     "splice" "toLocaleString" "toString") (:fn "uint" "push" "unshift") (:static-const "int" "length" 1))
   ("Boolean" nil (:final) (:fn "String" "toString") (:fn "Boolean" "valueOf") (:static-const "int"
     "length" 1))
   ("Class" nil (:dynamic :final) (:get "*" "prototype") (:static-const "int" "length" 1))
   ("Date" nil (:dynamic) (:static-const "int" "length" 7) (:static-fn "Number" "parse" "UTC")
     (:fn "Number" "valueOf" "getUTCDay" "getDay" "getTimezoneOffset" "getTime" "setTime" "getFullYear"
     "setFullYear" "getMonth" "setMonth" "getDate" "setDate" "getHours" "setHours" "getMinutes"
     "setMinutes" "getSeconds" "setSeconds" "getMilliseconds" "setMilliseconds" "getUTCFullYear"
     "setUTCFullYear" "getUTCMonth" "setUTCMonth" "getUTCDate" "setUTCDate" "getUTCHours" "setUTCHours"
     "getUTCMinutes" "setUTCMinutes" "getUTCSeconds" "setUTCSeconds" "getUTCMilliseconds"
     "setUTCMilliseconds") (:fn "String" "toString" "toDateString" "toTimeString" "toLocaleString"
     "toLocaleDateString" "toLocaleTimeString" "toUTCString") (:prop "Number" "fullYear" "month" "date"
     "hours" "minutes" "seconds" "milliseconds" "fullYearUTC" "monthUTC" "dateUTC" "hoursUTC"
     "minutesUTC" "secondsUTC" "millisecondsUTC" "time") (:get "Number" "timezoneOffset" "day" "dayUTC")
     (:fn "*" "toJSON"))
   ("DefinitionError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("Error" nil (:dynamic) (:static-fn "String" "getErrorMessage") (:var "*" "name" "message")
     (:get "int" "errorID") (:fn "String" "getStackTrace") (:static-const "int" "length" 1)
     (:static-fn "*" "throwError") (:fn "*" "toString"))
   ("EvalError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("Function" nil (:dynamic :final) (:get "int" "length") (:prop "*" "prototype") (:fn "*" "apply"
     "call" "toString" "toLocaleString") (:static-const "int" "length" 1))
   ("JSON" nil (:final) (:static-fn "Object" "parse") (:static-fn "String" "stringify"))
   ("Math" nil (:final) (:static-const "Number" "E" #x4005BF0A8B145769 "LN10" #x40026BB1BBB55516 "LN2"
     #x3FE62E42FEFA39EF "LOG10E" #x3FDBCB7B1526E50E "LOG2E" #x3FF71547652B82FE "PI" #x400921FB54442D18
     "SQRT1_2" #x3FE6A09E667F3BCD "SQRT2" #x3FF6A09E667F3BCD) (:static-fn "Number" "abs" "acos" "asin"
     "atan" "ceil" "cos" "exp" "floor" "log" "round" "sin" "sqrt" "tan" "atan2" "pow" "max" "min"
     "random"))
   ("Namespace" nil (:final) (:get "*" "prefix") (:get "String" "uri") (:fn "String" "toString" "valueOf")
     (:static-const "*" "length" 2))
   ("Number" nil (:final) (:static-const "Number" "MAX_VALUE" #x7FEFFFFFFFFFFFFF "MIN_VALUE"
     #x0010000000000000 "NaN" #x7FF8000000000000 "NEGATIVE_INFINITY" #xFFF0000000000000
     "POSITIVE_INFINITY" #x7FF0000000000000 "E" #x4005BF0A8B145769 "PI" #x400921FB54442D18 "SQRT2"
     #x3FF6A09E667F3BCD "SQRT1_2" #x3FE6A09E667F3BCD "LN2" #x3FE62E42FEFA39EF "LN10" #x40026BB1BBB55516
     "LOG2E" #x3FF71547652B82FE "LOG10E" #x3FDBCB7B1526E50E) (:static-fn "Number" "abs" "acos" "asin"
     "atan" "atan2" "ceil" "cos" "exp" "floor" "log" "max" "min" "pow" "random" "round" "sin" "sqrt"
     "tan") (:fn "String" "toExponential" "toFixed" "toPrecision" "toString") (:fn "Number" "valueOf")
     (:static-const "int" "length" 1) (:fn "*" "toLocaleString"))
   ("Object" nil (:dynamic) (:fn "Boolean" "isPrototypeOf" "hasOwnProperty" "propertyIsEnumerable")
     (:static-const "int" "length" 1) (:fn "*" "setPropertyIsEnumerable" "toString" "toLocaleString"
     "valueOf"))
   ("QName" nil (:final) (:static-const "*" "length" 2) (:get "String" "localName") (:get "*" "uri")
     (:fn "String" "toString") (:fn "QName" "valueOf"))
   ("RangeError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("ReferenceError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("RegExp" nil (:dynamic) (:get "Boolean" "dotall" "extended" "global" "ignoreCase" "multiline")
     (:prop "int" "lastIndex") (:get "String" "source") (:fn "*" "exec" "toString") (:fn "Boolean" "test")
     (:static-const "int" "length" 1))
   ("SecurityError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("String" nil (:final) (:static-fn "String" "fromCharCode") (:get "int" "length") (:fn "String"
     "charAt" "concat" "replace" "slice" "substr" "substring" "toLocaleLowerCase" "toLocaleUpperCase"
     "toLowerCase" "toUpperCase" "toString" "valueOf") (:fn "Number" "charCodeAt") (:fn "int" "indexOf"
     "lastIndexOf" "localeCompare" "search") (:fn "Array" "match" "split") (:static-const "int" "length"
     1))
   ("SyntaxError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("TypeError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("URIError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("UninitializedError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("VerifyError" "Error" (:dynamic) (:static-const "int" "length" 1))
   ("XML" nil (:dynamic :final) (:static-fn "void" "setSettings") (:static-fn "Object" "settings"
     "defaultSettings") (:fn "Boolean" "hasComplexContent" "hasSimpleContent" "contains") (:fn "XMLList"
     "attribute" "child" "children" "descendants" "text" "attributes" "comments" "elements"
     "processingInstructions") (:fn "XML" "copy" "normalize" "valueOf" "addNamespace" "appendChild"
     "prependChild" "removeNamespace" "replace" "setChildren") (:fn "int" "length" "childIndex") (:fn "*"
     "parent" "toJSON" "setNotification" "namespace" "insertChildAfter" "insertChildBefore")
     (:fn "String" "toString" "toXMLString" "nodeKind") (:fn "Function" "notification")
     (:static-prop "Boolean" "ignoreComments" "ignoreProcessingInstructions" "ignoreWhitespace"
     "prettyPrinting") (:static-prop "int" "prettyIndent") (:fn "Array" "inScopeNamespaces"
     "namespaceDeclarations") (:fn "Object" "localName" "name") (:fn "void" "setLocalName" "setName"
     "setNamespace") (:static-const "*" "length" 1))
   ("XMLList" nil (:dynamic :final) (:fn "int" "length" "childIndex") (:fn "Boolean" "hasComplexContent"
     "hasSimpleContent" "contains") (:fn "XMLList" "child" "children" "copy" "attribute" "attributes"
     "descendants" "text" "comments" "processingInstructions" "elements" "normalize" "valueOf")
     (:fn "String" "toXMLString" "toString" "nodeKind") (:fn "*" "parent" "insertChildAfter"
     "insertChildBefore" "namespace" "toJSON") (:fn "XML" "addNamespace" "appendChild" "prependChild"
     "removeNamespace" "replace" "setChildren") (:fn "Array" "inScopeNamespaces" "namespaceDeclarations")
     (:fn "Object" "localName" "name") (:fn "void" "setLocalName" "setName" "setNamespace")
     (:static-const "*" "length" 1))
   ("int" nil (:final) (:static-const "int" "MIN_VALUE" -2147483648 "MAX_VALUE" 2147483647 "length" 1)
     (:fn "String" "toExponential" "toFixed" "toPrecision" "toString") (:fn "int" "valueOf") (:fn "*"
     "toLocaleString"))
   ("uint" nil (:final) (:static-const "uint" "MIN_VALUE" 0 "MAX_VALUE" 4294967295) (:fn "String"
     "toExponential" "toFixed" "toPrecision" "toString") (:fn "uint" "valueOf") (:static-const "int"
     "length" 1) (:fn "*" "toLocaleString")))
  ("__AS3__.vec"
   ("Vector" nil (:dynamic :final) (:prop "Boolean" "fixed") (:prop "uint" "length") (:fn "Vector"
     "concat" "filter" "reverse" "slice" "sort" "splice") (:fn "Boolean" "every" "some") (:fn "void"
     "forEach" "insertAt") (:fn "Number" "indexOf" "lastIndexOf") (:fn "String" "join" "toLocaleString"
     "toString") (:fn "*" "map" "pop" "shift") (:fn "uint" "push" "unshift") (:fn "Object" "removeAt")))
  ("flash.accessibility"
   ("Accessibility" nil (:final) (:static-fn "void" "sendEvent" "updateProperties")
     (:static-get "Boolean" "active"))
   ("AccessibilityImplementation" nil () (:var "uint" "errno") (:var "Boolean" "stub") (:fn "void"
     "accDoDefaultAction" "accSelect") (:fn "*" "accLocation") (:fn "String" "get_accDefaultAction"
     "get_accName" "get_accValue") (:fn "uint" "get_accFocus" "get_accRole" "get_accState") (:fn "Array"
     "get_accSelection" "getChildIDArray") (:fn "Boolean" "isLabeledBy"))
   ("AccessibilityProperties" nil () (:var "String" "name" "description" "shortcut") (:var "Boolean"
     "silent" "forceSimple" "noAutoLabeling"))
   ("ISearchableText" nil (:interface) (:get "String" "searchText"))
   ("ISimpleTextSelection" nil (:interface) (:get "int" "selectionActiveIndex" "selectionAnchorIndex")))
  ("flash.automation"
   ("AutomationAction" nil () (:prop "String" "type"))
   ("KeyboardAutomationAction" "AutomationAction" () (:static-const "String" "KEY_DOWN" "keyDown"
     "KEY_UP" "keyUp") (:prop "uint" "keyCode"))
   ("MouseAutomationAction" "AutomationAction" () (:static-const "String" "MIDDLE_MOUSE_DOWN"
     "middleMouseDown" "MIDDLE_MOUSE_UP" "middleMouseUp" "MOUSE_DOWN" "mouseDown" "MOUSE_MOVE"
     "mouseMove" "MOUSE_UP" "mouseUp" "MOUSE_WHEEL" "mouseWheel" "RIGHT_MOUSE_DOWN" "rightMouseDown"
     "RIGHT_MOUSE_UP" "rightMouseUp") (:prop "Number" "stageX" "stageY") (:prop "int" "delta"))
   ("StageCapture" "EventDispatcher" () (:static-const "String" "CURRENT" "current" "MULTIPLE" "multiple"
     "NEXT" "next" "RASTER" "raster" "SCREEN" "screen" "STAGE" "stage"))
   ("StageCaptureEvent" "Event" () (:static-const "String" "CAPTURE" "capture") (:get "String" "url")
     (:get "uint" "checksum") (:get "Number" "pts") (:fn "Event" "clone") (:fn "String" "toString")))
  ("flash.concurrent"
   ("Condition" nil (:final) (:static-const "Boolean" "isSupported" 0))
   ("Mutex" nil (:final) (:static-get "Boolean" "isSupported")))
  ("flash.desktop"
   ("Clipboard" nil () (:static-get "Clipboard" "generalClipboard") (:get "Array" "formats") (:fn "void"
     "clear" "clearData") (:fn "Object" "getData") (:fn "Boolean" "hasFormat" "setData" "setDataHandler"))
   ("ClipboardFormats" nil () (:static-const "String" "BITMAP_FORMAT" "air:bitmap" "FILE_LIST_FORMAT"
     "air:file list" "FILE_PROMISE_LIST_FORMAT" "air:file promise list" "HTML_FORMAT" "air:html"
     "RICH_TEXT_FORMAT" "air:rtf" "TEXT_FORMAT" "air:text" "URL_FORMAT" "air:url"))
   ("ClipboardTransferMode" nil () (:static-const "String" "CLONE_ONLY" "cloneOnly" "CLONE_PREFERRED"
     "clonePreferred" "ORIGINAL_ONLY" "originalOnly" "ORIGINAL_PREFERRED" "originalPreferred"))
   ("IFilePromise" nil (:interface) (:get "Boolean" "isAsync") (:get "String" "relativePath") (:fn "void"
     "close" "reportError") (:fn "IDataInput" "open"))
   ("Icon" "EventDispatcher" () (:var "Array" "bitmaps"))
   ("InteractiveIcon" "Icon" () (:get "int" "height" "width"))
   ("NativeApplication" "EventDispatcher" (:final) (:static-get "NativeApplication" "nativeApplication")
     (:static-get "Boolean" "supportsMenu" "supportsDockIcon" "supportsSystemTrayIcon"
     "supportsDefaultApplication" "supportsStartAtLogin") (:fn "void" "exit" "activate"
     "setAsDefaultApplication" "removeAsDefaultApplication") (:get "String" "runtimeVersion"
     "applicationID" "publisherID") (:get "uint" "runtimePatchLevel") (:get "XML" "applicationDescriptor")
     (:prop "Boolean" "autoExit" "startAtLogin" "executeInBackground") (:get "InteractiveIcon" "icon")
     (:prop "String" "systemIdleMode") (:get "NativeWindow" "activeWindow") (:get "Array" "openedWindows")
     (:get "int" "timeSinceLastUserInput") (:prop "int" "idleThreshold") (:fn "Boolean" "copy" "cut"
     "paste" "clear" "selectAll" "isSetAsDefaultApplication") (:fn "String" "getDefaultApplication")
     (:get "Boolean" "isCompiledAOT" "isActive"))
   ("NativeDragManager" nil () (:static-get "Boolean" "isSupported"))
   ("NativeDragOptions" nil () (:var "Boolean" "allowCopy" "allowLink" "allowMove"))
   ("NativeProcess" "EventDispatcher" () (:static-get "Boolean" "isSupported") (:fn "void" "start"))
   ("NativeProcessStartupInfo" nil () (:prop "Vector" "arguments") (:prop "File" "executable"
     "workingDirectory"))
   ("SystemIdleMode" nil (:final) (:static-const "String" "NORMAL" "normal" "KEEP_AWAKE" "keepAwake")))
  ("flash.display"
   ("AVLoader" "Loader" () (:fn "void" "load"))
   ("AVM1Movie" "DisplayObject" () (:fn "*" "call") (:fn "void" "addCallback"))
   ("ActionScriptVersion" nil (:final) (:static-const "uint" "ACTIONSCRIPT2" 2 "ACTIONSCRIPT3" 3))
   ("Bitmap" "DisplayObject" () (:prop "BitmapData" "bitmapData") (:prop "String" "pixelSnapping")
     (:prop "Boolean" "smoothing"))
   ("BitmapData" nil ((:is "IBitmapDrawable")) (:get "int" "height" "width") (:get "Rectangle" "rect")
     (:get "Boolean" "transparent") (:fn "void" "copyPixelsToByteArray" "setPixel" "setPixel32"
     "setPixels" "setVector" "copyChannel" "floodFill" "noise" "colorTransform" "scroll" "lock" "unlock"
     "copyPixels" "draw" "drawWithQuality" "fillRect" "dispose" "applyFilter" "paletteMap" "perlinNoise"
     "merge") (:fn "uint" "getPixel" "getPixel32" "threshold") (:fn "ByteArray" "getPixels" "encode")
     (:fn "Vector" "getVector" "histogram") (:fn "Rectangle" "getColorBoundsRect" "generateFilterRect")
     (:fn "Boolean" "hitTest") (:fn "BitmapData" "clone") (:fn "Object" "compare") (:fn "int"
     "pixelDissolve"))
   ("BitmapDataChannel" nil (:final) (:static-const "uint" "RED" 1 "GREEN" 2 "BLUE" 4 "ALPHA" 8))
   ("BitmapEncodingColorSpace" nil (:final) (:static-const "String" "COLORSPACE_AUTO" "auto"
     "COLORSPACE_4_4_4" "4:4:4" "COLORSPACE_4_2_2" "4:2:2" "COLORSPACE_4_2_0" "4:2:0"))
   ("BlendMode" nil (:final) (:static-const "String" "NORMAL" "normal" "LAYER" "layer" "MULTIPLY"
     "multiply" "SCREEN" "screen" "LIGHTEN" "lighten" "DARKEN" "darken" "ADD" "add" "SUBTRACT" "subtract"
     "DIFFERENCE" "difference" "INVERT" "invert" "OVERLAY" "overlay" "HARDLIGHT" "hardlight" "ALPHA"
     "alpha" "ERASE" "erase" "SHADER" "shader"))
   ("CapsStyle" nil (:final) (:static-const "String" "ROUND" "round" "NONE" "none" "SQUARE" "square"))
   ("ColorCorrection" nil (:final) (:static-const "String" "DEFAULT" "default" "ON" "on" "OFF" "off"))
   ("ColorCorrectionSupport" nil (:final) (:static-const "String" "UNSUPPORTED" "unsupported"
     "DEFAULT_ON" "defaultOn" "DEFAULT_OFF" "defaultOff"))
   ("DisplayObject" "EventDispatcher" ((:is "IBitmapDrawable")) (:prop "AccessibilityProperties"
     "accessibilityProperties") (:prop "Number" "alpha" "height" "scaleY" "width" "scaleX" "x" "y" "z"
     "rotation" "rotationX" "rotationY" "rotationZ" "scaleZ") (:prop "String" "blendMode" "name")
     (:prop "Rectangle" "scale9Grid" "scrollRect") (:get "DisplayObjectContainer" "parent")
     (:get "DisplayObject" "root") (:get "Stage" "stage") (:prop "Boolean" "visible" "cacheAsBitmap")
     (:prop "Object" "metaData" "opaqueBackground") (:get "Number" "mouseX" "mouseY") (:get "LoaderInfo"
     "loaderInfo") (:prop "Array" "filters") (:prop "Transform" "transform") (:prop "DisplayObject"
     "mask") (:fn "Boolean" "hitTestPoint" "hitTestObject") (:fn "Point" "localToGlobal" "globalToLocal"
     "local3DToGlobal") (:fn "Vector" "globalToLocal3D") (:fn "Rectangle" "getBounds" "getRect")
     (:set "Shader" "blendShader"))
   ("DisplayObjectContainer" "InteractiveObject" () (:get "int" "numChildren") (:prop "Boolean"
     "mouseChildren" "tabChildren") (:fn "DisplayObject" "addChild" "addChildAt" "getChildAt"
     "getChildByName" "removeChild" "removeChildAt") (:fn "Boolean" "contains"
     "areInaccessibleObjectsUnderPoint") (:fn "int" "getChildIndex") (:fn "void" "removeChildren"
     "setChildIndex" "swapChildren" "swapChildrenAt" "stopAllMovieClips") (:fn "Array"
     "getObjectsUnderPoint") (:get "TextSnapshot" "textSnapshot"))
   ("FrameLabel" "EventDispatcher" (:final) (:get "String" "name") (:get "int" "frame"))
   ("GradientType" nil (:final) (:static-const "String" "LINEAR" "linear" "RADIAL" "radial"))
   ("Graphics" nil (:final) (:fn "void" "beginBitmapFill" "beginFill" "beginGradientFill"
     "beginShaderFill" "clear" "curveTo" "drawCircle" "drawEllipse" "drawRect" "drawRoundRect" "endFill"
     "lineStyle" "lineTo" "moveTo" "lineGradientStyle" "cubicCurveTo" "copyFrom" "drawPath"
     "drawRoundRectComplex" "drawTriangles" "drawGraphicsData" "lineShaderStyle" "lineBitmapStyle")
     (:fn "Vector" "readGraphicsData"))
   ("GraphicsBitmapFill" nil (:final (:is "IGraphicsFill" "IGraphicsData")) (:var "BitmapData"
     "bitmapData") (:var "Matrix" "matrix") (:var "Boolean" "repeat" "smooth"))
   ("GraphicsEndFill" nil (:final (:is "IGraphicsFill" "IGraphicsData")))
   ("GraphicsGradientFill" nil (:final (:is "IGraphicsFill" "IGraphicsData")) (:var "Array" "alphas"
     "colors" "ratios") (:var "Number" "focalPointRatio") (:var "Matrix" "matrix") (:prop "String" "type"
     "spreadMethod" "interpolationMethod"))
   ("GraphicsPath" nil (:final (:is "IGraphicsPath" "IGraphicsData")) (:var "Vector" "commands" "data")
     (:prop "String" "winding") (:fn "void" "cubicCurveTo" "curveTo" "lineTo" "moveTo" "wideLineTo"
     "wideMoveTo"))
   ("GraphicsPathCommand" nil (:final) (:static-const "int" "NO_OP" 0 "MOVE_TO" 1 "LINE_TO" 2 "CURVE_TO"
     3 "WIDE_MOVE_TO" 4 "WIDE_LINE_TO" 5 "CUBIC_CURVE_TO" 6))
   ("GraphicsPathWinding" nil (:final) (:static-const "String" "EVEN_ODD" "evenOdd" "NON_ZERO" "nonZero"))
   ("GraphicsShaderFill" nil (:final (:is "IGraphicsFill" "IGraphicsData")) (:var "Shader" "shader")
     (:var "Matrix" "matrix"))
   ("GraphicsSolidFill" nil (:final (:is "IGraphicsFill" "IGraphicsData")) (:var "Number" "alpha")
     (:var "uint" "color"))
   ("GraphicsStroke" nil (:final (:is "IGraphicsStroke" "IGraphicsData")) (:var "IGraphicsFill" "fill")
     (:var "Number" "miterLimit" "thickness") (:var "Boolean" "pixelHinting") (:prop "String" "caps"
     "joints" "scaleMode"))
   ("GraphicsTrianglePath" nil (:final (:is "IGraphicsPath" "IGraphicsData")) (:var "Vector" "indices"
     "uvtData" "vertices") (:prop "String" "culling"))
   ("IBitmapDrawable" nil (:interface))
   ("IDrawCommand" nil (:interface))
   ("IGraphicsData" nil (:interface))
   ("IGraphicsFill" nil (:interface))
   ("IGraphicsPath" nil (:interface))
   ("IGraphicsStroke" nil (:interface))
   ("InteractiveObject" "DisplayObject" () (:prop "AccessibilityImplementation"
     "accessibilityImplementation") (:prop "Boolean" "mouseEnabled" "needsSoftKeyboard"
     "doubleClickEnabled" "tabEnabled") (:fn "Boolean" "requestSoftKeyboard") (:prop "Rectangle"
     "softKeyboardInputAreaOfInterest") (:prop "ContextMenu" "contextMenu") (:prop "int" "tabIndex")
     (:prop "Object" "focusRect"))
   ("InterpolationMethod" nil (:final) (:static-const "String" "RGB" "rgb" "LINEAR_RGB" "linearRGB"))
   ("JPEGEncoderOptions" nil (:final) (:var "uint" "quality"))
   ("JPEGXREncoderOptions" nil (:final) (:var "uint" "quantization" "trimFlexBits") (:var "String"
     "colorSpace"))
   ("JointStyle" nil (:final) (:static-const "String" "ROUND" "round" "BEVEL" "bevel" "MITER" "miter"))
   ("LineScaleMode" nil (:final) (:static-const "String" "NORMAL" "normal" "VERTICAL" "vertical"
     "HORIZONTAL" "horizontal" "NONE" "none"))
   ("Loader" "DisplayObjectContainer" () (:get "LoaderInfo" "contentLoaderInfo") (:get "DisplayObject"
     "content") (:fn "void" "load" "loadBytes" "unload" "unloadAndStop" "close" "setChildIndex")
     (:fn "DisplayObject" "addChild" "addChildAt" "removeChild" "removeChildAt")
     (:get "UncaughtErrorEvents" "uncaughtErrorEvents"))
   ("LoaderInfo" "EventDispatcher" () (:get "uint" "actionScriptVersion" "bytesLoaded" "bytesTotal"
     "swfVersion") (:get "ApplicationDomain" "applicationDomain") (:get "DisplayObject" "content")
     (:get "String" "contentType" "url" "loaderURL") (:get "Number" "frameRate") (:get "int" "height"
     "width") (:get "Boolean" "isURLInaccessible" "parentAllowsChild" "sameDomain" "childAllowsParent")
     (:get "ByteArray" "bytes") (:get "Loader" "loader") (:get "Object" "parameters")
     (:get "EventDispatcher" "sharedEvents") (:get "UncaughtErrorEvents" "uncaughtErrorEvents")
     (:fn "Boolean" "dispatchEvent") (:static-fn "LoaderInfo" "getLoaderInfoByDefinition")
     (:prop "Object" "parentSandboxBridge" "childSandboxBridge"))
   ("MorphShape" "DisplayObject" (:final))
   ("MovieClip" "Sprite" (:dynamic) (:get "int" "currentFrame" "framesLoaded" "totalFrames")
     (:get "String" "currentFrameLabel" "currentLabel") (:get "Array" "currentLabels" "scenes")
     (:get "Scene" "currentScene") (:prop "Boolean" "enabled" "trackAsMenu") (:get "Boolean" "isPlaying")
     (:fn "void" "addFrameScript" "gotoAndPlay" "gotoAndStop" "stop" "play" "prevFrame" "nextFrame"
     "prevScene" "nextScene"))
   ("NativeMenu" "EventDispatcher" () (:prop "Array" "items") (:fn "NativeMenuItem" "addItem" "addItemAt"
     "addSubmenu" "addSubmenuAt" "getItemAt" "getItemByName" "removeItem" "removeItemAt")
     (:fn "NativeMenu" "clone") (:fn "Boolean" "containsItem") (:fn "void" "display" "removeAllItems"
     "setItemIndex") (:fn "int" "getItemIndex") (:get "Boolean" "isSupported") (:get "int" "numItems")
     (:get "NativeMenu" "parent"))
   ("NativeMenuItem" "EventDispatcher" () (:prop "Boolean" "enabled" "checked" "isSeparator")
     (:prop "Object" "data") (:prop "String" "keyEquivalent" "label" "name") (:prop "Array"
     "keyEquivalentModifiers") (:prop "int" "mnemonicIndex") (:prop "NativeMenu" "submenu")
     (:get "NativeMenu" "menu"))
   ("NativeWindow" "EventDispatcher" () (:var "Point" "systemMaxSize" "systemMinSize" "minSize" "maxSize")
     (:var "String" "title") (:var "Boolean" "alwaysInFront" "visible") (:prop "Number" "width" "height"
     "x" "y") (:prop "Rectangle" "bounds") (:get "Boolean" "maximizable" "minimizable" "resizable"
     "transparent" "active" "closed" "isSupported" "supportsMenu" "supportsNotification"
     "supportsTransparency") (:get "String" "systemChrome" "type" "displayState" "renderMode")
     (:get "Stage" "stage") (:fn "void" "activate" "close" "maximize" "minimize" "notifyUser" "restore")
     (:fn "Point" "globalToScreen") (:fn "Vector" "listOwnedWindows") (:fn "Boolean" "orderInBackOf"
     "orderInFrontOf" "orderToBack" "orderToFront" "startMove" "startResize") (:get "NativeWindow"
     "owner"))
   ("NativeWindowDisplayState" nil (:final) (:static-const "String" "MAXIMIZED" "maximized" "MINIMIZED"
     "minimized" "NORMAL" "normal"))
   ("NativeWindowInitOptions" nil () (:var "Boolean" "maximizable" "minimizable" "resizable"
     "transparent") (:var "NativeWindow" "owner") (:var "String" "renderMode" "systemChrome" "type"))
   ("NativeWindowSystemChrome" nil (:final) (:static-const "String" "ALTERNATE" "alternate" "NONE" "none"
     "STANDARD" "standard"))
   ("NativeWindowType" nil (:final) (:static-const "String" "LIGHTWEIGHT" "lightweight" "NORMAL" "normal"
     "UTILITY" "utility"))
   ("PNGEncoderOptions" nil (:final) (:var "Boolean" "fastCompression"))
   ("PixelSnapping" nil (:final) (:static-const "String" "NEVER" "never" "ALWAYS" "always" "AUTO" "auto"))
   ("SWFVersion" nil (:final) (:static-const "uint" "FLASH1" 1 "FLASH2" 2 "FLASH3" 3 "FLASH4" 4 "FLASH5"
     5 "FLASH6" 6 "FLASH7" 7 "FLASH8" 8 "FLASH9" 9 "FLASH10" 10 "FLASH11" 11 "FLASH12" 12))
   ("Scene" nil (:final) (:get "String" "name") (:get "Array" "labels") (:get "int" "numFrames"))
   ("Screen" "EventDispatcher" (:final) (:static-get "Screen" "mainScreen") (:get "Rectangle"
     "visibleBounds"))
   ("Shader" nil () (:set "ByteArray" "byteCode") (:prop "ShaderData" "data") (:prop "String"
     "precisionHint"))
   ("ShaderData" nil (:dynamic :final))
   ("ShaderInput" nil (:dynamic :final) (:get "int" "channels" "index") (:prop "int" "height" "width")
     (:prop "Object" "input"))
   ("ShaderJob" "EventDispatcher" () (:fn "void" "cancel" "start") (:prop "int" "height" "width")
     (:get "Number" "progress") (:prop "Shader" "shader") (:prop "Object" "target"))
   ("ShaderParameter" nil (:dynamic :final) (:get "int" "index") (:get "String" "type") (:prop "Array"
     "value"))
   ("ShaderParameterType" nil (:final) (:static-const "String" "FLOAT" "float" "FLOAT2" "float2" "FLOAT3"
     "float3" "FLOAT4" "float4" "INT" "int" "INT2" "int2" "INT3" "int3" "INT4" "int4" "BOOL" "bool"
     "BOOL2" "bool2" "BOOL3" "bool3" "BOOL4" "bool4" "MATRIX2X2" "matrix2x2" "MATRIX3X3" "matrix3x3"
     "MATRIX4X4" "matrix4x4"))
   ("ShaderPrecision" nil (:final) (:static-const "String" "FULL" "full" "FAST" "fast"))
   ("Shape" "DisplayObject" () (:get "Graphics" "graphics"))
   ("SimpleButton" "InteractiveObject" () (:prop "DisplayObject" "downState" "hitTestState" "overState"
     "upState") (:prop "Boolean" "enabled" "trackAsMenu" "useHandCursor") (:prop "SoundTransform"
     "soundTransform"))
   ("SpreadMethod" nil (:final) (:static-const "String" "PAD" "pad" "REFLECT" "reflect" "REPEAT" "repeat"))
   ("Sprite" "DisplayObjectContainer" () (:get "Graphics" "graphics") (:get "DisplayObject" "dropTarget")
     (:prop "SoundTransform" "soundTransform") (:prop "Boolean" "buttonMode" "useHandCursor") (:fn "void"
     "startDrag" "stopDrag" "startTouchDrag" "stopTouchDrag") (:prop "Sprite" "hitArea"))
   ("Stage" "DisplayObjectContainer" () (:set "AccessibilityImplementation" "accessibilityImplementation")
     (:set "AccessibilityProperties" "accessibilityProperties") (:fn "DisplayObject" "addChild"
     "addChildAt" "removeChildAt") (:fn "void" "addEventListener" "setChildIndex" "swapChildrenAt"
     "invalidate" "setOrientation" "setAspectRatio") (:set "Number" "alpha" "rotation" "rotationX"
     "rotationY" "rotationZ" "scaleX" "scaleY" "scaleZ" "x" "y" "z") (:set "String" "blendMode" "name")
     (:set "Boolean" "cacheAsBitmap" "mouseEnabled" "tabEnabled" "visible") (:set "ContextMenu"
     "contextMenu") (:fn "Boolean" "dispatchEvent" "hasEventListener" "willTrigger" "isFocusInaccessible")
     (:set "Array" "filters") (:set "Object" "focusRect" "opaqueBackground") (:prop "Number" "height"
     "width" "frameRate") (:set "DisplayObject" "mask") (:prop "Boolean" "mouseChildren" "tabChildren"
     "showDefaultContextMenu" "stageFocusRect" "mouseLock" "autoOrients") (:get "int" "numChildren")
     (:set "Rectangle" "scale9Grid" "scrollRect") (:set "int" "tabIndex") (:get "TextSnapshot"
     "textSnapshot") (:set "Transform" "transform") (:prop "String" "align" "displayState" "scaleMode"
     "quality" "colorCorrection") (:get "Number" "browserZoomFactor" "contentsScaleFactor") (:prop "uint"
     "color") (:prop "InteractiveObject" "focus") (:get "uint" "fullScreenHeight" "fullScreenWidth")
     (:prop "Rectangle" "fullScreenSourceRect") (:prop "int" "stageWidth" "stageHeight") (:get "Boolean"
     "wmodeGPU" "allowsFullScreen" "allowsFullScreenInteractive") (:get "Rectangle" "softKeyboardRect")
     (:get "Vector" "stageVideos" "stage3Ds" "supportedOrientations") (:get "String"
     "colorCorrectionSupport" "orientation" "deviceOrientation" "displayContextInfo")
     (:static-get "Boolean" "supportsOrientationChange") (:prop "*" "constructor") (:get "NativeWindow"
     "nativeWindow"))
   ("Stage3D" "EventDispatcher" () (:get "Context3D" "context3D") (:fn "void" "requestContext3D"
     "requestContext3DMatchingProfiles") (:prop "Number" "x" "y") (:prop "Boolean" "visible"))
   ("StageAlign" nil (:final) (:static-const "String" "TOP" "T" "LEFT" "L" "BOTTOM" "B" "RIGHT" "R"
     "TOP_LEFT" "TL" "TOP_RIGHT" "TR" "BOTTOM_LEFT" "BL" "BOTTOM_RIGHT" "BR"))
   ("StageAspectRatio" nil (:final) (:static-const "String" "ANY" "any" "LANDSCAPE" "landscape"
     "PORTRAIT" "portrait"))
   ("StageDisplayState" nil (:final) (:static-const "String" "FULL_SCREEN" "fullScreen"
     "FULL_SCREEN_INTERACTIVE" "fullScreenInteractive" "NORMAL" "normal"))
   ("StageOrientation" nil (:final) (:static-const "String" "DEFAULT" "default" "ROTATED_LEFT"
     "rotatedLeft" "ROTATED_RIGHT" "rotatedRight" "UNKNOWN" "unknown" "UPSIDE_DOWN" "upsideDown"))
   ("StageQuality" nil (:final) (:static-const "String" "LOW" "low" "MEDIUM" "medium" "HIGH" "high"
     "BEST" "best" "HIGH_8X8" "8x8" "HIGH_8X8_LINEAR" "8x8linear" "HIGH_16X16" "16x16"
     "HIGH_16X16_LINEAR" "16x16linear"))
   ("StageScaleMode" nil (:final) (:static-const "String" "SHOW_ALL" "showAll" "EXACT_FIT" "exactFit"
     "NO_BORDER" "noBorder" "NO_SCALE" "noScale"))
   ("TriangleCulling" nil (:final) (:static-const "String" "NONE" "none" "POSITIVE" "positive" "NEGATIVE"
     "negative")))
  ("flash.display3D"
   ("Context3D" "EventDispatcher" (:final) (:fn "void" "clear" "configureBackBuffer" "setVertexBufferAt"
     "setProgram" "drawTriangles" "present" "setCulling" "setProgramConstantsFromMatrix"
     "setProgramConstantsFromVector" "setProgramConstantsFromByteArray" "setColorMask" "setDepthTest"
     "setScissorRectangle" "setRenderToBackBuffer" "setBlendFactors" "setTextureAt"
     "setStencilReferenceValue" "setSamplerStateAt" "setRenderToTexture" "setStencilActions"
     "drawToBitmapData" "dispose") (:fn "IndexBuffer3D" "createIndexBuffer") (:fn "VertexBuffer3D"
     "createVertexBuffer") (:fn "Program3D" "createProgram") (:fn "Texture" "createTexture")
     (:fn "CubeTexture" "createCubeTexture") (:fn "RectangleTexture" "createRectangleTexture")
     (:fn "VideoTexture" "createVideoTexture") (:static-get "Boolean" "supportsVideoTexture")
     (:get "String" "driverInfo" "profile") (:prop "Boolean" "enableErrorChecking") (:get "int"
     "backBufferWidth" "backBufferHeight") (:prop "int" "maxBackBufferWidth" "maxBackBufferHeight"))
   ("Context3DBlendFactor" nil (:final) (:static-const "String" "DESTINATION_ALPHA" "destinationAlpha"
     "DESTINATION_COLOR" "destinationColor" "ONE" "one" "ONE_MINUS_DESTINATION_ALPHA"
     "oneMinusDestinationAlpha" "ONE_MINUS_DESTINATION_COLOR" "oneMinusDestinationColor"
     "ONE_MINUS_SOURCE_ALPHA" "oneMinusSourceAlpha" "ONE_MINUS_SOURCE_COLOR" "oneMinusSourceColor"
     "SOURCE_ALPHA" "sourceAlpha" "SOURCE_COLOR" "sourceColor" "ZERO" "zero"))
   ("Context3DBufferUsage" nil (:final) (:static-const "String" "DYNAMIC_DRAW" "dynamicDraw"
     "STATIC_DRAW" "staticDraw"))
   ("Context3DClearMask" nil (:final) (:static-const "int" "COLOR" 1 "DEPTH" 2 "STENCIL" 4 "ALL" 7))
   ("Context3DCompareMode" nil (:final) (:static-const "String" "ALWAYS" "always" "EQUAL" "equal"
     "GREATER" "greater" "GREATER_EQUAL" "greaterEqual" "LESS" "less" "LESS_EQUAL" "lessEqual" "NEVER"
     "never" "NOT_EQUAL" "notEqual"))
   ("Context3DMipFilter" nil (:final) (:static-const "String" "MIPLINEAR" "miplinear" "MIPNEAREST"
     "mipnearest" "MIPNONE" "mipnone"))
   ("Context3DProfile" nil (:final) (:static-const "String" "BASELINE" "baseline" "BASELINE_CONSTRAINED"
     "baselineConstrained" "BASELINE_EXTENDED" "baselineExtended" "STANDARD" "standard"
     "STANDARD_CONSTRAINED" "standardConstrained" "STANDARD_EXTENDED" "standardExtended"))
   ("Context3DProgramType" nil (:final) (:static-const "String" "FRAGMENT" "fragment" "VERTEX" "vertex"))
   ("Context3DRenderMode" nil (:final) (:static-const "String" "AUTO" "auto" "SOFTWARE" "software"))
   ("Context3DStencilAction" nil (:final) (:static-const "String" "DECREMENT_SATURATE"
     "decrementSaturate" "DECREMENT_WRAP" "decrementWrap" "INCREMENT_SATURATE" "incrementSaturate"
     "INCREMENT_WRAP" "incrementWrap" "INVERT" "invert" "KEEP" "keep" "SET" "set" "ZERO" "zero"))
   ("Context3DTextureFilter" nil (:final) (:static-const "String" "ANISOTROPIC16X" "anisotropic16x"
     "ANISOTROPIC2X" "anisotropic2x" "ANISOTROPIC4X" "anisotropic4x" "ANISOTROPIC8X" "anisotropic8x"
     "LINEAR" "linear" "NEAREST" "nearest"))
   ("Context3DTextureFormat" nil (:final) (:static-const "String" "BGRA" "bgra" "BGRA_PACKED"
     "bgraPacked4444" "BGR_PACKED" "bgrPacked565" "COMPRESSED" "compressed" "COMPRESSED_ALPHA"
     "compressedAlpha" "RGBA_HALF_FLOAT" "rgbaHalfFloat"))
   ("Context3DTriangleFace" nil (:final) (:static-const "String" "BACK" "back" "FRONT" "front"
     "FRONT_AND_BACK" "frontAndBack" "NONE" "none"))
   ("Context3DVertexBufferFormat" nil (:final) (:static-const "String" "BYTES_4" "bytes4" "FLOAT_1"
     "float1" "FLOAT_2" "float2" "FLOAT_3" "float3" "FLOAT_4" "float4"))
   ("Context3DWrapMode" nil (:final) (:static-const "String" "CLAMP" "clamp" "CLAMP_U_REPEAT_V"
     "clamp_u_repeat_v" "REPEAT" "repeat" "REPEAT_U_CLAMP_V" "repeat_u_clamp_v"))
   ("IndexBuffer3D" nil (:final) (:fn "void" "uploadFromByteArray" "uploadFromVector" "dispose"))
   ("Program3D" nil (:final) (:fn "void" "upload" "dispose"))
   ("VertexBuffer3D" nil (:final) (:fn "void" "uploadFromByteArray" "uploadFromVector" "dispose")))
  ("flash.display3D.textures"
   ("CubeTexture" "TextureBase" (:final) (:fn "void" "uploadFromBitmapData"
     "uploadCompressedTextureFromByteArray") (:fn "*" "uploadFromByteArray"))
   ("RectangleTexture" "TextureBase" (:final) (:fn "void" "uploadFromBitmapData" "uploadFromByteArray"))
   ("Texture" "TextureBase" (:final) (:fn "void" "uploadFromBitmapData" "uploadFromByteArray"
     "uploadCompressedTextureFromByteArray"))
   ("TextureBase" "EventDispatcher" () (:fn "void" "dispose"))
   ("VideoTexture" "TextureBase" (:final)))
  ("flash.errors"
   ("DRMManagerError" "Error" () (:get "int" "subErrorID") (:fn "String" "toString"))
   ("EOFError" "IOError" (:dynamic))
   ("IOError" "Error" (:dynamic))
   ("IllegalOperationError" "Error" (:dynamic))
   ("InvalidSWFError" "Error" (:dynamic))
   ("MemoryError" "Error" (:dynamic))
   ("ScriptTimeoutError" "Error" (:dynamic))
   ("StackOverflowError" "Error" (:dynamic)))
  ("flash.events"
   ("AVDictionaryDataEvent" "Event" () (:static-const "String" "AV_DICTIONARY_DATA" "avDictionaryData")
     (:get "Dictionary" "dictionary") (:get "Number" "time"))
   ("AVHTTPStatusEvent" "Event" () (:static-const "String" "AV_HTTP_RESPONSE_STATUS"
     "avHttpResponseStatus") (:fn "Event" "clone") (:fn "String" "toString") (:get "int" "status")
     (:prop "String" "responseURL") (:prop "Array" "responseHeaders"))
   ("AVLoadInfoEvent" "Event" () (:static-var "*" "AV_LOAD_INFO") (:get "Dictionary" "loadInfo"))
   ("AVManifestLoadEvent" "Event" () (:static-const "String" "AV_MANIFEST_LOAD" "avManifestLoad")
     (:get "AVResult" "result") (:get "int" "userData" "handle") (:get "Number" "duration"))
   ("AVPauseAtPeriodEndEvent" "Event" () (:static-const "String" "AV_PAUSE_AT_PERIOD_END"
     "avPauseAtPeriodEnd") (:get "int" "userData"))
   ("AVPlayStateEvent" "Event" () (:static-const "String" "AV_PLAY_STATE" "avPlayState")
     (:get "AVPlayState" "playState"))
   ("AVStatusEvent" "Event" () (:static-const "String" "AV_STATUS" "avStatus" "BACKGROUND_MANIFEST_ERROR"
     "BackgroundManifestError" "BACKGROUND_MANIFEST_WARNING" "BackgroundManifestWarning" "BUFFER_STATE"
     "BufferState" "DECODER_TYPE" "DecoderType" "DIMENSION_CHANGE" "DimensionChange" "ERROR" "Error"
     "INSERTION_COMPLETE" "InsertionComplete" "LOAD_COMPLETE" "LoadComplete" "MANIFEST_UPDATE"
     "ManifestUpdate" "PLAY_STATE" "PlayState" "RENDER_TYPE" "RenderType" "SEEK_COMPLETE" "SeekComplete"
     "STEP_COMPLETE" "StepComplete" "STREAM_SWITCH" "StreamSwitch" "TRICKPLAY_ENDED" "TrickPlayEnded"
     "WARNING" "Warning") (:get "String" "notificationType" "description") (:get "AVResult" "result"))
   ("AVStreamSwitchEvent" "Event" () (:static-const "String" "AV_STREAM_SWITCH" "avStreamSwitch")
     (:static-const "int" "ABR_SWITCH" 0 "PERIOD_SWITCH" 1) (:get "Number" "time") (:get "int"
     "switchType" "bitrate" "userData") (:get "String" "description"))
   ("AccelerometerEvent" "Event" () (:static-const "String" "UPDATE" "update") (:prop "Number"
     "timestamp" "accelerationX" "accelerationY" "accelerationZ") (:fn "Event" "clone") (:fn "String"
     "toString"))
   ("ActivityEvent" "Event" () (:static-const "String" "ACTIVITY" "activity") (:prop "Boolean"
     "activating") (:fn "Event" "clone") (:fn "String" "toString"))
   ("AsyncErrorEvent" "ErrorEvent" () (:static-const "String" "ASYNC_ERROR" "asyncError") (:var "Error"
     "error") (:fn "Event" "clone") (:fn "String" "toString"))
   ("AudioOutputChangeEvent" "Event" () (:static-const "String" "AUDIO_OUTPUT_CHANGE" "audioOutputChange")
     (:get "String" "reason"))
   ("ContextMenuEvent" "Event" () (:static-const "String" "MENU_ITEM_SELECT" "menuItemSelect"
     "MENU_SELECT" "menuSelect") (:fn "Event" "clone") (:fn "String" "toString")
     (:prop "InteractiveObject" "mouseTarget" "contextMenuOwner") (:prop "Boolean"
     "isMouseTargetInaccessible"))
   ("DRMAuthenticateEvent" "Event" () (:static-const "String" "DRM_AUTHENTICATE" "drmAuthenticate"
     "AUTHENTICATION_TYPE_DRM" "drm" "AUTHENTICATION_TYPE_PROXY" "proxy") (:get "String" "header"
     "usernamePrompt" "passwordPrompt" "urlPrompt" "authenticationType") (:get "NetStream" "netstream")
     (:fn "Event" "clone") (:fn "String" "toString"))
   ("DRMAuthenticationCompleteEvent" "Event" () (:static-const "String" "AUTHENTICATION_COMPLETE"
     "authenticationComplete") (:prop "String" "serverURL" "domain") (:prop "ByteArray" "token")
     (:fn "Event" "clone"))
   ("DRMAuthenticationErrorEvent" "ErrorEvent" () (:static-const "String" "AUTHENTICATION_ERROR"
     "authenticationError") (:prop "int" "subErrorID") (:prop "String" "serverURL" "domain") (:fn "Event"
     "clone"))
   ("DRMDeviceGroupErrorEvent" "ErrorEvent" () (:static-const "String" "ADD_TO_DEVICE_GROUP_ERROR"
     "addToDeviceGroupError" "REMOVE_FROM_DEVICE_GROUP_ERROR" "removeFromDeviceGroupError") (:prop "int"
     "subErrorID") (:prop "DRMDeviceGroup" "deviceGroup") (:get "Boolean" "systemUpdateNeeded"
     "drmUpdateNeeded") (:fn "Event" "clone") (:fn "String" "toString"))
   ("DRMDeviceGroupEvent" "Event" () (:static-const "String" "ADD_TO_DEVICE_GROUP_COMPLETE"
     "addToDeviceGroupComplete" "REMOVE_FROM_DEVICE_GROUP_COMPLETE" "removeFromDeviceGroupComplete")
     (:prop "DRMDeviceGroup" "deviceGroup") (:fn "Event" "clone") (:fn "String" "toString"))
   ("DRMErrorEvent" "ErrorEvent" () (:static-const "String" "DRM_ERROR" "drmError"
     "DRM_LOAD_DEVICEID_ERROR" "drmLoadDeviceIdError") (:get "int" "subErrorID") (:prop "DRMContentData"
     "contentData") (:get "Boolean" "systemUpdateNeeded" "drmUpdateNeeded") (:fn "Event" "clone")
     (:fn "String" "toString"))
   ("DRMLicenseRequestEvent" "Event" () (:static-const "String" "LICENSE_REQUEST" "licenseRequest")
     (:prop "String" "serverURL") (:fn "Event" "clone"))
   ("DRMMetadataEvent" "Event" () (:static-const "String" "DRM_METADATA" "drmMetadata")
     (:get "DRMContentData" "drmMetadata") (:get "Number" "timestamp"))
   ("DRMReturnVoucherCompleteEvent" "Event" () (:static-const "String" "RETURN_VOUCHER_COMPLETE"
     "returnVoucherComplete") (:prop "String" "serverURL" "licenseID" "policyID") (:prop "int"
     "numberOfVouchersReturned") (:fn "Event" "clone"))
   ("DRMReturnVoucherErrorEvent" "ErrorEvent" () (:static-const "String" "RETURN_VOUCHER_ERROR"
     "returnVoucherError") (:prop "int" "subErrorID") (:prop "String" "serverURL" "licenseID" "policyID")
     (:fn "Event" "clone"))
   ("DRMStatusEvent" "Event" () (:static-const "String" "DRM_STATUS" "drmStatus") (:prop "DRMContentData"
     "contentData") (:prop "DRMVoucher" "voucher") (:prop "Boolean" "isLocal") (:fn "Event" "clone")
     (:fn "String" "toString"))
   ("DataEvent" "TextEvent" () (:static-const "String" "DATA" "data" "UPLOAD_COMPLETE_DATA"
     "uploadCompleteData") (:prop "String" "data") (:fn "Event" "clone") (:fn "String" "toString"))
   ("ErrorEvent" "TextEvent" () (:static-const "String" "ERROR" "error") (:get "int" "errorID")
     (:fn "Event" "clone") (:fn "String" "toString"))
   ("Event" nil () (:static-const "String" "ACTIVATE" "activate" "ADDED" "added" "ADDED_TO_STAGE"
     "addedToStage" "BROWSER_ZOOM_CHANGE" "browserZoomChange" "CANCEL" "cancel" "CHANGE" "change" "CLEAR"
     "clear" "CLOSE" "close" "CLOSING" "closing" "COMPLETE" "complete" "CONNECT" "connect" "COPY" "copy"
     "CUT" "cut" "DEACTIVATE" "deactivate" "ENTER_FRAME" "enterFrame" "FRAME_CONSTRUCTED"
     "frameConstructed" "EXITING" "exiting" "EXIT_FRAME" "exitFrame" "FRAME_LABEL" "frameLabel" "ID3"
     "id3" "INIT" "init" "MOUSE_LEAVE" "mouseLeave" "OPEN" "open" "PASTE" "paste" "REMOVED" "removed"
     "REMOVED_FROM_STAGE" "removedFromStage" "RENDER" "render" "RESIZE" "resize" "SCROLL" "scroll"
     "TEXT_INTERACTION_MODE_CHANGE" "textInteractionModeChange" "SELECT" "select" "SELECT_ALL"
     "selectAll" "SOUND_COMPLETE" "soundComplete" "TAB_CHILDREN_CHANGE" "tabChildrenChange"
     "TAB_ENABLED_CHANGE" "tabEnabledChange" "TAB_INDEX_CHANGE" "tabIndexChange" "UNLOAD" "unload"
     "FULLSCREEN" "fullScreen" "CONTEXT3D_CREATE" "context3DCreate" "TEXTURE_READY" "textureReady"
     "VIDEO_FRAME" "videoFrame" "SUSPEND" "suspend" "CHANNEL_MESSAGE" "channelMessage" "CHANNEL_STATE"
     "channelState" "WORKER_STATE" "workerState") (:get "Boolean" "bubbles" "cancelable") (:get "Object"
     "currentTarget" "target") (:get "uint" "eventPhase") (:get "String" "type") (:fn "Event" "clone")
     (:fn "String" "toString" "formatToString") (:fn "Boolean" "isDefaultPrevented") (:fn "void"
     "preventDefault" "stopPropagation" "stopImmediatePropagation"))
   ("EventDispatcher" nil ((:is "IEventDispatcher")) (:fn "void" "addEventListener" "removeEventListener")
     (:fn "Boolean" "hasEventListener" "dispatchEvent" "willTrigger") (:fn "String" "toString"))
   ("EventPhase" nil (:final) (:static-const "uint" "CAPTURING_PHASE" 1 "AT_TARGET" 2 "BUBBLING_PHASE" 3))
   ("FocusEvent" "Event" () (:static-const "String" "FOCUS_IN" "focusIn" "FOCUS_OUT" "focusOut"
     "KEY_FOCUS_CHANGE" "keyFocusChange" "MOUSE_FOCUS_CHANGE" "mouseFocusChange")
     (:prop "InteractiveObject" "relatedObject") (:prop "Boolean" "shiftKey"
     "isRelatedObjectInaccessible") (:prop "uint" "keyCode") (:prop "String" "direction") (:fn "Event"
     "clone") (:fn "String" "toString"))
   ("FullScreenEvent" "ActivityEvent" () (:static-const "String" "FULL_SCREEN" "fullScreen"
     "FULL_SCREEN_INTERACTIVE_ACCEPTED" "fullScreenInteractiveAccepted") (:fn "Event" "clone")
     (:fn "String" "toString") (:get "Boolean" "fullScreen" "interactive"))
   ("GameInputEvent" "Event" (:final) (:static-const "String" "DEVICE_ADDED" "deviceAdded"
     "DEVICE_REMOVED" "deviceRemoved" "DEVICE_UNUSABLE" "deviceUnusable") (:get "GameInputDevice"
     "device"))
   ("GestureEvent" "Event" () (:static-const "String" "GESTURE_TWO_FINGER_TAP" "gestureTwoFingerTap")
     (:prop "String" "phase") (:prop "Number" "localX" "localY") (:prop "Boolean" "ctrlKey" "altKey"
     "shiftKey" "commandKey" "controlKey") (:fn "Event" "clone") (:fn "String" "toString") (:fn "void"
     "updateAfterEvent") (:get "Number" "stageX" "stageY"))
   ("GesturePhase" nil (:final) (:static-const "String" "ALL" "all" "BEGIN" "begin" "END" "end" "UPDATE"
     "update"))
   ("HTTPStatusEvent" "Event" () (:static-const "String" "HTTP_RESPONSE_STATUS" "httpResponseStatus"
     "HTTP_STATUS" "httpStatus") (:fn "Event" "clone") (:fn "String" "toString") (:get "int" "status")
     (:prop "Boolean" "redirected") (:prop "Array" "responseHeaders") (:prop "String" "responseURL"))
   ("IEventDispatcher" nil (:interface) (:fn "void" "addEventListener" "removeEventListener")
     (:fn "Boolean" "dispatchEvent" "hasEventListener" "willTrigger"))
   ("IMEEvent" "TextEvent" () (:static-const "String" "IME_COMPOSITION" "imeComposition"
     "IME_START_COMPOSITION" "imeStartComposition") (:prop "IIMEClient" "imeClient") (:fn "Event" "clone")
     (:fn "String" "toString"))
   ("IOErrorEvent" "ErrorEvent" () (:static-const "String" "IO_ERROR" "ioError" "NETWORK_ERROR"
     "networkError" "DISK_ERROR" "diskError" "VERIFY_ERROR" "verifyError" "STANDARD_ERROR_IO_ERROR"
     "standardErrorIoError" "STANDARD_INPUT_IO_ERROR" "standardInputIoError" "STANDARD_OUTPUT_IO_ERROR"
     "standardOutputIoError") (:fn "Event" "clone") (:fn "String" "toString"))
   ("InvokeEvent" "Event" () (:static-const "String" "INVOKE" "invoke") (:fn "Event" "clone")
     (:get "Array" "arguments") (:get "String" "reason") (:get "File" "currentDirectory"))
   ("KeyboardEvent" "Event" () (:static-const "String" "KEY_DOWN" "keyDown" "KEY_UP" "keyUp")
     (:prop "uint" "charCode" "keyCode" "keyLocation") (:prop "Boolean" "ctrlKey" "altKey" "shiftKey"
     "controlKey" "commandKey") (:fn "Event" "clone") (:fn "String" "toString") (:fn "void"
     "updateAfterEvent"))
   ("MouseEvent" "Event" () (:static-const "String" "CLICK" "click" "DOUBLE_CLICK" "doubleClick"
     "MOUSE_DOWN" "mouseDown" "MOUSE_MOVE" "mouseMove" "MOUSE_OUT" "mouseOut" "MOUSE_OVER" "mouseOver"
     "MOUSE_UP" "mouseUp" "RELEASE_OUTSIDE" "releaseOutside" "MOUSE_WHEEL" "mouseWheel" "ROLL_OUT"
     "rollOut" "ROLL_OVER" "rollOver" "MIDDLE_CLICK" "middleClick" "MIDDLE_MOUSE_DOWN" "middleMouseDown"
     "MIDDLE_MOUSE_UP" "middleMouseUp" "RIGHT_CLICK" "rightClick" "RIGHT_MOUSE_DOWN" "rightMouseDown"
     "RIGHT_MOUSE_UP" "rightMouseUp" "CONTEXT_MENU" "contextMenu") (:fn "Event" "clone") (:fn "String"
     "toString") (:prop "Boolean" "isRelatedObjectInaccessible" "buttonDown" "altKey" "ctrlKey"
     "shiftKey") (:prop "InteractiveObject" "relatedObject") (:prop "Number" "localX" "localY"
     "movementX" "movementY") (:prop "int" "delta") (:fn "void" "updateAfterEvent") (:get "Number"
     "stageX" "stageY"))
   ("NativeDragEvent" "MouseEvent" () (:static-const "String" "NATIVE_DRAG_COMPLETE" "nativeDragComplete"
     "NATIVE_DRAG_DROP" "nativeDragDrop" "NATIVE_DRAG_ENTER" "nativeDragEnter" "NATIVE_DRAG_EXIT"
     "nativeDragExit" "NATIVE_DRAG_OVER" "nativeDragOver" "NATIVE_DRAG_START" "nativeDragStart"
     "NATIVE_DRAG_UPDATE" "nativeDragUpdate") (:var "NativeDragOptions" "allowedActions")
     (:var "Clipboard" "clipboard") (:var "String" "dropAction") (:fn "Event" "clone") (:fn "String"
     "toString"))
   ("NativeWindowBoundsEvent" "Event" () (:static-const "String" "MOVING" "moving" "MOVE" "move"
     "RESIZING" "resizing" "RESIZE" "resize") (:fn "Event" "clone") (:fn "String" "toString")
     (:get "Rectangle" "beforeBounds" "afterBounds"))
   ("NativeWindowDisplayStateEvent" "Event" () (:static-const "String" "DISPLAY_STATE_CHANGING"
     "displayStateChanging" "DISPLAY_STATE_CHANGE" "displayStateChange") (:fn "Event" "clone")
     (:fn "String" "toString") (:get "String" "beforeDisplayState" "afterDisplayState"))
   ("NetDataEvent" "Event" () (:static-const "String" "MEDIA_TYPE_DATA" "mediaTypeData") (:fn "Event"
     "clone") (:fn "String" "toString") (:get "Number" "timestamp") (:get "Object" "info"))
   ("NetFilterEvent" "Event" () (:var "ByteArray" "header" "data") (:fn "Event" "clone") (:fn "String"
     "toString"))
   ("NetMonitorEvent" "Event" () (:static-const "String" "NET_STREAM_CREATE" "netStreamCreate")
     (:get "NetStream" "netStream") (:fn "Event" "clone") (:fn "String" "toString"))
   ("NetStatusEvent" "Event" () (:static-const "String" "NET_STATUS" "netStatus") (:prop "Object" "info")
     (:fn "Event" "clone") (:fn "String" "toString"))
   ("OutputProgressEvent" "Event" () (:static-const "String" "OUTPUT_PROGRESS" "outputProgress")
     (:prop "Number" "bytesPending" "bytesTotal") (:fn "Event" "clone") (:fn "String" "toString"))
   ("PressAndTapGestureEvent" "GestureEvent" () (:static-const "String" "GESTURE_PRESS_AND_TAP"
     "gesturePressAndTap") (:fn "Event" "clone") (:fn "String" "toString") (:prop "Number" "tapLocalX"
     "tapLocalY") (:get "Number" "tapStageX" "tapStageY"))
   ("ProgressEvent" "Event" () (:static-const "String" "PROGRESS" "progress" "SOCKET_DATA" "socketData")
     (:prop "Number" "bytesLoaded" "bytesTotal") (:fn "Event" "clone") (:fn "String" "toString"))
   ("SampleDataEvent" "Event" () (:static-const "String" "SAMPLE_DATA" "sampleData") (:prop "Number"
     "position") (:prop "ByteArray" "data") (:fn "Event" "clone") (:fn "String" "toString"))
   ("SecurityErrorEvent" "ErrorEvent" () (:static-const "String" "SECURITY_ERROR" "securityError")
     (:fn "Event" "clone") (:fn "String" "toString"))
   ("ShaderEvent" "Event" () (:static-const "String" "COMPLETE" "complete") (:prop "BitmapData"
     "bitmapData") (:prop "ByteArray" "byteArray") (:prop "Vector" "vector") (:fn "Event" "clone")
     (:fn "String" "toString"))
   ("SoftKeyboardEvent" "Event" () (:static-const "String" "SOFT_KEYBOARD_ACTIVATE"
     "softKeyboardActivate" "SOFT_KEYBOARD_ACTIVATING" "softKeyboardActivating"
     "SOFT_KEYBOARD_DEACTIVATE" "softKeyboardDeactivate") (:fn "Event" "clone") (:fn "String" "toString")
     (:prop "InteractiveObject" "relatedObject") (:get "String" "triggerType"))
   ("SoftKeyboardTrigger" nil () (:static-const "String" "CONTENT_TRIGGERED" "contentTriggered"
     "USER_TRIGGERED" "userTriggered"))
   ("StageVideoAvailabilityEvent" "Event" () (:static-const "String" "STAGE_VIDEO_AVAILABILITY"
     "stageVideoAvailability") (:var "String" "driver" "reason") (:get "String" "availability"))
   ("StageVideoEvent" "Event" () (:static-const "String" "RENDER_STATE" "renderState"
     "RENDER_STATUS_ACCELERATED" "accelerated" "RENDER_STATUS_SOFTWARE" "software"
     "RENDER_STATUS_UNAVAILABLE" "unavailable") (:var "String" "codecInfo") (:get "String" "status"
     "colorSpace"))
   ("StatusEvent" "Event" () (:static-const "String" "STATUS" "status") (:prop "String" "code" "level")
     (:fn "Event" "clone") (:fn "String" "toString"))
   ("SyncEvent" "Event" () (:static-const "String" "SYNC" "sync") (:prop "Array" "changeList")
     (:fn "Event" "clone") (:fn "String" "toString"))
   ("TextEvent" "Event" () (:static-const "String" "LINK" "link" "TEXT_INPUT" "textInput")
     (:prop "String" "text") (:fn "Event" "clone") (:fn "String" "toString"))
   ("ThrottleEvent" "Event" () (:static-const "String" "THROTTLE" "throttle") (:fn "Event" "clone")
     (:fn "String" "toString") (:get "String" "state") (:get "Number" "targetFrameRate"))
   ("ThrottleType" nil () (:static-const "String" "PAUSE" "pause" "RESUME" "resume" "THROTTLE" "throttle"))
   ("TimerEvent" "Event" () (:static-const "String" "TIMER" "timer" "TIMER_COMPLETE" "timerComplete")
     (:fn "Event" "clone") (:fn "String" "toString") (:fn "void" "updateAfterEvent"))
   ("TouchEvent" "Event" () (:static-const "String" "PROXIMITY_BEGIN" "proximityBegin" "PROXIMITY_END"
     "proximityEnd" "PROXIMITY_MOVE" "proximityMove" "PROXIMITY_OUT" "proximityOut" "PROXIMITY_OVER"
     "proximityOver" "PROXIMITY_ROLL_OUT" "proximityRollOut" "PROXIMITY_ROLL_OVER" "proximityRollOver"
     "TOUCH_BEGIN" "touchBegin" "TOUCH_END" "touchEnd" "TOUCH_MOVE" "touchMove" "TOUCH_OUT" "touchOut"
     "TOUCH_OVER" "touchOver" "TOUCH_ROLL_OUT" "touchRollOut" "TOUCH_ROLL_OVER" "touchRollOver"
     "TOUCH_TAP" "touchTap") (:fn "Event" "clone") (:fn "uint" "getSamples") (:fn "Boolean"
     "isToolButtonDown") (:fn "String" "toString") (:fn "void" "updateAfterEvent") (:prop "int"
     "touchPointID") (:prop "Boolean" "isPrimaryTouchPoint" "ctrlKey" "altKey" "shiftKey"
     "isRelatedObjectInaccessible") (:prop "Number" "localX" "localY" "sizeX" "sizeY" "pressure")
     (:prop "InteractiveObject" "relatedObject") (:get "Number" "stageX" "stageY"))
   ("TransformGestureEvent" "GestureEvent" () (:static-const "String" "GESTURE_PAN" "gesturePan"
     "GESTURE_ROTATE" "gestureRotate" "GESTURE_SWIPE" "gestureSwipe" "GESTURE_ZOOM" "gestureZoom")
     (:fn "Event" "clone") (:fn "String" "toString") (:prop "Number" "offsetX" "offsetY" "rotation"
     "scaleX" "scaleY" "velocity"))
   ("UncaughtErrorEvent" "ErrorEvent" () (:static-const "String" "UNCAUGHT_ERROR" "uncaughtError")
     (:fn "Event" "clone") (:fn "String" "toString") (:get "*" "error"))
   ("UncaughtErrorEvents" "EventDispatcher" ())
   ("VideoEvent" "Event" () (:var "String" "codecInfo") (:static-const "String" "RENDER_STATE"
     "renderState" "RENDER_STATUS_ACCELERATED" "accelerated" "RENDER_STATUS_SOFTWARE" "software"
     "RENDER_STATUS_UNAVAILABLE" "unavailable") (:get "String" "status"))
   ("VideoTextureEvent" "Event" () (:static-const "String" "RENDER_STATE" "renderState") (:var "String"
     "codecInfo") (:get "String" "status" "colorSpace")))
  ("flash.external"
   ("ExtensionContext" "EventDispatcher" (:final) (:static-fn "ExtensionContext" "createExtensionContext")
     (:fn "Object" "call"))
   ("ExternalInterface" nil (:final) (:static-get "Boolean" "available") (:static-fn "void" "addCallback")
     (:static-fn "*" "call") (:static-get "String" "objectID")))
  ("flash.filesystem"
   ("File" "FileReference" () (:static-get "File" "applicationDirectory" "applicationStorageDirectory"
     "documentsDirectory" "userDirectory") (:static-get "String" "separator") (:fn "File" "resolvePath")
     (:get "Boolean" "exists") (:get "String" "nativePath" "url") (:fn "void" "canonicalize"
     "createDirectory" "deleteDirectory" "moveTo") (:fn "Array" "getDirectoryListing"))
   ("FileStream" "EventDispatcher" () (:fn "void" "close")))
  ("flash.filters"
   ("BevelFilter" "BitmapFilter" (:final) (:var "Number" "angle" "blurX" "blurY" "distance"
     "highlightAlpha" "shadowAlpha" "strength") (:var "uint" "highlightColor" "shadowColor")
     (:var "Boolean" "knockout") (:var "int" "quality") (:var "String" "type") (:fn "BitmapFilter"
     "clone"))
   ("BitmapFilter" nil () (:fn "BitmapFilter" "clone"))
   ("BitmapFilterQuality" nil (:final) (:static-const "int" "LOW" 1 "MEDIUM" 2 "HIGH" 3))
   ("BitmapFilterType" nil (:final) (:static-const "String" "INNER" "inner" "OUTER" "outer" "FULL" "full"))
   ("BlurFilter" "BitmapFilter" (:final) (:var "Number" "blurX" "blurY") (:var "int" "quality")
     (:fn "BitmapFilter" "clone"))
   ("ColorMatrixFilter" "BitmapFilter" (:final) (:prop "Array" "matrix") (:fn "BitmapFilter" "clone"))
   ("ConvolutionFilter" "BitmapFilter" () (:var "Number" "alpha" "bias" "divisor" "matrixX" "matrixY")
     (:var "Boolean" "clamp" "preserveAlpha") (:var "uint" "color") (:var "Array" "matrix")
     (:fn "BitmapFilter" "clone"))
   ("DisplacementMapFilter" "BitmapFilter" (:final) (:var "Number" "alpha" "scaleX" "scaleY")
     (:var "uint" "color" "componentX" "componentY") (:var "BitmapData" "mapBitmap") (:var "Point"
     "mapPoint") (:var "String" "mode") (:fn "BitmapFilter" "clone"))
   ("DisplacementMapFilterMode" nil (:final) (:static-const "String" "WRAP" "wrap" "CLAMP" "clamp"
     "IGNORE" "ignore" "COLOR" "color"))
   ("DropShadowFilter" "BitmapFilter" (:final) (:var "Number" "alpha" "angle" "blurX" "blurY" "distance"
     "strength") (:var "uint" "color") (:var "Boolean" "hideObject" "inner" "knockout") (:var "int"
     "quality") (:fn "BitmapFilter" "clone"))
   ("GlowFilter" "BitmapFilter" (:final) (:var "Number" "alpha" "blurX" "blurY" "strength") (:var "uint"
     "color") (:var "Boolean" "inner" "knockout") (:var "int" "quality") (:fn "BitmapFilter" "clone"))
   ("GradientBevelFilter" "BitmapFilter" (:final) (:prop "Array" "alphas" "colors" "ratios")
     (:prop "Number" "angle" "blurX" "blurY" "distance" "strength") (:prop "Boolean" "knockout")
     (:prop "int" "quality") (:prop "String" "type") (:fn "BitmapFilter" "clone"))
   ("GradientGlowFilter" "BitmapFilter" (:final) (:prop "Array" "alphas" "colors" "ratios")
     (:prop "Number" "angle" "blurX" "blurY" "distance" "strength") (:prop "Boolean" "knockout")
     (:prop "int" "quality") (:prop "String" "type") (:fn "BitmapFilter" "clone"))
   ("ShaderFilter" "BitmapFilter" () (:prop "int" "bottomExtension" "leftExtension" "rightExtension"
     "topExtension") (:prop "Shader" "shader")))
  ("flash.geom"
   ("ColorTransform" nil () (:var "Number" "redMultiplier" "greenMultiplier" "blueMultiplier"
     "alphaMultiplier" "redOffset" "greenOffset" "blueOffset" "alphaOffset") (:prop "uint" "color")
     (:fn "void" "concat") (:fn "String" "toString"))
   ("Matrix" nil () (:var "Number" "a" "b" "c" "d" "tx" "ty") (:fn "Matrix" "clone") (:fn "void" "concat"
     "copyColumnFrom" "copyColumnTo" "copyFrom" "copyRowFrom" "copyRowTo" "createBox" "createGradientBox"
     "identity" "invert" "rotate" "scale" "setTo" "translate") (:fn "Point" "deltaTransformPoint"
     "transformPoint") (:fn "String" "toString"))
   ("Matrix3D" nil () (:prop "Vector" "rawData" "position") (:fn "void" "identity" "transpose" "append"
     "appendTranslation" "appendScale" "appendRotation" "prepend" "prependTranslation" "prependScale"
     "prependRotation" "transformVectors" "copyRowFrom" "copyRowTo" "copyColumnFrom" "copyColumnTo"
     "copyRawDataFrom" "copyRawDataTo" "copyFrom" "copyToMatrix3D" "pointAt" "interpolateTo")
     (:get "Number" "determinant") (:fn "Boolean" "invert" "recompose") (:fn "Vector"
     "deltaTransformVector" "transformVector" "decompose") (:fn "Matrix3D" "clone")
     (:static-fn "Matrix3D" "interpolate"))
   ("Orientation3D" nil (:final) (:static-const "String" "EULER_ANGLES" "eulerAngles" "AXIS_ANGLE"
     "axisAngle" "QUATERNION" "quaternion"))
   ("PerspectiveProjection" nil () (:prop "Number" "fieldOfView" "focalLength") (:prop "Point"
     "projectionCenter") (:fn "Matrix3D" "toMatrix3D"))
   ("Point" nil () (:var "Number" "x" "y") (:get "Number" "length") (:fn "String" "toString")
     (:fn "Point" "add" "subtract" "clone") (:fn "void" "copyFrom" "normalize" "offset" "setTo")
     (:fn "Boolean" "equals") (:static-fn "Number" "distance") (:static-fn "Point" "interpolate" "polar"))
   ("Rectangle" nil () (:var "Number" "x" "y" "width" "height") (:prop "Number" "left" "right" "top"
     "bottom") (:prop "Point" "topLeft" "bottomRight" "size") (:fn "Rectangle" "clone" "intersection"
     "union") (:fn "Boolean" "isEmpty" "contains" "containsPoint" "containsRect" "intersects" "equals")
     (:fn "void" "setEmpty" "inflate" "inflatePoint" "offset" "offsetPoint" "copyFrom" "setTo")
     (:fn "String" "toString"))
   ("Transform" nil () (:prop "ColorTransform" "colorTransform") (:prop "Matrix" "matrix")
     (:get "ColorTransform" "concatenatedColorTransform") (:get "Matrix" "concatenatedMatrix")
     (:get "Rectangle" "pixelBounds") (:prop "Matrix3D" "matrix3D") (:prop "PerspectiveProjection"
     "perspectiveProjection") (:fn "Matrix3D" "getRelativeMatrix3D"))
   ("Utils3D" nil () (:static-fn "Vector" "projectVector") (:static-fn "void" "projectVectors"))
   ("Vector3D" nil () (:static-var "Vector" "Z_AXIS" "X_AXIS" "Y_AXIS") (:static-fn "Number"
     "angleBetween" "distance") (:var "Number" "w" "x" "y" "z") (:get "Number" "length" "lengthSquared")
     (:fn "String" "toString") (:fn "Vector" "add" "subtract" "clone" "crossProduct") (:fn "void"
     "incrementBy" "decrementBy" "copyFrom" "setTo" "scaleBy" "negate" "project") (:fn "Boolean" "equals"
     "nearEquals") (:fn "Number" "normalize" "dotProduct")))
  ("flash.globalization"
   ("Collator" nil (:final) (:get "String" "actualLocaleIDName" "lastOperationStatus"
     "requestedLocaleIDName") (:prop "Boolean" "ignoreCase" "ignoreCharacterWidth" "ignoreDiacritics"
     "ignoreKanaType" "ignoreSymbols" "numericComparison") (:fn "int" "compare") (:fn "Boolean" "equals")
     (:static-fn "Vector" "getAvailableLocaleIDNames"))
   ("CollatorMode" nil (:final) (:static-const "String" "MATCHING" "matching" "SORTING" "sorting"))
   ("CurrencyFormatter" nil (:final) (:get "String" "actualLocaleIDName" "currencyISOCode"
     "currencySymbol" "lastOperationStatus" "requestedLocaleIDName") (:prop "String" "decimalSeparator"
     "groupingPattern" "groupingSeparator" "negativeSymbol") (:prop "uint" "digitsType"
     "negativeCurrencyFormat" "positiveCurrencyFormat") (:prop "int" "fractionalDigits") (:prop "Boolean"
     "leadingZero" "trailingZeros" "useGrouping") (:fn "String" "format") (:fn "Boolean"
     "formattingWithCurrencySymbolIsSafe") (:fn "CurrencyParseResult" "parse") (:fn "void" "setCurrency")
     (:static-fn "Vector" "getAvailableLocaleIDNames"))
   ("CurrencyParseResult" nil (:final) (:get "Number" "value") (:get "String" "currencyString"))
   ("DateTimeFormatter" nil (:final) (:get "String" "actualLocaleIDName" "lastOperationStatus"
     "requestedLocaleIDName") (:fn "String" "format" "formatUTC" "getDateStyle" "getDateTimePattern"
     "getTimeStyle") (:static-fn "Vector" "getAvailableLocaleIDNames") (:fn "int" "getFirstWeekday")
     (:fn "Vector" "getMonthNames" "getWeekdayNames") (:fn "void" "setDateTimePattern"
     "setDateTimeStyles"))
   ("DateTimeNameContext" nil (:final) (:static-const "String" "FORMAT" "format" "STANDALONE"
     "standalone"))
   ("DateTimeNameStyle" nil (:final) (:static-const "String" "FULL" "full" "LONG_ABBREVIATION"
     "longAbbreviation" "SHORT_ABBREVIATION" "shortAbbreviation"))
   ("DateTimeStyle" nil (:final) (:static-const "String" "CUSTOM" "custom" "LONG" "long" "MEDIUM"
     "medium" "NONE" "none" "SHORT" "short"))
   ("LastOperationStatus" nil (:final) (:static-const "String" "BUFFER_OVERFLOW_ERROR"
     "bufferOverflowError" "ERROR_CODE_UNKNOWN" "errorCodeUnknown" "ILLEGAL_ARGUMENT_ERROR"
     "illegalArgumentError" "INDEX_OUT_OF_BOUNDS_ERROR" "indexOutOfBoundsError" "INVALID_ATTR_VALUE"
     "invalidAttrValue" "INVALID_CHAR_FOUND" "invalidCharFound" "MEMORY_ALLOCATION_ERROR"
     "memoryAllocationError" "NO_ERROR" "noError" "NUMBER_OVERFLOW_ERROR" "numberOverflowError"
     "PARSE_ERROR" "parseError" "PATTERN_SYNTAX_ERROR" "patternSyntaxError" "PLATFORM_API_FAILED"
     "platformAPIFailed" "TRUNCATED_CHAR_FOUND" "truncatedCharFound" "UNEXPECTED_TOKEN" "unexpectedToken"
     "UNSUPPORTED_ERROR" "unsupportedError" "USING_DEFAULT_WARNING" "usingDefaultWarning"
     "USING_FALLBACK_WARNING" "usingFallbackWarning"))
   ("LocaleID" nil (:final) (:static-const "String" "DEFAULT" "i-default") (:get "String"
     "lastOperationStatus" "name") (:static-fn "Vector" "determinePreferredLocales") (:fn "Object"
     "getKeysAndValues") (:fn "String" "getLanguage" "getRegion" "getScript" "getVariant") (:fn "Boolean"
     "isRightToLeft"))
   ("NationalDigitsType" nil (:final) (:static-const "uint" "ARABIC_INDIC" 1632 "BALINESE" 6992 "BENGALI"
     2534 "CHAM" 43600 "DEVANAGARI" 2406 "EUROPEAN" 48 "EXTENDED_ARABIC_INDIC" 1776 "FULL_WIDTH" 65296
     "GUJARATI" 2790 "GURMUKHI" 2662 "KANNADA" 3302 "KAYAH_LI" 43264 "KHMER" 6112 "LAO" 3792 "LEPCHA"
     7232 "LIMBU" 6470 "MALAYALAM" 3430 "MONGOLIAN" 6160 "MYANMAR" 4160 "MYANMAR_SHAN" 4240 "NEW_TAI_LUE"
     6608 "NKO" 1984 "OL_CHIKI" 7248 "ORIYA" 2918 "OSMANYA" 66720 "SAURASHTRA" 43216 "SUNDANESE" 7088
     "TAMIL" 3046 "TELUGU" 3174 "THAI" 3664 "TIBETAN" 3872 "VAI" 42528))
   ("NumberFormatter" nil (:final) (:get "String" "actualLocaleIDName" "lastOperationStatus"
     "requestedLocaleIDName") (:prop "String" "decimalSeparator" "groupingPattern" "groupingSeparator"
     "negativeSymbol") (:prop "uint" "digitsType" "negativeNumberFormat") (:prop "int" "fractionalDigits")
     (:prop "Boolean" "leadingZero" "trailingZeros" "useGrouping") (:fn "String" "formatInt"
     "formatNumber" "formatUint") (:static-fn "Vector" "getAvailableLocaleIDNames")
     (:fn "NumberParseResult" "parse") (:fn "Number" "parseNumber"))
   ("NumberParseResult" nil (:final) (:get "int" "endIndex" "startIndex") (:get "Number" "value"))
   ("StringTools" nil (:final) (:get "String" "actualLocaleIDName" "lastOperationStatus"
     "requestedLocaleIDName") (:fn "String" "toLowerCase" "toUpperCase") (:static-fn "Vector"
     "getAvailableLocaleIDNames")))
  ("flash.html"
   ("HTMLLoader" "Sprite" ()))
  ("flash.media"
   ("AVABRParameters" nil () (:static-const "String" "AGGRESSIVE" "aggressive" "CONSERVATIVE"
     "conservative" "MODERATE" "moderate") (:prop "String" "policy") (:prop "int" "startBitsPerSecond"
     "minBitsPerSecond" "maxBitsPerSecond"))
   ("AVABRProfileInfo" nil () (:get "int" "bitsPerSecond" "width" "height"))
   ("AVCaptionStyle" nil () (:static-const "String" "DEFAULT" "default" "NONE" "none"
     "MONOSPACE_WITH_SERIFS" "monospaced_with_serifs" "MONOSPACED_WITHOUT_SERIFS"
     "monospaced_without_serifs" "PROPORTIONAL_WITH_SERIFS" "proportional_with_serifs"
     "PROPORTIONAL_WITHOUT_SERIFS" "proportional_without_serifs" "CASUAL" "casual" "CURSIVE" "cursive"
     "DEPRESSED" "depressed" "RAISED" "raised" "SMALL_CAPITALS" "small_capitals" "UNIFORM" "uniform"
     "SMALL" "small" "MEDIUM" "medium" "LARGE" "large" "BRIGHT_MAGENTA" "bright_magenta" "MAGENTA"
     "magenta" "DARK_MAGENTA" "dark_magenta" "BRIGHT_RED" "bright_red" "RED" "red" "DARK_RED" "dark_red"
     "BRIGHT_YELLOW" "bright_yellow" "YELLOW" "yellow" "DARK_YELLOW" "dark_yellow" "BRIGHT_GREEN"
     "bright_green" "GREEN" "green" "DARK_GREEN" "dark_green" "BRIGHT_CYAN" "bright_cyan" "CYAN" "cyan"
     "DARK_CYAN" "dark_cyan" "BRIGHT_BLUE" "bright_blue" "BLUE" "blue" "DARK_BLUE" "dark_blue"
     "BRIGHT_WHITE" "bright_white" "WHITE" "white" "GRAY" "gray" "BLACK" "black" "LEFT_DROP_SHADOW"
     "drop_shadow_left" "RIGHT_DROP_SHADOW" "drop_shadow_right") (:prop "String" "backgroundColor"
     "backgroundOpacity" "bottomInset" "edgeColor" "fillColor" "fillOpacity" "font" "fontColor"
     "fontEdge" "fontOpacity" "size"))
   ("AVCuePoint" nil () (:get "Dictionary" "dictionary") (:get "Number" "localTime"))
   ("AVInsertionResult" "AVResult" () (:get "int" "periodIndex") (:get "Boolean" "insertedBeforeReadHead"))
   ("AVNetworkingParams" nil () (:prop "String" "appendRandomQueryParameter" "networkDownVerificationUrl")
     (:prop "Boolean" "forceNativeNetworking" "readSetCookieHeader" "useCookieHeaderForAllRequests"))
   ("AVPeriodInfo" nil () (:get "Number" "localStartTime" "virtualStartTime" "duration" "targetDuration")
     (:get "int" "firstCuePointIndex" "lastCuePointIndex" "firstSubscribedTagIndex"
     "lastSubscribedTagIndex" "userData") (:get "Boolean" "supportsTrickPlay"))
   ("AVPlayState" nil () (:static-const "int" "UNINITIALIZED" 0 "READY" 1 "BUFFERING" 2 "PLAYING" 3
     "PAUSED" 4 "EOF" 5 "SUSPENDED" 6 "TRICK_PLAY" 7 "UNRECOVERABLE_ERROR" 8) (:get "int" "state"))
   ("AVResult" nil () (:static-const "int" "END_OF_PERIOD" -1 "SUCCESS" 0 "ASYNC_OPERATION_IN_PROGRESS" 1
     "EOF" 2 "DECODER_FAILED" 3 "DEVICE_OPEN_ERROR" 4 "FILE_NOT_FOUND" 5 "GENERIC_ERROR" 6
     "IRRECOVERABLE_ERROR" 7 "LOST_CONNECTION_RECOVERABLE" 8 "NO_FIXED_SIZE" 9 "NOT_IMPLEMENTED" 10
     "OUT_OF_MEMORY" 11 "PARSE_ERROR" 12 "SIZE_UNKNOWN" 13 "UNDERFLOW" 14 "UNSUPPORTED_CONFIGURATION" 15
     "UNSUPPORTED_OPERATION" 16 "WAITING_FOR_INIT" 17 "INVALID_PARAMETER" 18 "INVALID_OPERATION" 19
     "ONLY_ALLOWED_IN_PAUSED_STATE" 20 "INVALID_WITH_AUDIO_ONLY_FILE" 21 "PREVIOUS_STEP_SEEK_IN_PROGRESS"
     22 "RESOURCE_NOT_SPECIFIED" 23 "RANGE_ERROR" 24 "INVALID_SEEK_TIME" 25 "FILE_STRUCTURE_INVALID" 26
     "COMPONENT_CREATION_FAILURE" 27 "DRM_INIT_ERROR" 28 "CONTAINER_NOT_SUPPORTED" 29 "SEEK_FAILED" 30
     "CODEC_NOT_SUPPORTED" 31 "NETWORK_UNAVAILABLE" 32 "NETWORK_ERROR" 33 "OVERFLOW" 34
     "VIDEO_PROFILE_NOT_SUPPORTED" 35 "PERIOD_NOT_LOADED" 36 "INVALID_REPLACE_DURATION" 37
     "CALLED_FROM_WRONG_THREAD" 38 "FRAGMENT_READ_ERROR" 39 "OPERATION_ABORTED" 40
     "UNSUPPORTED_HLS_VERSION" 41 "CANNOT_FAIL_OVER" 42 "HTTP_TIME_OUT" 43 "NETWORK_DOWN" 44
     "NO_USEABLE_BITRATE_PROFILE" 45 "BAD_MANIFEST_SIGNATURE" 46 "CANNOT_LOAD_PLAY_LIST" 47
     "REPLACEMENT_FAILED" 48 "SWITCH_TO_ASYMMETRIC_PROFILE" 49 "LIVE_WINDOW_MOVED_BACKWARD" 50
     "CURRENT_PERIOD_EXPIRED" 51 "CONTENT_LENGTH_MISMATCH" 52 "PERIOD_HOLD" 53 "LIVE_HOLD" 54
     "BAD_MEDIA_INTERLEAVING" 55 "DRM_NOT_AVAILABLE" 56 "PLAYBACK_NOT_ENABLED" 57 "BAD_MEDIASAMPLE_FOUND"
     58 "RANGE_SPANS_READHEAD" 59 "POSTROLL_WITH_LIVE_NOT_ALLOWED" 60 "INTERNAL_ERROR" 61
     "SPS_PPS_FOUND_OUTSIDE_AVCC" 62 "PARTIAL_REPLACEMENT" 63 "RENDITION_M3U8_ERROR" 64 "NULL_OPERATION"
     65 "SEGMENT_SKIPPED_ON_FAILURE" 66 "INCOMPATIBLE_RENDER_MODE" 67 "PROTOCOL_NOT_SUPPORTED" 68
     "INCOMPATIBLE_VERSION" 69 "MANIFEST_FILE_UNEXPECTEDLY_CHANGED" 70 "CANNOT_SPLIT_TIMELINE" 71
     "CANNOT_ERASE_TIMELINE" 72 "DID_NOT_GET_NEXT_FRAGMENT" 73 "NO_TIMELINE" 74 "LISTENER_NOT_FOUND" 75
     "AUDIO_START_ERROR" 76 "NO_AUDIO_SINK" 77 "FILE_OPEN_ERROR" 78 "FILE_WRITE_ERROR" 79
     "FILE_READ_ERROR" 80 "ID3_PARSE_ERROR" 81 "SECURITY_ERROR" 82 "TIMELINE_TOO_SHORT" 83
     "AUDIO_ONLY_STREAM_START" 84 "AUDIO_ONLY_STREAM_END" 85 "CANNOT_HANDLE_MAIN_MANIFEST_UPDATE" 86
     "KEY_NOT_FOUND" 87 "INVALID_KEY" 88 "KEY_SERVER_NOT_FOUND" 89 "MAIN_MANIFEST_UPDATE_TO_BE_HANDLED"
     90 "UNREPORTED_TIME_DISCONTINUITY_FOUND" 91 "CRYPTO_ALGORITHM_NOT_SUPPORTED" 300
     "CRYPTO_ERROR_CORRUPTED_DATA" 301 "CRYPTO_ERROR_BUFFER_TOO_SMALL" 302 "CRYPTO_ERROR_BAD_CERTIFICATE"
     303 "CRYPTO_ERROR_DIGEST_UPDATE" 304 "CRYPTO_ERROR_DIGEST_FINISH" 305 "CRYPTO_ERROR_BAD_PARAMETER"
     306 "CRYPTO_ERROR_UNKNOWN" 307) (:get "int" "result"))
   ("AVSegmentedSource" "AVSource" () (:static-const "String" "AUDIO" "audio" "AUDIO_DESCRIPTION"
     "audiodescription" "AUDIO_LANGUAGE" "audiolanguage" "AUDIO_PID" "audiopid" "DASH" "DASH" "DATA"
     "data" "DATA_DESCRIPTION" "datadescription" "HLS" "HLS" "VIDEO" "video" "VIDEO_DESCRIPTION"
     "videodescription"))
   ("AVSource" "EventDispatcher" ())
   ("AVStream" "EventDispatcher" () (:static-const "String" "HARDWARE" "hardware" "SOFTWARE" "sofware"
     "UNDEFINED" "undefined"))
   ("AVTagData" nil () (:get "String" "data") (:get "Number" "localTime"))
   ("AVTimeline" nil () (:get "String" "type") (:get "Number" "virtualStartTime" "virtualDuration")
     (:get "int" "firstPeriodIndex" "lastPeriodIndex" "firstSubscribedTagIndex" "lastSubscribedTagIndex")
     (:get "Boolean" "complete"))
   ("AVTrackInfo" nil () (:static-const "String" "DTI_608_CAPTIONS" "DTI608Captions" "DTI_708_CAPTIONS"
     "DTI708Captions" "DTI_WEBVTT_CAPTIONS" "DTIWebVTTCaptions") (:get "String" "description" "language"
     "dataTrackInfoServiceType") (:get "Boolean" "defaultTrack" "autoSelect" "forced" "activity")
     (:get "int" "pid"))
   ("AudioDecoder" nil (:final) (:static-const "String" "DOLBY_DIGITAL" "DolbyDigital"
     "DOLBY_DIGITAL_PLUS" "DolbyDigitalPlus" "DTS" "DTS" "DTS_EXPRESS" "DTSExpress"
     "DTS_HD_HIGH_RESOLUTION_AUDIO" "DTSHDHighResolutionAudio" "DTS_HD_MASTER_AUDIO" "DTSHDMasterAudio"))
   ("AudioOutputChangeReason" nil (:final) (:static-const "String" "DEVICE_CHANGE" "deviceChange"
     "USER_SELECTION" "userSelection"))
   ("AudioPlaybackMode" nil (:final) (:static-const "String" "AMBIENT" "ambient" "MEDIA" "media" "VOICE"
     "voice"))
   ("Camera" "EventDispatcher" (:final) (:fn "*" "copyToByteArray" "copyToVector" "drawToBitmapData"
     "setKeyFrameInterval" "setLoopback" "setMode" "setMotionLevel" "setQuality") (:static-fn "Camera"
     "getCamera") (:get "Number" "activityLevel" "currentFPS" "fps") (:get "int" "bandwidth" "height"
     "index" "keyFrameInterval" "motionLevel" "motionTimeout" "quality" "width") (:static-get "Boolean"
     "isSupported") (:get "Boolean" "loopback" "muted") (:get "String" "name") (:static-get "Array"
     "names"))
   ("CameraRoll" "EventDispatcher" ())
   ("H264Level" nil (:final) (:static-const "String" "LEVEL_1" "1" "LEVEL_1_1" "1.1" "LEVEL_1_2" "1.2"
     "LEVEL_1_3" "1.3" "LEVEL_1B" "1b" "LEVEL_2" "2" "LEVEL_2_1" "2.1" "LEVEL_2_2" "2.2" "LEVEL_3" "3"
     "LEVEL_3_1" "3.1" "LEVEL_3_2" "3.2" "LEVEL_4" "4" "LEVEL_4_1" "4.1" "LEVEL_4_2" "4.2" "LEVEL_5" "5"
     "LEVEL_5_1" "5.1"))
   ("H264Profile" nil (:final) (:static-const "String" "BASELINE" "baseline" "MAIN" "main"))
   ("ID3Info" nil (:dynamic :final) (:var "String" "album" "artist" "comment" "genre" "songName" "track"
     "year"))
   ("Microphone" "EventDispatcher" (:final) (:static-fn "Microphone" "getEnhancedMicrophone"
     "getMicrophone") (:fn "void" "setLoopBack" "setSilenceLevel" "setUseEchoSuppression") (:get "Number"
     "activityLevel" "silenceLevel") (:prop "String" "codec") (:prop "Boolean" "enableVAD") (:prop "int"
     "encodeQuality" "framesPerPacket" "noiseSuppressionLevel" "rate") (:prop "MicrophoneEnhancedOptions"
     "enhancedOptions") (:prop "Number" "gain") (:get "int" "index" "silenceTimeout")
     (:static-get "Boolean" "isSupported") (:get "Boolean" "muted" "useEchoSuppression") (:get "String"
     "name") (:static-get "Array" "names") (:prop "SoundTransform" "soundTransform"))
   ("MicrophoneEnhancedMode" nil (:final) (:static-const "String" "FULL_DUPLEX" "fullDuplex"
     "HALF_DUPLEX" "halfDuplex" "HEADSET" "headset" "OFF" "off" "SPEAKER_MUTE" "speakerMute"))
   ("MicrophoneEnhancedOptions" nil (:final) (:var "int" "echoPath" "isVoiceDetected") (:var "String"
     "mode") (:var "Boolean" "nonLinearProcessing"))
   ("Sound" "EventDispatcher" () (:get "uint" "bytesLoaded") (:get "int" "bytesTotal") (:get "Boolean"
     "isBuffering" "isURLInaccessible") (:get "String" "url") (:get "Number" "length") (:get "ID3Info"
     "id3") (:fn "SoundChannel" "play") (:fn "Number" "extract") (:fn "void" "close" "load"
     "loadCompressedDataFromByteArray" "loadPCMFromByteArray"))
   ("SoundChannel" "EventDispatcher" (:final) (:get "Number" "leftPeak" "rightPeak" "position")
     (:prop "SoundTransform" "soundTransform") (:fn "void" "stop"))
   ("SoundCodec" nil (:final) (:static-const "String" "NELLYMOSER" "NellyMoser" "PCMA" "pcma" "PCMU"
     "pcmu" "SPEEX" "Speex"))
   ("SoundLoaderContext" nil () (:var "Number" "bufferTime") (:var "Boolean" "checkPolicyFile"))
   ("SoundMixer" nil (:final) (:static-prop "SoundTransform" "soundTransform") (:static-prop "int"
     "bufferTime") (:static-fn "void" "stopAll" "computeSpectrum") (:static-fn "Boolean"
     "areSoundsInaccessible"))
   ("SoundTransform" nil (:final) (:prop "Number" "leftToLeft" "leftToRight" "rightToLeft" "rightToRight"
     "volume" "pan"))
   ("StageVideo" nil ())
   ("StageVideoAvailability" nil (:final) (:static-const "String" "AVAILABLE" "available" "UNAVAILABLE"
     "unavailable"))
   ("StageVideoAvailabilityReason" nil (:final) (:static-const "String" "DRIVER_TOO_OLD" "driverTooOld"
     "NO_ERROR" "noError" "UNAVAILABLE" "unavailable" "USER_DISABLED" "userDisabled" "WMODE_INCOMPATIBLE"
     "wModeIncompatible"))
   ("StageWebView" "EventDispatcher" (:final))
   ("Video" "DisplayObject" () (:prop "int" "deblocking") (:prop "Boolean" "smoothing") (:get "int"
     "videoWidth" "videoHeight") (:fn "void" "attachNetStream" "clear"))
   ("VideoCodec" nil (:final) (:static-const "String" "H264AVC" "H264Avc" "SORENSON" "Sorenson" "VP6"
     "VP6"))
   ("VideoStatus" nil (:final) (:static-const "String" "ACCELERATED" "accelerated" "SOFTWARE" "software"
     "UNAVAILABLE" "unavailable"))
   ("VideoStreamSettings" nil () (:fn "void" "setKeyFrameInterval" "setMode" "setQuality") (:get "int"
     "bandwidth" "height" "keyFrameInterval" "quality" "width") (:get "String" "codec") (:get "Number"
     "fps")))
  ("flash.net"
   ("DatagramSocket" nil ())
   ("FileFilter" nil (:final) (:prop "String" "description" "extension" "macType"))
   ("FileReference" "EventDispatcher" () (:get "Date" "creationDate" "modificationDate") (:get "String"
     "creator" "extension" "name" "type") (:get "ByteArray" "data") (:get "Number" "size") (:fn "Boolean"
     "browse") (:fn "void" "cancel" "download" "load" "requestPermission" "save" "upload"
     "uploadUnencoded"))
   ("FileReferenceList" "EventDispatcher" () (:get "Array" "fileList") (:fn "Boolean" "browse"))
   ("IDynamicPropertyOutput" nil (:interface) (:fn "void" "writeDynamicProperty"))
   ("IDynamicPropertyWriter" nil (:interface) (:fn "void" "writeDynamicProperties"))
   ("LocalConnection" "EventDispatcher" () (:static-get "Boolean" "isSupported") (:get "String" "domain")
     (:fn "void" "close" "connect" "send" "allowDomain" "allowInsecureDomain") (:prop "Object" "client"))
   ("NetConnection" "EventDispatcher" () (:static-var "uint" "defaultObjectEncoding") (:fn "void"
     "connect" "addHeader" "call" "close") (:get "Boolean" "connected" "usingTLS") (:get "String"
     "connectedProxyType" "farID" "farNonce" "nearID" "nearNonce" "protocol" "uri") (:get "Array"
     "unconnectedPeerStreams") (:prop "uint" "objectEncoding" "maxPeerConnections") (:prop "Object"
     "client") (:prop "String" "proxyType"))
   ("NetGroup" "EventDispatcher" ())
   ("NetGroupReceiveMode" nil (:final) (:static-const "String" "EXACT" "exact" "NEAREST" "nearest"))
   ("NetGroupReplicationStrategy" nil (:final) (:static-const "String" "LOWEST_FIRST" "lowestFirst"
     "RAREST_FIRST" "rarestFirst"))
   ("NetGroupSendMode" nil (:final) (:static-const "String" "NEXT_DECREASING" "nextDecreasing"
     "NEXT_INCREASING" "nextIncreasing"))
   ("NetGroupSendResult" nil (:final) (:static-const "String" "ERROR" "error" "NO_ROUTE" "no route"
     "SENT" "sent"))
   ("NetStream" "EventDispatcher" () (:static-const "String" "CONNECT_TO_FMS" "connectToFMS"
     "DIRECT_CONNECTIONS" "directConnections") (:fn "*" "appendBytes" "appendBytesAction" "attach"
     "attachAudio" "attachCamera" "close" "dispose" "pause" "play" "play2" "preloadEmbeddedData"
     "publish" "receiveAudio" "receiveVideo" "receiveVideoFPS" "resume" "seek" "send"
     "setDRMAuthenticationCredentials" "step" "togglePause") (:static-fn "*" "resetDRMVouchers")
     (:prop "Boolean" "audioReliable" "audioSampleAccess" "checkPolicyFile" "dataReliable" "inBufferSeek"
     "multicastAvailabilitySendToAll" "useHardwareDecoder" "useJitterBuffer" "videoReliable"
     "videoSampleAccess") (:get "Number" "backBufferLength" "bufferLength" "currentFPS" "liveDelay"
     "time") (:prop "Number" "backBufferTime" "bufferTime" "bufferTimeMax" "maxPauseBufferTime"
     "multicastAvailabilityUpdatePeriod" "multicastFetchPeriod" "multicastPushNeighborLimit"
     "multicastRelayMarginDuration" "multicastWindowDuration") (:get "uint" "bytesLoaded" "bytesTotal"
     "objectEncoding") (:prop "Object" "client") (:get "String" "farID" "farNonce" "nearNonce")
     (:get "NetStreamInfo" "info") (:get "NetStreamMulticastInfo" "multicastInfo") (:get "Array"
     "peerStreams") (:prop "SoundTransform" "soundTransform") (:prop "VideoStreamSettings"
     "videoStreamSettings"))
   ("NetStreamAppendBytesAction" nil (:final) (:static-const "String" "END_SEQUENCE" "endSequence"
     "RESET_BEGIN" "resetBegin" "RESET_SEEK" "resetSeek"))
   ("NetStreamInfo" nil (:final) (:fn "String" "toString") (:get "Number" "audioBufferByteLength"
     "audioBufferLength" "audioByteCount" "audioBytesPerSecond" "audioLossRate" "byteCount"
     "currentBytesPerSecond" "dataBufferByteLength" "dataBufferLength" "dataByteCount"
     "dataBytesPerSecond" "droppedFrames" "maxBytesPerSecond" "playbackBytesPerSecond" "SRTT"
     "videoBufferByteLength" "videoBufferLength" "videoByteCount" "videoBytesPerSecond" "videoLossRate")
     (:get "Boolean" "isLive") (:get "Object" "metaData" "xmpData") (:get "String" "resourceName" "uri"))
   ("NetStreamMulticastInfo" nil (:final) (:fn "String" "toString") (:get "Number" "bytesPushedFromPeers"
     "bytesPushedToPeers" "bytesReceivedFromIPMulticast" "bytesReceivedFromServer"
     "bytesRequestedByPeers" "bytesRequestedFromPeers" "fragmentsPushedFromPeers"
     "fragmentsPushedToPeers" "fragmentsReceivedFromIPMulticast" "fragmentsReceivedFromServer"
     "fragmentsRequestedByPeers" "fragmentsRequestedFromPeers" "receiveControlBytesPerSecond"
     "receiveDataBytesPerSecond" "receiveDataBytesPerSecondFromIPMulticast"
     "receiveDataBytesPerSecondFromServer" "sendControlBytesPerSecond"
     "sendControlBytesPerSecondToServer" "sendDataBytesPerSecond"))
   ("NetStreamPlayOptions" "EventDispatcher" (:dynamic) (:var "Number" "len" "offset" "start")
     (:var "String" "oldStreamName" "streamName" "transition"))
   ("NetStreamPlayTransitions" nil () (:static-const "String" "APPEND" "append" "APPEND_AND_WAIT"
     "appendAndWait" "RESUME" "resume" "RESET" "reset" "STOP" "stop" "SWAP" "swap" "SWITCH" "switch"))
   ("ObjectEncoding" nil (:final) (:static-const "uint" "AMF0" 0 "AMF3" 3 "DEFAULT" 3)
     (:static-prop "IDynamicPropertyWriter" "dynamicPropertyWriter"))
   ("Responder" nil ())
   ("SharedObject" "EventDispatcher" () (:static-fn "SharedObject" "getLocal") (:get "uint" "size")
     (:prop "uint" "objectEncoding") (:fn "String" "flush") (:fn "void" "close" "clear" "setProperty")
     (:get "Object" "data"))
   ("SharedObjectFlushStatus" nil (:final) (:static-const "String" "FLUSHED" "flushed" "PENDING"
     "pending"))
   ("Socket" "EventDispatcher" ((:is "IDataOutput" "IDataInput")) (:fn "void" "connect" "close" "flush"
     "readBytes" "writeBoolean" "writeByte" "writeBytes" "writeDouble" "writeFloat" "writeInt"
     "writeMultiByte" "writeObject" "writeShort" "writeUnsignedInt" "writeUTF" "writeUTFBytes")
     (:prop "uint" "timeout" "objectEncoding") (:get "uint" "bytesAvailable" "bytesPending")
     (:prop "String" "endian") (:get "Boolean" "connected") (:fn "Boolean" "readBoolean") (:fn "int"
     "readByte" "readInt" "readShort") (:fn "Number" "readDouble" "readFloat") (:fn "String"
     "readMultiByte" "readUTF" "readUTFBytes") (:fn "*" "readObject") (:fn "uint" "readUnsignedByte"
     "readUnsignedInt" "readUnsignedShort"))
   ("URLLoader" "EventDispatcher" () (:var "*" "data") (:var "String" "dataFormat") (:var "uint"
     "bytesLoaded" "bytesTotal") (:fn "void" "load" "close"))
   ("URLLoaderDataFormat" nil (:final) (:static-const "String" "TEXT" "text" "BINARY" "binary"
     "VARIABLES" "variables"))
   ("URLRequest" nil (:final) (:prop "String" "url" "method" "contentType" "digest") (:prop "Object"
     "data") (:prop "Array" "requestHeaders"))
   ("URLRequestDefaults" nil () (:static-var "Boolean" "_authenticate" "_cacheResponse"
     "_followRedirects" "_manageCookies" "_useCache") (:static-var "Number" "_idleTimeout")
     (:static-var "String" "_userAgent") (:static-fn "*" "setLoginCredentialsForHost")
     (:static-prop "Boolean" "authenticate" "cacheResponse" "followRedirects" "manageCookies" "useCache")
     (:static-prop "Number" "idleTimeout") (:static-prop "String" "userAgent"))
   ("URLRequestHeader" nil (:final) (:var "String" "name" "value"))
   ("URLRequestMethod" nil (:final) (:static-const "String" "POST" "POST" "GET" "GET" "PUT" "PUT"
     "DELETE" "DELETE" "HEAD" "HEAD" "OPTIONS" "OPTIONS"))
   ("URLStream" "EventDispatcher" ((:is "IDataInput")) (:get "uint" "bytesAvailable") (:get "Boolean"
     "connected") (:prop "String" "endian") (:fn "void" "load" "close" "readBytes") (:prop "uint"
     "objectEncoding") (:fn "Boolean" "readBoolean") (:fn "int" "readByte" "readInt" "readShort")
     (:fn "Number" "readDouble" "readFloat") (:fn "String" "readMultiByte" "readUTF" "readUTFBytes")
     (:fn "*" "readObject") (:fn "uint" "readUnsignedByte" "readUnsignedInt" "readUnsignedShort"))
   ("URLVariables" nil (:dynamic) (:fn "void" "decode") (:fn "String" "toString"))
   ("XMLSocket" "EventDispatcher" () (:get "Boolean" "connected") (:prop "int" "timeout") (:fn "void"
     "close" "connect" "send")))
  ("flash.net.drm"
   ("AuthenticationMethod" nil (:final) (:static-const "String" "ANONYMOUS" "anonymous"
     "USERNAME_AND_PASSWORD" "usernameAndPassword"))
   ("DRMContentData" nil () (:get "String" "serverURL" "authenticationMethod" "licenseID" "domain")
     (:fn "Vector" "getVoucherAccessInfo"))
   ("DRMDeviceGroup" nil (:final) (:get "String" "serverURL" "authenticationMethod" "domain")
     (:prop "String" "name"))
   ("DRMManager" nil (:final))
   ("DRMPlaybackTimeWindow" nil (:final))
   ("DRMVoucher" nil (:final))
   ("LoadVoucherSetting" nil (:final) (:static-const "String" "ALLOW_SERVER" "allowServer"
     "FORCE_REFRESH" "forceRefresh" "LOCAL_ONLY" "localOnly"))
   ("VoucherAccessInfo" nil (:final) (:get "String" "displayName" "authenticationMethod" "domain"
     "policyID") (:get "DRMDeviceGroup" "deviceGroup")))
  ("flash.printing"
   ("PrintJob" "EventDispatcher" ())
   ("PrintJobOptions" nil () (:var "Boolean" "printAsBitmap"))
   ("PrintJobOrientation" nil (:final) (:static-const "String" "LANDSCAPE" "landscape" "PORTRAIT"
     "portrait")))
  ("flash.profiler"
   ("Telemetry" nil (:final) (:static-get "Number" "spanMarker") (:static-get "Boolean" "connected")
     (:static-fn "void" "sendMetric" "sendSpanMetric") (:static-fn "Boolean" "registerCommandHandler"
     "unregisterCommandHandler")))
  ("flash.sampler"
   ("DeleteObjectSample" "Sample" (:final) (:var "Number" "id" "size"))
   ("NewObjectSample" "Sample" (:final) (:var "Number" "id") (:var "Class" "type") (:get "*" "object")
     (:get "Number" "size"))
   ("Sample" nil () (:var "Number" "time") (:var "Array" "stack"))
   ("StackFrame" nil (:final) (:var "String" "name" "file") (:var "uint" "line") (:var "Number"
     "scriptID") (:fn "String" "toString")))
  ("flash.security"
   ("CertificateStatus" nil (:final) (:static-const "String" "EXPIRED" "expired" "INVALID" "invalid"
     "INVALID_CHAIN" "invalidChain" "NOT_YET_VALID" "notYetValid" "PRINCIPAL_MISMATCH"
     "principalMismatch" "REVOKED" "revoked" "TRUSTED" "trusted" "UNKNOWN" "unknown" "UNTRUSTED_SIGNERS"
     "untrustedSigners"))
   ("X500DistinguishedName" nil (:final) (:get "String" "commonName" "countryName" "localityName"
     "organizationalUnitName" "organizationName" "stateOrProvinceName") (:fn "String" "toString"))
   ("X509Certificate" nil (:final) (:get "ByteArray" "encoded" "signatureAlgorithmParams")
     (:get "X500DistinguishedName" "issuer" "subject") (:get "String" "issuerUniqueID" "serialNumber"
     "signatureAlgorithmOID" "subjectPublicKey" "subjectPublicKeyAlgorithmOID" "subjectUniqueID")
     (:get "Date" "validNotAfter" "validNotBefore") (:get "uint" "version")))
  ("flash.sensors"
   ("Accelerometer" "EventDispatcher" () (:static-get "Boolean" "isSupported") (:fn "*"
     "setRequestedUpdateInterval") (:get "Boolean" "muted"))
   ("Geolocation" "EventDispatcher" () (:static-get "Boolean" "isSupported") (:fn "*"
     "setRequestedUpdateInterval") (:get "Boolean" "muted")))
  ("flash.system"
   ("ApplicationDomain" nil (:final) (:static-get "ApplicationDomain" "currentDomain") (:prop "ByteArray"
     "domainMemory") (:get "ApplicationDomain" "parentDomain") (:fn "Object" "getDefinition")
     (:fn "Boolean" "hasDefinition") (:fn "Vector" "getQualifiedDefinitionNames") (:static-get "uint"
     "MIN_DOMAIN_MEMORY_LENGTH"))
   ("Capabilities" nil (:final) (:static-get "Boolean" "avHardwareDisable" "hasAccessibility" "hasAudio"
     "hasAudioEncoder" "hasEmbeddedVideo" "hasIME" "hasMP3" "hasPrinting" "hasScreenBroadcast"
     "hasScreenPlayback" "hasStreamingAudio" "hasStreamingVideo" "hasTLS" "hasVideoEncoder" "isDebugger"
     "isEmbeddedInAcrobat" "localFileReadDisable" "supports32BitProcesses" "supports64BitProcesses")
     (:static-get "String" "cpuArchitecture" "language" "manufacturer" "maxLevelIDC" "os" "playerType"
     "screenColor" "serverString" "touchscreenType" "version") (:static-get "Number" "pixelAspectRatio"
     "screenDPI" "screenResolutionY" "screenResolutionX") (:static-fn "Boolean" "hasMultiChannelAudio"))
   ("IME" "EventDispatcher" (:final) (:static-fn "void" "compositionAbandoned"
     "compositionSelectionChanged" "doConversion" "setCompositionString") (:static-get "Boolean"
     "isSupported") (:static-prop "Boolean" "enabled") (:static-prop "String" "conversionMode"))
   ("IMEConversionMode" nil (:final) (:static-const "String" "ALPHANUMERIC_FULL" "ALPHANUMERIC_FULL"
     "ALPHANUMERIC_HALF" "ALPHANUMERIC_HALF" "CHINESE" "CHINESE" "JAPANESE_HIRAGANA" "JAPANESE_HIRAGANA"
     "JAPANESE_KATAKANA_FULL" "JAPANESE_KATAKANA_FULL" "JAPANESE_KATAKANA_HALF" "JAPANESE_KATAKANA_HALF"
     "KOREAN" "KOREAN" "UNKNOWN" "UNKNOWN"))
   ("ImageDecodingPolicy" nil (:final) (:static-const "String" "ON_DEMAND" "onDemand" "ON_LOAD" "onLoad"))
   ("JPEGLoaderContext" "LoaderContext" () (:var "Number" "deblockingFilter"))
   ("LoaderContext" nil () (:var "Boolean" "allowCodeImport" "checkPolicyFile") (:var "ApplicationDomain"
     "applicationDomain") (:var "String" "imageDecodingPolicy") (:var "Object" "parameters")
     (:var "DisplayObjectContainer" "requestedContentParent") (:var "SecurityDomain" "securityDomain")
     (:prop "Boolean" "allowLoadBytesCodeExecution"))
   ("MessageChannel" "EventDispatcher" (:final) (:fn "void" "send") (:get "String" "state"))
   ("MessageChannelState" nil (:final) (:static-const "String" "CLOSED" "closed" "CLOSING" "closing"
     "OPEN" "open"))
   ("Security" nil (:final) (:static-get "String" "pageDomain" "sandboxType") (:static-fn "void"
     "allowDomain" "allowInsecureDomain" "loadPolicyFile" "showSettings") (:static-const "String"
     "APPLICATION" "application" "LOCAL_TRUSTED" "localTrusted" "LOCAL_WITH_FILE" "localWithFile"
     "LOCAL_WITH_NETWORK" "localWithNetwork" "REMOTE" "remote"))
   ("SecurityDomain" nil () (:static-get "SecurityDomain" "currentDomain"))
   ("SecurityPanel" nil (:final) (:static-const "String" "CAMERA" "camera" "DEFAULT" "default" "DISPLAY"
     "display" "LOCAL_STORAGE" "localStorage" "MICROPHONE" "microphone" "PRIVACY" "privacy"
     "SETTINGS_MANAGER" "settingsManager"))
   ("System" nil (:final) (:static-fn "void" "gc" "pauseForGCIfCollectionImminent" "setClipboard"
     "disposeXML" "exit") (:static-get "Number" "freeMemory" "privateMemory" "totalMemoryNumber")
     (:static-get "uint" "totalMemory"))
   ("SystemUpdaterType" nil () (:static-const "String" "DRM" "drm" "SYSTEM" "system"))
   ("TouchscreenType" nil (:final) (:static-const "String" "FINGER" "finger" "NONE" "none" "STYLUS"
     "stylus"))
   ("Worker" "EventDispatcher" (:final) (:static-get "Boolean" "isSupported") (:static-get "Worker"
     "current") (:get "String" "state") (:get "Boolean" "isPrimordial") (:fn "MessageChannel"
     "createMessageChannel") (:fn "void" "setSharedProperty" "start") (:fn "*" "getSharedProperty")
     (:fn "Boolean" "terminate"))
   ("WorkerDomain" nil (:final) (:static-get "Boolean" "isSupported") (:static-get "WorkerDomain"
     "current") (:fn "Worker" "createWorker"))
   ("WorkerState" nil (:final) (:static-const "String" "NEW" "new" "RUNNING" "running" "TERMINATED"
     "terminated")))
  ("flash.text"
   ("AntiAliasType" nil (:final) (:static-const "String" "ADVANCED" "advanced" "NORMAL" "normal"))
   ("CSMSettings" nil (:final) (:var "Number" "fontSize" "insideCutoff" "outsideCutoff"))
   ("Font" nil () (:static-fn "Array" "enumerateFonts") (:static-fn "void" "registerFont") (:get "String"
     "fontName" "fontStyle" "fontType") (:fn "Boolean" "hasGlyphs"))
   ("FontStyle" nil (:final) (:static-const "String" "REGULAR" "regular" "BOLD" "bold" "ITALIC" "italic"
     "BOLD_ITALIC" "boldItalic"))
   ("FontType" nil (:final) (:static-const "String" "EMBEDDED" "embedded" "EMBEDDED_CFF" "embeddedCFF"
     "DEVICE" "device"))
   ("GridFitType" nil (:final) (:static-const "String" "NONE" "none" "PIXEL" "pixel" "SUBPIXEL"
     "subpixel"))
   ("StaticText" "DisplayObject" (:final) (:get "String" "text"))
   ("StyleSheet" "EventDispatcher" (:dynamic) (:get "Array" "styleNames") (:fn "void" "clear" "parseCSS"
     "setStyle") (:fn "Object" "getStyle") (:fn "TextFormat" "transform"))
   ("TextColorType" nil (:final) (:static-const "String" "DARK_COLOR" "dark" "LIGHT_COLOR" "light"))
   ("TextDisplayMode" nil (:final) (:static-const "String" "LCD" "lcd" "CRT" "crt" "DEFAULT" "default"))
   ("TextExtent" nil () (:var "Number" "width" "height" "textFieldWidth" "textFieldHeight" "ascent"
     "descent"))
   ("TextField" "InteractiveObject" () (:prop "Boolean" "alwaysShowSelection" "background" "border"
     "condenseWhite" "displayAsPassword" "embedFonts" "mouseWheelEnabled" "multiline" "selectable"
     "useRichTextClipboard" "wordWrap") (:prop "String" "autoSize" "htmlText" "restrict" "text" "type"
     "antiAliasType" "gridFitType") (:prop "uint" "backgroundColor" "borderColor" "textColor")
     (:get "int" "bottomScrollV" "length" "maxScrollH" "maxScrollV" "numLines" "caretIndex"
     "selectionBeginIndex" "selectionEndIndex") (:prop "TextFormat" "defaultTextFormat") (:prop "int"
     "maxChars" "scrollH" "scrollV") (:prop "StyleSheet" "styleSheet") (:get "Number" "textHeight"
     "textWidth") (:prop "Number" "thickness" "sharpness") (:fn "void" "appendText" "setTextFormat"
     "replaceSelectedText" "replaceText" "setSelection" "insertXMLText") (:fn "TextLineMetrics"
     "getLineMetrics") (:fn "TextFormat" "getTextFormat") (:fn "Array" "getTextRuns") (:get "String"
     "selectedText" "textInteractionMode") (:fn "int" "getCharIndexAtPoint" "getLineLength"
     "getLineOffset" "getFirstCharInParagraph" "getLineIndexAtPoint" "getLineIndexOfChar"
     "getParagraphLength") (:fn "String" "getLineText") (:fn "Rectangle" "getCharBoundaries")
     (:fn "DisplayObject" "getImageReference") (:static-fn "Boolean" "isFontCompatible"))
   ("TextFieldAutoSize" nil (:final) (:static-const "String" "NONE" "none" "LEFT" "left" "CENTER"
     "center" "RIGHT" "right"))
   ("TextFieldType" nil (:final) (:static-const "String" "INPUT" "input" "DYNAMIC" "dynamic"))
   ("TextFormat" nil () (:prop "String" "align" "display" "font" "target" "url") (:prop "Object"
     "blockIndent" "bold" "bullet" "color" "indent" "italic" "kerning" "leading" "leftMargin"
     "letterSpacing" "rightMargin" "size" "underline") (:prop "Array" "tabStops"))
   ("TextFormatAlign" nil (:final) (:static-const "String" "LEFT" "left" "CENTER" "center" "RIGHT"
     "right" "JUSTIFY" "justify" "START" "start" "END" "end"))
   ("TextFormatDisplay" nil (:final) (:static-const "String" "BLOCK" "block" "INLINE" "inline"))
   ("TextInteractionMode" nil (:final) (:static-const "String" "NORMAL" "normal" "SELECTION" "selection"))
   ("TextLineMetrics" nil () (:var "Number" "x" "width" "height" "ascent" "descent" "leading"))
   ("TextRenderer" nil (:final) (:static-fn "void" "setAdvancedAntiAliasingTable") (:static-prop "String"
     "displayMode") (:static-prop "int" "maxLevel"))
   ("TextRun" nil () (:var "int" "beginIndex" "endIndex") (:var "TextFormat" "textFormat"))
   ("TextSnapshot" nil () (:get "int" "charCount") (:fn "int" "findText") (:fn "Boolean" "getSelected")
     (:fn "String" "getSelectedText" "getText") (:fn "Array" "getTextRunInfo") (:fn "Number"
     "hitTestTextNearPos") (:fn "void" "setSelectColor" "setSelected")))
  ("flash.text.engine"
   ("BreakOpportunity" nil (:final) (:static-const "String" "ALL" "all" "ANY" "any" "AUTO" "auto" "NONE"
     "none"))
   ("CFFHinting" nil (:final) (:static-const "String" "HORIZONTAL_STEM" "horizontalStem" "NONE" "none"))
   ("ContentElement" nil () (:static-const "uint" "GRAPHIC_ELEMENT" 65007) (:var "*" "userData")
     (:get "String" "text" "rawText") (:get "TextBlock" "textBlock") (:get "int" "textBlockBeginIndex")
     (:get "GroupElement" "groupElement") (:prop "ElementFormat" "elementFormat")
     (:prop "EventDispatcher" "eventMirror") (:prop "String" "textRotation"))
   ("DigitCase" nil (:final) (:static-const "String" "DEFAULT" "default" "LINING" "lining" "OLD_STYLE"
     "oldStyle"))
   ("DigitWidth" nil (:final) (:static-const "String" "DEFAULT" "default" "PROPORTIONAL" "proportional"
     "TABULAR" "tabular"))
   ("EastAsianJustifier" "TextJustifier" (:final) (:prop "String" "justificationStyle") (:prop "Boolean"
     "composeTrailingIdeographicSpaces") (:fn "TextJustifier" "clone"))
   ("ElementFormat" nil (:final) (:prop "String" "alignmentBaseline" "breakOpportunity" "digitCase"
     "digitWidth" "dominantBaseline" "kerning" "ligatureLevel" "locale" "textRotation" "typographicCase")
     (:prop "Number" "alpha" "baselineShift" "fontSize" "trackingLeft" "trackingRight") (:prop "uint"
     "color") (:prop "FontDescription" "fontDescription") (:prop "Boolean" "locked") (:fn "ElementFormat"
     "clone") (:fn "FontMetrics" "getFontMetrics"))
   ("FontDescription" nil (:final) (:prop "String" "fontName" "fontWeight" "fontPosture" "fontLookup"
     "renderingMode" "cffHinting") (:prop "Boolean" "locked") (:fn "FontDescription" "clone")
     (:static-fn "Boolean" "isFontCompatible"))
   ("FontLookup" nil (:final) (:static-const "String" "DEVICE" "device" "EMBEDDED_CFF" "embeddedCFF"))
   ("FontMetrics" nil (:final) (:var "Rectangle" "emBox") (:var "Number" "strikethroughOffset"
     "strikethroughThickness" "underlineOffset" "underlineThickness" "subscriptOffset" "subscriptScale"
     "superscriptOffset" "superscriptScale" "lineGap"))
   ("FontPosture" nil (:final) (:static-const "String" "ITALIC" "italic" "NORMAL" "normal"))
   ("FontWeight" nil (:final) (:static-const "String" "BOLD" "bold" "NORMAL" "normal"))
   ("GraphicElement" "ContentElement" (:final) (:prop "Number" "elementHeight" "elementWidth")
     (:prop "DisplayObject" "graphic"))
   ("GroupElement" "ContentElement" (:final) (:get "int" "elementCount") (:fn "ContentElement"
     "getElementAt") (:fn "int" "getElementIndex") (:fn "void" "setElements") (:fn "Vector"
     "replaceElements") (:fn "TextElement" "splitTextElement"))
   ("JustificationStyle" nil (:final) (:static-const "String" "PRIORITIZE_LEAST_ADJUSTMENT"
     "prioritizeLeastAdjustment" "PUSH_IN_KINSOKU" "pushInKinsoku" "PUSH_OUT_ONLY" "pushOutOnly"))
   ("Kerning" nil (:final) (:static-const "String" "AUTO" "auto" "OFF" "off" "ON" "on"))
   ("LigatureLevel" nil (:final) (:static-const "String" "COMMON" "common" "EXOTIC" "exotic" "MINIMUM"
     "minimum" "NONE" "none" "UNCOMMON" "uncommon"))
   ("LineJustification" nil (:final) (:static-const "String" "ALL_BUT_LAST" "allButLast"
     "ALL_BUT_MANDATORY_BREAK" "allButMandatoryBreak" "ALL_INCLUDING_LAST" "allIncludingLast"
     "UNJUSTIFIED" "unjustified"))
   ("RenderingMode" nil (:final) (:static-const "String" "CFF" "cff" "NORMAL" "normal"))
   ("SpaceJustifier" "TextJustifier" (:final) (:prop "Boolean" "letterSpacing") (:prop "Number"
     "minimumSpacing" "maximumSpacing" "optimumSpacing") (:fn "TextJustifier" "clone"))
   ("TabAlignment" nil (:final) (:static-const "String" "CENTER" "center" "DECIMAL" "decimal" "END" "end"
     "START" "start"))
   ("TabStop" nil (:final) (:prop "String" "alignment" "decimalAlignmentToken") (:prop "Number"
     "position"))
   ("TextBaseline" nil (:final) (:static-const "String" "ASCENT" "ascent" "DESCENT" "descent"
     "IDEOGRAPHIC_BOTTOM" "ideographicBottom" "IDEOGRAPHIC_CENTER" "ideographicCenter" "IDEOGRAPHIC_TOP"
     "ideographicTop" "ROMAN" "roman" "USE_DOMINANT_BASELINE" "useDominantBaseline"))
   ("TextBlock" nil (:final) (:var "*" "userData") (:prop "Boolean" "applyNonLinearFontScaling")
     (:prop "FontDescription" "baselineFontDescription") (:prop "Number" "baselineFontSize")
     (:prop "String" "baselineZero" "lineRotation") (:prop "int" "bidiLevel") (:prop "Vector" "tabStops")
     (:prop "TextJustifier" "textJustifier") (:prop "ContentElement" "content") (:fn "TextLine"
     "createTextLine" "recreateTextLine") (:get "String" "textLineCreationResult") (:get "TextLine"
     "firstInvalidLine" "firstLine" "lastLine") (:fn "void" "releaseLines"))
   ("TextElement" "ContentElement" (:final) (:set "String" "text") (:fn "void" "replaceText"))
   ("TextJustifier" nil () (:prop "String" "lineJustification") (:get "String" "locale")
     (:fn "TextJustifier" "clone"))
   ("TextLine" "DisplayObjectContainer" (:final) (:static-const "int" "MAX_LINE_WIDTH" 1000000) (:var "*"
     "userData") (:get "int" "rawTextLength" "textBlockBeginIndex" "atomCount") (:get "Number"
     "specifiedWidth" "ascent" "totalAscent" "descent" "totalDescent" "unjustifiedTextWidth" "textWidth"
     "textHeight") (:get "TextBlock" "textBlock") (:prop "String" "validity") (:get "Boolean"
     "hasGraphicElement" "hasTabs") (:get "TextLine" "previousLine" "nextLine") (:fn "Number"
     "getBaselinePosition" "getAtomCenter") (:fn "int" "getAtomIndexAtPoint" "getAtomIndexAtCharIndex"
     "getAtomBidiLevel" "getAtomTextBlockBeginIndex" "getAtomTextBlockEndIndex") (:fn "Rectangle"
     "getAtomBounds") (:fn "DisplayObject" "getAtomGraphic") (:fn "String" "getAtomTextRotation")
     (:fn "Boolean" "getAtomWordBoundaryOnLeft") (:fn "void" "flushAtomData") (:set "ContextMenu"
     "contextMenu") (:set "Object" "focusRect") (:set "Boolean" "tabChildren" "tabEnabled") (:set "int"
     "tabIndex"))
   ("TextLineCreationResult" nil (:final) (:static-const "String" "COMPLETE" "complete" "EMERGENCY"
     "emergency" "INSUFFICIENT_WIDTH" "insufficientWidth" "SUCCESS" "success"))
   ("TextLineMirrorRegion" nil (:final))
   ("TextLineValidity" nil (:final) (:static-const "String" "INVALID" "invalid" "POSSIBLY_INVALID"
     "possiblyInvalid" "STATIC" "static" "VALID" "valid"))
   ("TextRotation" nil (:final) (:static-const "String" "AUTO" "auto" "ROTATE_0" "rotate0" "ROTATE_180"
     "rotate180" "ROTATE_270" "rotate270" "ROTATE_90" "rotate90"))
   ("TypographicCase" nil (:final) (:static-const "String" "CAPS" "caps" "CAPS_AND_SMALL_CAPS"
     "capsAndSmallCaps" "DEFAULT" "default" "LOWERCASE" "lowercase" "SMALL_CAPS" "smallCaps" "TITLE"
     "title" "UPPERCASE" "uppercase")))
  ("flash.text.ime"
   ("CompositionAttributeRange" nil (:final) (:var "Boolean" "converted" "selected") (:var "int"
     "relativeStart" "relativeEnd"))
   ("IIMEClient" nil (:interface) (:fn "void" "confirmComposition" "selectRange" "updateComposition")
     (:fn "Rectangle" "getTextBounds") (:fn "String" "getTextInRange") (:get "int"
     "compositionStartIndex" "compositionEndIndex" "selectionAnchorIndex" "selectionActiveIndex")
     (:get "Boolean" "verticalTextLayout")))
  ("flash.trace"
   ("Trace" nil () (:static-const "int" "OFF" 0 "METHODS" 1 "METHODS_WITH_ARGS" 2 "METHODS_AND_LINES" 3
     "METHODS_AND_LINES_WITH_ARGS" 4) (:static-const "*" "FILE" 1 "LISTENER" 2) (:static-fn "int"
     "getLevel") (:static-fn "Function" "getListener") (:static-fn "*" "setLevel" "setListener")))
  ("flash.ui"
   ("ContextMenu" "NativeMenu" (:final) (:prop "Array" "customItems") (:fn "void" "hideBuiltInItems")
     (:prop "ContextMenuBuiltInItems" "builtInItems") (:prop "ContextMenuClipboardItems" "clipboardItems")
     (:prop "Boolean" "clipboardMenu") (:static-get "Boolean" "isSupported"))
   ("ContextMenuBuiltInItems" nil (:final) (:prop "Boolean" "forwardAndBack" "loop" "play" "print"
     "quality" "rewind" "save" "zoom") (:fn "ContextMenuBuiltInItems" "clone"))
   ("ContextMenuClipboardItems" nil (:final) (:prop "Boolean" "clear" "copy" "cut" "paste" "selectAll")
     (:fn "ContextMenuClipboardItems" "clone"))
   ("ContextMenuItem" "NativeMenuItem" (:final) (:prop "String" "caption") (:prop "Boolean"
     "separatorBefore" "visible") (:fn "ContextMenuItem" "clone"))
   ("GameInput" "EventDispatcher" (:final) (:static-get "Boolean" "isSupported") (:static-get "int"
     "numDevices") (:static-fn "GameInputDevice" "getDeviceAt"))
   ("GameInputControl" "EventDispatcher" (:dynamic))
   ("GameInputDevice" nil (:final) (:static-const "int" "MAX_BUFFER_SIZE" 32000))
   ("KeyLocation" nil (:final) (:static-const "uint" "D_PAD" 4 "LEFT" 1 "NUM_PAD" 3 "RIGHT" 2 "STANDARD"
     0))
   ("Keyboard" nil (:final) (:static-get "Boolean" "capsLock" "hasVirtualKeyboard" "numLock")
     (:static-get "String" "physicalKeyboardType") (:static-fn "Boolean" "isAccessible")
     (:static-const "uint" "BACKSPACE" 8 "TAB" 9 "ENTER" 13 "COMMAND" 15 "SHIFT" 16 "CONTROL" 17
     "ALTERNATE" 18 "CAPS_LOCK" 20 "NUMPAD" 21 "ESCAPE" 27 "SPACE" 32 "PAGE_UP" 33 "PAGE_DOWN" 34 "END"
     35 "HOME" 36 "LEFT" 37 "UP" 38 "RIGHT" 39 "DOWN" 40 "INSERT" 45 "DELETE" 46 "NUMBER_0" 48 "NUMBER_1"
     49 "NUMBER_2" 50 "NUMBER_3" 51 "NUMBER_4" 52 "NUMBER_5" 53 "NUMBER_6" 54 "NUMBER_7" 55 "NUMBER_8" 56
     "NUMBER_9" 57 "A" 65 "B" 66 "C" 67 "D" 68 "E" 69 "F" 70 "G" 71 "H" 72 "I" 73 "J" 74 "K" 75 "L" 76
     "M" 77 "N" 78 "O" 79 "P" 80 "Q" 81 "R" 82 "S" 83 "T" 84 "U" 85 "V" 86 "W" 87 "X" 88 "Y" 89 "Z" 90
     "NUMPAD_0" 96 "NUMPAD_1" 97 "NUMPAD_2" 98 "NUMPAD_3" 99 "NUMPAD_4" 100 "NUMPAD_5" 101 "NUMPAD_6" 102
     "NUMPAD_7" 103 "NUMPAD_8" 104 "NUMPAD_9" 105 "NUMPAD_MULTIPLY" 106 "NUMPAD_ADD" 107 "NUMPAD_ENTER"
     108 "NUMPAD_SUBTRACT" 109 "NUMPAD_DECIMAL" 110 "NUMPAD_DIVIDE" 111 "F1" 112 "F2" 113 "F3" 114 "F4"
     115 "F5" 116 "F6" 117 "F7" 118 "F8" 119 "F9" 120 "F10" 121 "F11" 122 "F12" 123 "F13" 124 "F14" 125
     "F15" 126 "SEMICOLON" 186 "EQUAL" 187 "COMMA" 188 "MINUS" 189 "PERIOD" 190 "SLASH" 191 "BACKQUOTE"
     192 "LEFTBRACKET" 219 "BACKSLASH" 220 "RIGHTBRACKET" 221 "QUOTE" 222 "SETUP" 16777244 "NEXT"
     16777230 "MENU" 16777234 "CHANNEL_UP" 16777220 "EXIT" 16777237 "BLUE" 16777219 "CHANNEL_DOWN"
     16777221 "INPUT" 16777243 "DVR" 16777241 "SEARCH" 16777247 "MASTER_SHELL" 16777246 "SKIP_BACKWARD"
     16777229 "PLAY_PAUSE" 16777248 "HELP" 16777245 "VOD" 16777242 "LIVE" 16777232 "RED" 16777216
     "PREVIOUS" 16777231 "RECORD" 16777222 "STOP" 16777225 "SUBTITLE" 16777240 "PLAY" 16777223 "GUIDE"
     16777236 "YELLOW" 16777218 "REWIND" 16777227 "INFO" 16777235 "LAST" 16777233 "PAUSE" 16777224
     "AUDIO" 16777239 "GREEN" 16777217 "FAST_FORWARD" 16777226 "SKIP_FORWARD" 16777228 "BACK" 16777238)
     (:static-var "String" "STRING_BEGIN" "STRING_BREAK" "STRING_CLEARDISPLAY" "STRING_CLEARLINE"
     "STRING_DELETE" "STRING_DELETECHAR" "STRING_DELETELINE" "STRING_DOWNARROW" "STRING_END"
     "STRING_EXECUTE" "STRING_F1" "STRING_F2" "STRING_F3" "STRING_F4" "STRING_F5" "STRING_F6" "STRING_F7"
     "STRING_F8" "STRING_F9" "STRING_F10" "STRING_F11" "STRING_F12" "STRING_F13" "STRING_F14"
     "STRING_F15" "STRING_F16" "STRING_F17" "STRING_F18" "STRING_F19" "STRING_F20" "STRING_F21"
     "STRING_F22" "STRING_F23" "STRING_F24" "STRING_F25" "STRING_F26" "STRING_F27" "STRING_F28"
     "STRING_F29" "STRING_F30" "STRING_F31" "STRING_F32" "STRING_F33" "STRING_F34" "STRING_F35"
     "STRING_FIND" "STRING_HELP" "STRING_HOME" "STRING_INSERT" "STRING_INSERTCHAR" "STRING_INSERTLINE"
     "STRING_LEFTARROW" "STRING_MENU" "STRING_MODESWITCH" "STRING_NEXT" "STRING_PAGEDOWN" "STRING_PAGEUP"
     "STRING_PAUSE" "STRING_PREV" "STRING_PRINT" "STRING_PRINTSCREEN" "STRING_REDO" "STRING_RESET"
     "STRING_RIGHTARROW" "STRING_SCROLLLOCK" "STRING_SELECT" "STRING_STOP" "STRING_SYSREQ"
     "STRING_SYSTEM" "STRING_UNDO" "STRING_UPARROW" "STRING_USER") (:static-const "String"
     "KEYNAME_UPARROW" "Up" "KEYNAME_DOWNARROW" "Down" "KEYNAME_LEFTARROW" "Left" "KEYNAME_RIGHTARROW"
     "Right" "KEYNAME_F1" "F1" "KEYNAME_F2" "F2" "KEYNAME_F3" "F3" "KEYNAME_F4" "F4" "KEYNAME_F5" "F5"
     "KEYNAME_F6" "F6" "KEYNAME_F7" "F7" "KEYNAME_F8" "F8" "KEYNAME_F9" "F9" "KEYNAME_F10" "F10"
     "KEYNAME_F11" "F11" "KEYNAME_F12" "F12" "KEYNAME_F13" "F13" "KEYNAME_F14" "F14" "KEYNAME_F15" "F15"
     "KEYNAME_F16" "F16" "KEYNAME_F17" "F17" "KEYNAME_F18" "F18" "KEYNAME_F19" "F19" "KEYNAME_F20" "F20"
     "KEYNAME_F21" "F21" "KEYNAME_F22" "F22" "KEYNAME_F23" "F23" "KEYNAME_F24" "F24" "KEYNAME_F25" "F25"
     "KEYNAME_F26" "F26" "KEYNAME_F27" "F27" "KEYNAME_F28" "F28" "KEYNAME_F29" "F29" "KEYNAME_F30" "F30"
     "KEYNAME_F31" "F31" "KEYNAME_F32" "F32" "KEYNAME_F33" "F33" "KEYNAME_F34" "F34" "KEYNAME_F35" "F35"
     "KEYNAME_INSERT" "Insert" "KEYNAME_DELETE" "Delete" "KEYNAME_HOME" "Home" "KEYNAME_BEGIN" "Begin"
     "KEYNAME_END" "End" "KEYNAME_PAGEUP" "PgUp" "KEYNAME_PAGEDOWN" "PgDn" "KEYNAME_PRINTSCREEN"
     "PrntScrn" "KEYNAME_SCROLLLOCK" "ScrlLck" "KEYNAME_PAUSE" "Pause" "KEYNAME_SYSREQ" "SysReq"
     "KEYNAME_BREAK" "Break" "KEYNAME_RESET" "Reset" "KEYNAME_STOP" "Stop" "KEYNAME_MENU" "Menu"
     "KEYNAME_USER" "User" "KEYNAME_SYSTEM" "Sys" "KEYNAME_PRINT" "Print" "KEYNAME_CLEARLINE" "ClrLn"
     "KEYNAME_CLEARDISPLAY" "ClrDsp" "KEYNAME_INSERTLINE" "InsLn" "KEYNAME_DELETELINE" "DelLn"
     "KEYNAME_INSERTCHAR" "InsChr" "KEYNAME_DELETECHAR" "DelChr" "KEYNAME_PREV" "Prev" "KEYNAME_NEXT"
     "Next" "KEYNAME_SELECT" "Select" "KEYNAME_EXECUTE" "Exec" "KEYNAME_UNDO" "Undo" "KEYNAME_REDO"
     "Redo" "KEYNAME_FIND" "Find" "KEYNAME_HELP" "Help" "KEYNAME_MODESWITCH" "ModeSw" "KEYNAME_PLAYPAUSE"
     "PlayPause") (:static-var "Array" "CharCodeStrings"))
   ("KeyboardType" nil (:final) (:static-const "String" "ALPHANUMERIC" "alphanumeric" "KEYPAD" "keypad"
     "NONE" "none"))
   ("Mouse" nil (:final) (:static-fn "void" "hide" "show" "registerCursor" "unregisterCursor")
     (:static-prop "String" "cursor") (:static-get "Boolean" "supportsCursor" "supportsNativeCursor"))
   ("MouseCursor" nil (:final) (:static-const "String" "ARROW" "arrow" "AUTO" "auto" "BUTTON" "button"
     "HAND" "hand" "IBEAM" "ibeam"))
   ("MouseCursorData" nil (:final) (:prop "Vector" "data") (:prop "Number" "frameRate") (:prop "Point"
     "hotSpot"))
   ("Multitouch" nil (:final) (:static-var "String" "inputMode"))
   ("MultitouchInputMode" nil (:final) (:static-const "String" "GESTURE" "gesture" "NONE" "none"
     "TOUCH_POINT" "touchPoint")))
  ("flash.utils"
   ("ByteArray" nil ((:is "IDataInput2" "IDataOutput2")) (:prop "Boolean" "shareable")
     (:static-prop "uint" "defaultObjectEncoding") (:get "uint" "bytesAvailable") (:prop "String"
     "endian") (:prop "uint" "length" "objectEncoding" "position") (:fn "void" "clear" "deflate"
     "compress" "inflate" "uncompress" "readBytes" "writeBoolean" "writeByte" "writeBytes" "writeDouble"
     "writeFloat" "writeInt" "writeMultiByte" "writeShort" "writeUnsignedInt" "writeUTF" "writeUTFBytes"
     "writeObject") (:fn "String" "toString" "readMultiByte" "readUTF" "readUTFBytes") (:fn "Boolean"
     "readBoolean") (:fn "int" "readByte" "readInt" "readShort") (:fn "Number" "readDouble" "readFloat")
     (:fn "*" "readObject" "toJSON") (:fn "uint" "readUnsignedByte" "readUnsignedInt" "readUnsignedShort"))
   ("CompressionAlgorithm" nil (:final) (:static-const "String" "ZLIB" "zlib" "DEFLATE" "deflate" "LZMA"
     "lzma"))
   ("Dictionary" nil (:dynamic) (:fn "*" "toJSON"))
   ("Endian" nil (:final) (:static-const "String" "BIG_ENDIAN" "bigEndian" "LITTLE_ENDIAN" "littleEndian"))
   ("IDataInput" nil (:interface) (:get "uint" "bytesAvailable") (:prop "uint" "objectEncoding")
     (:prop "String" "endian") (:fn "Boolean" "readBoolean") (:fn "int" "readByte" "readInt" "readShort")
     (:fn "void" "readBytes") (:fn "Number" "readDouble" "readFloat") (:fn "String" "readMultiByte"
     "readUTF" "readUTFBytes") (:fn "*" "readObject") (:fn "uint" "readUnsignedByte" "readUnsignedInt"
     "readUnsignedShort"))
   ("IDataInput2" "IDataInput" (:interface))
   ("IDataOutput" nil (:interface) (:prop "uint" "objectEncoding") (:prop "String" "endian") (:fn "void"
     "writeBoolean" "writeByte" "writeBytes" "writeDouble" "writeFloat" "writeInt" "writeMultiByte"
     "writeObject" "writeShort" "writeUnsignedInt" "writeUTF" "writeUTFBytes"))
   ("IDataOutput2" "IDataOutput" (:interface))
   ("IExternalizable" nil (:interface) (:fn "void" "readExternal" "writeExternal"))
   ("Proxy" nil ())
   ("Timer" "EventDispatcher" () (:get "int" "currentCount") (:prop "Number" "delay") (:prop "int"
     "repeatCount") (:get "Boolean" "running") (:fn "void" "reset" "stop" "start")))
  ("flash.xml"
   ("XMLDocument" "XMLNode" () (:var "Object" "docTypeDecl" "idMap" "xmlDecl") (:var "Boolean"
     "ignoreWhite") (:fn "void" "parseXML") (:fn "XMLNode" "createElement" "createTextNode")
     (:fn "String" "toString"))
   ("XMLNode" nil () (:var "uint" "nodeType") (:var "String" "nodeName" "nodeValue") (:var "XMLNode"
     "parentNode" "firstChild" "lastChild" "previousSibling" "nextSibling") (:prop "Object" "attributes")
     (:get "Array" "childNodes") (:fn "Boolean" "hasChildNodes") (:fn "XMLNode" "cloneNode") (:fn "void"
     "removeNode" "insertBefore" "appendChild") (:fn "String" "getNamespaceForPrefix"
     "getPrefixForNamespace" "toString") (:get "String" "localName" "prefix" "namespaceURI"))
   ("XMLNodeType" nil (:final) (:static-const "uint" "ELEMENT_NODE" 1 "TEXT_NODE" 3 "CDATA_NODE" 4
     "PROCESSING_INSTRUCTION_NODE" 7 "COMMENT_NODE" 8 "DOCUMENT_TYPE_NODE" 10 "XML_DECLARATION" 13))))
