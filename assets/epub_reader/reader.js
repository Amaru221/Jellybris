/*
 * Jellybris EPUB reader bridge (Epub.js + flutter_inappwebview).
 *
 * JS -> Dart handlers:
 *   getBook (Dart -> JS, returns payload), onReady, onToc, onRelocated,
 *   onSelected, onAnnotationClicked, onExternalLink, onError.
 *
 * Dart -> JS API: window.JellybrisReader.{next,prev,goTo,addAnnotation,
 *   removeAnnotation,clearSelection,setTheme}.
 */
(function () {
  'use strict';

  var book = null;
  var rendition = null;
  var tocList = [];
  var annotationMeta = new Map();
  var fontStack = '';
  var fontScale = 100;
  var appTheme = 'light';
  var readingBackground = null;
  var readingTextColor = null;

  // UAX #14 lets em dashes break on both sides (class B). Spanish dialogue
  // uses "—" as a quotation dash, so engines may leave the dash at the end of
  // the previous line and start the next line without it. WORD JOINER
  // (U+2060) next to non-space characters forbids that break (LB11) without
  // changing the rendered text. Mirrors lib/utils/epub_text_fix.dart.
  var WORD_JOINER = '\u2060';
  var EM_DASH = '\u2014';
  var SKIPPED_TAGS = {
    PRE: true,
    CODE: true,
    SCRIPT: true,
    STYLE: true,
    TEXTAREA: true,
    SVG: true,
    MATH: true
  };

  function protectDashesInText(text) {
    if (text.indexOf(EM_DASH) === -1) return text;
    var out = '';
    for (var i = 0; i < text.length; i++) {
      var ch = text.charAt(i);
      if (ch === EM_DASH) {
        var prev = i > 0 ? text.charAt(i - 1) : '';
        var next = i + 1 < text.length ? text.charAt(i + 1) : '';
        var needsBefore = prev !== '' && prev !== WORD_JOINER && !/\s/.test(prev);
        var needsAfter = next !== '' && next !== WORD_JOINER && !/\s/.test(next);
        if (needsBefore) out += WORD_JOINER;
        out += ch;
        if (needsAfter) out += WORD_JOINER;
      } else {
        out += ch;
      }
    }
    return out;
  }

  function isInSkippedTag(node) {
    var el = node.parentNode;
    while (el && el.nodeType === 1) {
      if (SKIPPED_TAGS[el.tagName]) return true;
      el = el.parentNode;
    }
    return false;
  }

  function protectDashesInDocument(doc) {
    if (!doc || !doc.body) return;
    var walker = doc.createTreeWalker(doc.body, NodeFilter.SHOW_TEXT, null);
    var nodes = [];
    var node;
    while ((node = walker.nextNode())) {
      if (node.nodeValue && node.nodeValue.indexOf(EM_DASH) !== -1 && !isInSkippedTag(node)) {
        nodes.push(node);
      }
    }
    for (var i = 0; i < nodes.length; i++) {
      nodes[i].nodeValue = protectDashesInText(nodes[i].nodeValue);
    }
  }

  function stripWordJoiners(text) {
    return text ? String(text).replace(/\u2060/g, '') : '';
  }

  // Keep illustrations inside the page at their natural size (never
  // upscaled) and centered. Book CSS still wins for deliberate smaller
  // widths; these rules only stop cover/images from being stretched to the
  // full page width and fill in safe defaults.
  function installBaseStyles(doc) {
    if (!doc || doc.querySelector('style[data-jellybris="base"]')) return;
    var style = doc.createElement('style');
    style.setAttribute('data-jellybris', 'base');
    style.textContent =
      'img { max-width: 100% !important; height: auto !important; max-height: 100vh !important; }\n' +
      'svg { max-width: 100% !important; }\n' +
      'img[data-jb-standalone], svg[data-jb-standalone] { display: block !important; margin-left: auto !important; margin-right: auto !important; }\n' +
      'svg[data-jb-standalone] { width: auto !important; height: auto !important; max-width: 100% !important; max-height: 100vh !important; }\n' +
      'a[ref="epubjs-mk"] { position: absolute !important; width: 13px !important; height: 19px !important; background: linear-gradient(180deg, #ffd54f, #ff8f00) !important; clip-path: polygon(0 0, 100% 0, 100% 100%, 50% 78%, 0 100%) !important; box-shadow: 0 1px 4px rgba(0,0,0,0.45) !important; cursor: pointer !important; z-index: 30 !important; transform: translate(-50%, -92%) !important; }';
    (doc.head || doc.documentElement).appendChild(style);
  }

  function isInlineDisplay(display) {
    return display === 'inline' || display === 'inline-block' ||
      display === 'inline-flex' || display === 'contents' || display === 'ruby';
  }

  function parsePixelLength(value) {
    if (!value) return 0;
    var text = String(value).trim();
    if (!/^[0-9]+(\.[0-9]+)?(px)?$/i.test(text)) return 0;
    return parseFloat(text);
  }

  function svgIntrinsicSize(svg) {
    var viewBox = svg.getAttribute('viewBox');
    if (viewBox) {
      var parts = viewBox.trim().split(/[\s,]+/);
      if (parts.length === 4) {
        var w = parseFloat(parts[2]);
        var h = parseFloat(parts[3]);
        if (w > 0 && h > 0) return { width: w, height: h };
      }
    }
    var image = svg.querySelector('image');
    if (image) {
      var iw = parsePixelLength(image.getAttribute('width'));
      var ih = parsePixelLength(image.getAttribute('height'));
      if (iw > 0 && ih > 0) return { width: iw, height: ih };
    }
    var sw = parsePixelLength(svg.getAttribute('width'));
    var sh = parsePixelLength(svg.getAttribute('height'));
    if (sw > 0 && sh > 0) return { width: sw, height: sh };
    return null;
  }

  function normalizeStandaloneImage(el) {
    var tag = el.tagName ? el.tagName.toLowerCase() : '';
    if (tag === 'svg') {
      var size = svgIntrinsicSize(el);
      if (!size) return false;
      // Some cover wrappers use width/height="100%" plus
      // preserveAspectRatio="none", which stretches the cover over the whole
      // page. Use the viewBox/image intrinsic size and keep the aspect ratio.
      el.setAttribute('width', String(size.width));
      el.setAttribute('height', String(size.height));
      el.setAttribute('preserveAspectRatio', 'xMidYMid meet');
      el.setAttribute('data-jb-standalone', 'true');
      return true;
    }
    if (tag === 'img') {
      el.setAttribute('data-jb-standalone', 'true');
      var clampToNaturalWidth = function () {
        if (!el.naturalWidth || !el.naturalHeight) return;
        if (el.getBoundingClientRect().width > el.naturalWidth + 0.5) {
          el.style.setProperty('width', 'auto', 'important');
        }
      };
      if (el.complete && el.naturalWidth > 0) {
        clampToNaturalWidth();
      } else {
        el.addEventListener('load', clampToNaturalWidth, { once: true });
      }
      return true;
    }
    return false;
  }

  function blockTextWithoutMetadata(block) {
    var text = (block.textContent || '').replace(/\s+/g, '');
    var metadata = block.querySelectorAll('title, desc, script, style');
    for (var i = 0; i < metadata.length; i++) {
      var part = (metadata[i].textContent || '').replace(/\s+/g, '');
      if (part) text = text.split(part).join('');
    }
    return text;
  }

  function centerStandaloneImages(doc) {
    if (!doc || !doc.body || !doc.defaultView) return;
    var elements = doc.body.querySelectorAll('img, svg');
    for (var i = 0; i < elements.length; i++) {
      var el = elements[i];
      if (isInSkippedTag(el)) continue;
      var tag = el.tagName.toLowerCase();
      if (tag === 'svg') {
        // Only SVG image wrappers (e.g. cover pages) are normalized; leave
        // decorative vector graphics untouched.
        if (!el.querySelector('image')) continue;
        if (el.querySelector('text')) continue;
      }
      var block = el.parentElement;
      while (block && block !== doc.body) {
        var display = doc.defaultView.getComputedStyle(block).display;
        if (!isInlineDisplay(display)) break;
        block = block.parentElement;
      }
      if (!block || block === doc.body) continue;
      if (blockTextWithoutMetadata(block) !== '') continue;
      if (block.querySelectorAll('img, svg').length !== 1) continue;
      if (!normalizeStandaloneImage(el)) continue;
      var blockDisplay = doc.defaultView.getComputedStyle(block);
      if (blockDisplay.float && blockDisplay.float !== 'none') {
        // Floated image wrappers shrink to the image width; unfloat them so
        // the illustration can be centered on the page.
        block.style.setProperty('float', 'none', 'important');
        block.style.setProperty('margin-left', 'auto', 'important');
        block.style.setProperty('margin-right', 'auto', 'important');
        block.style.setProperty('text-align', 'center', 'important');
      }
    }
  }

  function applyUserFontToDocument(doc) {
    if (!doc) return;
    var existing = doc.querySelector('style[data-jellybris="font"]');
    if (!fontStack) {
      if (existing && existing.parentNode) existing.parentNode.removeChild(existing);
      return;
    }
    if (!existing) {
      existing = doc.createElement('style');
      existing.setAttribute('data-jellybris', 'font');
      (doc.head || doc.documentElement).appendChild(existing);
    }
    existing.textContent =
      'html, body, body *:not(code):not(pre):not(kbd):not(samp) { font-family: ' +
      fontStack + ' !important; }';
  }

  function setFontFamily(stack) {
    fontStack = stack ? String(stack) : '';
    if (!rendition) return;
    rendition.getContents().forEach(function (contents) {
      applyUserFontToDocument(contents.document);
    });
  }

  function applyFontScaleToDocument(doc) {
    if (!doc) return;
    var existing = doc.querySelector('style[data-jellybris="size"]');
    if (!fontScale || fontScale === 100) {
      if (existing && existing.parentNode) existing.parentNode.removeChild(existing);
      return;
    }
    if (!existing) {
      existing = doc.createElement('style');
      existing.setAttribute('data-jellybris', 'size');
      (doc.head || doc.documentElement).appendChild(existing);
    }
    existing.textContent =
      'html { font-size: ' + fontScale + '% !important; }';
  }

  function applyFontScaleToAllContents() {
    if (!rendition) return;
    rendition.getContents().forEach(function (contents) {
      applyFontScaleToDocument(contents.document);
    });
  }

  function setFontScale(scale) {
    var value = Number(scale);
    if (!isFinite(value) || value <= 0) value = 100;
    fontScale = Math.max(50, Math.min(250, value));
    applyFontScaleToAllContents();
    if (!rendition) return;
    try {
      var viewer = document.getElementById('viewer');
      if (viewer && viewer.clientWidth > 0 && viewer.clientHeight > 0) {
        rendition.resize(viewer.clientWidth, viewer.clientHeight);
      }
    } catch (e) {
      call('onError', { message: 'No se pudo cambiar el tamaño de texto: ' + e });
    }
  }

  function isDarkArgb(value) {
    var n = Number(value) >>> 0;
    var r = (n >> 16) & 255;
    var g = (n >> 8) & 255;
    var b = n & 255;
    return (0.299 * r + 0.587 * g + 0.114 * b) / 255 < 0.5;
  }

  function applyReadingColorsToDocument(doc) {
    if (!doc) return;
    var existing = doc.querySelector('style[data-jellybris="colors"]');
    var custom = readingBackground !== null && readingTextColor !== null;
    if (!custom) {
      if (existing && existing.parentNode) existing.parentNode.removeChild(existing);
      return;
    }
    if (!existing) {
      existing = doc.createElement('style');
      existing.setAttribute('data-jellybris', 'colors');
      (doc.head || doc.documentElement).appendChild(existing);
    }
    var background = argbToHex(readingBackground);
    var foreground = argbToHex(readingTextColor);
    var link = isDarkArgb(readingBackground) ? '#7cc4ff' : '#0b5cad';
    existing.textContent =
      'html, body { background-color: ' + background + ' !important; color: ' + foreground + ' !important; }\n' +
      'html body *:not(code):not(pre):not(kbd):not(samp) { color: ' + foreground + ' !important; }\n' +
      'html body a, html body a * { color: ' + link + ' !important; text-decoration-color: ' + link + ' !important; }';
  }

  function customReadingColorsActive() {
    return readingBackground !== null && readingTextColor !== null;
  }

  function effectiveReadingBackground() {
    if (customReadingColorsActive()) return argbToHex(readingBackground);
    return appTheme === 'dark' ? 'rgb(18,20,26)' : 'rgb(255,255,255)';
  }

  function effectiveReadingForeground() {
    if (customReadingColorsActive()) return argbToHex(readingTextColor);
    return appTheme === 'dark' ? 'rgb(232,232,232)' : 'rgb(26,26,26)';
  }

  function updateOuterReadingColors() {
    var custom = customReadingColorsActive();
    var dark = custom ? isDarkArgb(readingBackground) : appTheme === 'dark';
    var background = effectiveReadingBackground();
    var foreground = effectiveReadingForeground();
    document.body.classList.toggle('dark', dark);
    var root = document.documentElement;
    root.style.setProperty('--jb-reader-background', background);
    root.style.setProperty('--jb-reader-foreground', foreground);
    root.style.setProperty('background-color', background, 'important');
    document.body.style.setProperty('background-color', background, 'important');
    document.body.style.setProperty('color', foreground, 'important');
    var viewer = document.getElementById('viewer');
    if (viewer) viewer.style.setProperty('background-color', background, 'important');
    var frames = document.querySelectorAll('#viewer iframe');
    for (var i = 0; i < frames.length; i++) {
      frames[i].style.setProperty('background-color', background, 'important');
    }
  }

  function applyReadingColorsToAllContents() {
    if (!rendition) return;
    rendition.getContents().forEach(function (contents) {
      applyReadingColorsToDocument(contents.document);
    });
  }

  function setReadingColors(background, textColor) {
    readingBackground = background === null || background === undefined
      ? null
      : Number(background) >>> 0;
    readingTextColor = textColor === null || textColor === undefined
      ? null
      : Number(textColor) >>> 0;
    applyTheme(appTheme);
  }

  function hasBridge() {
    return !!(window.flutter_inappwebview && window.flutter_inappwebview.callHandler);
  }

  function call(name, data) {
    if (!hasBridge()) return Promise.resolve(null);
    try {
      return window.flutter_inappwebview.callHandler(name, data);
    } catch (e) {
      console.error('Jellybris bridge error (' + name + '): ' + e);
      return Promise.resolve(null);
    }
  }

  function waitForBridge() {
    return new Promise(function (resolve, reject) {
      var attempts = 0;
      var timer = setInterval(function () {
        if (hasBridge()) {
          clearInterval(timer);
          resolve();
        } else if (++attempts > 150) {
          clearInterval(timer);
          reject(new Error('El puente WebView-Dart no está disponible.'));
        }
      }, 20);
    });
  }

  function argbToHex(value) {
    var n = Number(value) >>> 0;
    var r = (n >> 16) & 255;
    var g = (n >> 8) & 255;
    var b = n & 255;
    return 'rgb(' + r + ',' + g + ',' + b + ')';
  }

  function flattenToc(items, depth, out) {
    (items || []).forEach(function (item) {
      var label = (item.label || '').replace(/\s+/g, ' ').trim();
      if (item.href) {
        out.push({ label: label, href: item.href, depth: depth });
      }
      if (item.subitems && item.subitems.length) {
        flattenToc(item.subitems, depth + 1, out);
      }
    });
    return out;
  }

  function chapterTitleFor(location) {
    if (!location || !location.start) return '';
    var href = location.start.href || '';
    if (!href) return '';
    var clean = href.split('#')[0];
    var exact = tocList.find(function (t) { return (t.href || '').split('#')[0] === clean; });
    return exact ? exact.label : '';
  }

  function applyTheme(theme) {
    appTheme = theme === 'dark' ? 'dark' : 'light';
    updateOuterReadingColors();
    if (!rendition) return;
    var dark = isDarkArgb(customReadingColorsActive()
      ? readingBackground
      : (appTheme === 'dark' ? 0xFF12141A : 0xFFFFFFFF));
    try {
      // Feed the effective (custom or app) colors into epub.js themes before
      // any chapter iframe is rendered, then reinforce them in each content.
      rendition.themes.override('color', effectiveReadingForeground());
      rendition.themes.override('background', effectiveReadingBackground());
      rendition.themes.override('a', dark ? '#7cc4ff' : '#0b5cad');
    } catch (e) {
      console.warn('Theme error: ' + e);
    }
    applyReadingColorsToAllContents();
  }

  var lastWheelTurnAt = 0;

  function handleWheelPaging(event) {
    if (!rendition) return;
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    var dy = Number(event.deltaY || 0);
    var dx = Number(event.deltaX || 0);
    var delta = Math.abs(dy) >= Math.abs(dx) ? dy : dx;
    if (!delta || Math.abs(delta) < 1) return;
    event.preventDefault();
    var now = Date.now();
    if (now - lastWheelTurnAt < 380) return;
    lastWheelTurnAt = now;
    if (delta > 0) {
      next();
    } else {
      prev();
    }
  }

  function attachWheelPaging(doc) {
    if (!doc || doc.__jellybrisWheelAttached) return;
    doc.__jellybrisWheelAttached = true;
    doc.addEventListener('wheel', handleWheelPaging, { passive: false });
  }

  function attachSwipePaging(doc, win) {
    if (!doc || doc.__jellybrisSwipeAttached) return;
    doc.__jellybrisSwipeAttached = true;
    var startX = 0;
    var startY = 0;
    var startTime = 0;
    var tracking = false;

    doc.addEventListener('touchstart', function (event) {
      if (!event.touches || event.touches.length !== 1) {
        tracking = false;
        return;
      }
      var touch = event.touches[0];
      startX = touch.clientX;
      startY = touch.clientY;
      startTime = Date.now();
      tracking = true;
    }, { passive: true });

    doc.addEventListener('touchcancel', function () {
      tracking = false;
    }, { passive: true });

    doc.addEventListener('touchend', function (event) {
      if (!tracking || !event.changedTouches || event.changedTouches.length !== 1) {
        tracking = false;
        return;
      }
      tracking = false;
      var touch = event.changedTouches[0];
      var dx = touch.clientX - startX;
      var dy = touch.clientY - startY;
      var duration = Date.now() - startTime;
      if (duration > 800) return;
      if (Math.abs(dx) < 40 || Math.abs(dx) < Math.abs(dy) * 1.25) return;
      try {
        var selection = win && win.getSelection ? win.getSelection() : null;
        if (selection && !selection.isCollapsed && selection.toString().trim().length > 0) {
          return;
        }
      } catch (e) {
        console.warn('Swipe selection check error: ' + e);
      }
      if (dx < 0) {
        next();
      } else {
        prev();
      }
    }, { passive: true });
  }

  function setupContentHooks() {
    rendition.hooks.content.register(function (contents) {
      var doc = contents.document;
      protectDashesInDocument(doc);
      installBaseStyles(doc);
      applyUserFontToDocument(doc);
      applyFontScaleToDocument(doc);
      applyReadingColorsToDocument(doc);
      centerStandaloneImages(doc);
      attachSwipePaging(doc, contents.window);
      attachWheelPaging(doc);
      doc.addEventListener('copy', function (event) {
        try {
          var selection = contents.window.getSelection();
          if (!selection || selection.isCollapsed || !event.clipboardData) return;
          event.clipboardData.setData('text/plain', stripWordJoiners(selection.toString()));
          event.preventDefault();
        } catch (e) {
          console.warn('Copy cleanup error: ' + e);
        }
      }, true);
      doc.addEventListener('click', function (event) {
        var anchor = event.target && event.target.closest ? event.target.closest('a') : null;
        if (!anchor) return;
        var rawHref = anchor.getAttribute('href') || '';
        var absolute = anchor.href || '';
        if (/^https?:/i.test(absolute) || /^mailto:/i.test(absolute) || /^https?:/i.test(rawHref)) {
          event.preventDefault();
          event.stopPropagation();
          call('onExternalLink', { url: absolute || rawHref });
        }
      }, true);
      doc.addEventListener('contextmenu', function (event) {
        try {
          var selection = contents.window.getSelection();
          if (selection && !selection.isCollapsed && selection.toString().trim().length > 0) {
            event.preventDefault();
            event.stopPropagation();
            call('onSelectionMenu', {});
          }
        } catch (e) {
          console.warn('Context menu error: ' + e);
        }
      }, true);
      doc.addEventListener('keydown', onKeyDown, true);
    });
  }

  function setupRenditionEvents() {
    rendition.on('selected', function (cfiRange, contents) {
      var text = '';
      try {
        text = rendition.getRange(cfiRange).toString();
      } catch (e) {
        try {
          text = contents.window.getSelection().toString();
        } catch (ignored) {}
      }
      call('onSelected', { cfiRange: String(cfiRange), selectedText: stripWordJoiners(text) });
    });

    rendition.on('relocated', function (location) {
      if (!location || !location.start) return;
      var cfi = location.start.cfi || '';
      if (!cfi) return;
      var pct = typeof location.start.percentage === 'number'
        ? location.start.percentage
        : 0;
      if ((!pct || pct <= 0) && book && book.locations &&
          book.locations.length && book.locations.length() > 0) {
        try {
          var computed = book.locations.percentageFromCfi(cfi);
          if (typeof computed === 'number' && isFinite(computed)) pct = computed;
        } catch (e) {
          console.warn('Could not compute EPUB percentage: ' + e);
        }
      }
      call('onRelocated', {
        cfi: cfi,
        percentage: pct,
        chapter: chapterTitleFor(location),
        atStart: !!location.atStart,
        atEnd: !!location.atEnd
      });
    });

    rendition.on('markClicked', function (cfiRange, data) {
      var id = data && data.id ? data.id : '';
      call('onAnnotationClicked', { id: id, cfiRange: String(cfiRange || '') });
    });
  }

  function addAnnotation(annotation) {
    if (!rendition || !annotation || !annotation.cfiStart) return;
    try {
      removeAnnotation(annotation.id);
      var type = annotation.kind === 'bookmark' ? 'mark' : 'highlight';
      annotationMeta.set(annotation.id, { cfi: annotation.cfiStart, type: type });
      if (type === 'mark') {
        // EPUB bookmark: a clickable ribbon marker at the saved CFI position.
        rendition.annotations.add('mark', annotation.cfiStart, { id: annotation.id });
      } else {
        rendition.annotations.add(
          'highlight',
          annotation.cfiStart,
          { id: annotation.id },
          undefined,
          'jb-annotation',
          {
            fill: argbToHex(annotation.color || 0xFFFFEB3B),
            'fill-opacity': '0.4',
            'mix-blend-mode': 'multiply'
          }
        );
      }
    } catch (e) {
      call('onError', { message: 'No se pudo pintar la anotacion: ' + e });
    }
  }

  function removeAnnotation(id) {
    var meta = annotationMeta.get(id);
    if (!meta || !rendition) return;
    try {
      rendition.annotations.remove(meta.cfi, meta.type);
    } catch (e) {
      console.warn('Remove annotation error: ' + e);
    }
    annotationMeta.delete(id);
  }

  function nextRaw() {
    return rendition ? rendition.next().catch(function (e) { call('onError', { message: '' + e }); }) : Promise.resolve();
  }

  function prevRaw() {
    return rendition ? rendition.prev().catch(function (e) { call('onError', { message: '' + e }); }) : Promise.resolve();
  }

  // User-initiated page turns are routed through Dart so the configured page
  // transition (slide / 3D turn) can capture the outgoing WebView page and
  // animate it. TTS auto page turns call rendition.next/prev directly inside
  // makeTtsHighlightVisible so they stay instantaneous.
  function next() {
    if (hasBridge()) {
      call('onPageTurn', { forward: true });
      return Promise.resolve();
    }
    return nextRaw();
  }

  function prev() {
    if (hasBridge()) {
      call('onPageTurn', { forward: false });
      return Promise.resolve();
    }
    return prevRaw();
  }

  function onKeyDown(event) {
    if (!rendition) return;
    var key = event.key;
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    if (key === 'ArrowRight' || key === 'PageDown' || key === ' ') {
      event.preventDefault();
      event.stopPropagation();
      next();
    } else if (key === 'ArrowLeft' || key === 'PageUp') {
      event.preventDefault();
      event.stopPropagation();
      prev();
    } else if (key === 'Home') {
      event.preventDefault();
      event.stopPropagation();
      goTo(undefined);
    } else if (key === 'F11' || key === '?' || key === 'n' || key === 'N' ||
               key === 'b' || key === 'B' ||
               key === '[' || key === ']' || key === 'Escape') {
      event.preventDefault();
      event.stopPropagation();
      call('onKeyShortcut', { key: key });
    }
  }

  function goTo(target) {
    if (!rendition) return Promise.resolve();
    return rendition.display(target || undefined).catch(function (e) {
      call('onError', { message: 'No se pudo ir a la ubicación: ' + e });
    });
  }

  function clearSelection() {
    if (!rendition) return;
    try {
      rendition.getContents().forEach(function (contents) {
        var sel = contents.window.getSelection();
        if (sel) sel.removeAllRanges();
      });
    } catch (e) {
      console.warn('clearSelection error: ' + e);
    }
  }

  function normalizeExtractedText(text) {
    return String(text || '')
      .replace(/\r\n?/g, '\n')
      .replace(/[\u00AD\u200B-\u200D\u2060\uFEFF]/g, '')
      .replace(/\u00A0/g, ' ')
      .replace(/[ \t\f\v]+/g, ' ')
      .replace(/\n[ \t]+/g, '\n')
      .replace(/[ \t]+\n/g, '\n')
      .replace(/\n{3,}/g, '\n\n')
      .trim();
  }

  function extractReadableTextFromDocument(doc) {
    if (!doc) return '';
    var root = doc.body || doc.documentElement || doc;
    if (!root) return '';
    var clone = root;
    try {
      clone = root.cloneNode(true);
    } catch (e) {
      clone = root;
    }
    try {
      if (clone.querySelectorAll) {
        var ignored = clone.querySelectorAll(
          'script, style, noscript, svg, canvas, template, nav, [hidden], [aria-hidden="true"]'
        );
        for (var i = 0; i < ignored.length; i++) {
          if (ignored[i].parentNode) ignored[i].parentNode.removeChild(ignored[i]);
        }
      }
    } catch (e) {}
    var text = '';
    try {
      text = clone.innerText || '';
    } catch (e) {}
    if (!text || !text.trim()) {
      try {
        text = clone.textContent || '';
      } catch (e) {}
    }
    return normalizeExtractedText(text);
  }

  function extractCurrentTextFromRendition() {
    var pieces = [];
    try {
      if (rendition) {
        rendition.getContents().forEach(function (contents) {
          var doc = contents && contents.document ? contents.document : contents;
          var piece = extractReadableTextFromDocument(doc);
          if (piece) pieces.push(piece);
        });
      }
    } catch (e) {
      console.warn('extractCurrentTextFromRendition error: ' + e);
    }
    return pieces.join('\n\n').trim();
  }

  // Synchronous accessor for the currently rendered chapter. Useful as a
  // fallback because evaluateJavascript cannot serialize Promises.
  function getCurrentChapterText() {
    return extractCurrentTextFromRendition();
  }

  function findSpineSection(target) {
    if (!book || !book.spine) return null;
    try {
      var direct = book.spine.get(target);
      if (direct) return direct;
    } catch (e) {}
    try {
      var clean = String(target || '').split('#')[0];
      var items = book.spine.spineItems || [];
      for (var i = 0; i < items.length; i++) {
        var item = items[i];
        var href = String(item.href || item.url || item.canonical || '').split('#')[0];
        if (!href) continue;
        if (href === clean || href.endsWith('/' + clean) || clean.endsWith('/' + href)) {
          return item;
        }
      }
    } catch (e) {}
    return null;
  }

  async function requestChapterText(requestId, href) {
    var rawTarget = href ? String(href).trim() : '';
    var cleanTarget = rawTarget;
    var hashIndex = cleanTarget.indexOf('#');
    if (hashIndex >= 0) cleanTarget = cleanTarget.substring(0, hashIndex);
    cleanTarget = cleanTarget.trim();

    var text = '';
    try {
      var doc = null;
      if (cleanTarget) {
        try {
          var loaded = await book.load(cleanTarget);
          if (loaded) {
            if (loaded.document) doc = loaded.document;
            else if (loaded.content && loaded.content.document) doc = loaded.content.document;
            else doc = loaded;
          }
        } catch (e) {
          console.warn('requestChapterText book.load error: ' + e);
        }
        if (!doc) {
          try {
            var section = findSpineSection(cleanTarget) || findSpineSection(rawTarget);
            if (section && typeof section.load === 'function') {
              var contents = await section.load(book.load.bind(book));
              if (contents) doc = contents.document ? contents.document : contents;
            }
          } catch (e) {
            console.warn('requestChapterText spine load error: ' + e);
          }
        }
      }
      if (doc) {
        text = extractReadableTextFromDocument(doc);
      } else if (!cleanTarget) {
        text = extractCurrentTextFromRendition();
      }
    } catch (e) {
      console.warn('requestChapterText error: ' + e);
    }
    call('onChapterText', { id: requestId, text: text || '' });
  }

  function setDoublePage(enabled) {
    var on = !!enabled;
    document.body.classList.toggle('jb-spread-double', on);
    if (!rendition) return;
    try {
      rendition.spread(on ? 'auto' : 'none', 600);
      var viewer = document.getElementById('viewer');
      if (viewer && viewer.clientWidth > 0 && viewer.clientHeight > 0) {
        rendition.resize(viewer.clientWidth, viewer.clientHeight);
      }
    } catch (e) {
      call('onError', { message: 'No se pudo cambiar la vista de p\u00e1ginas: ' + e });
    }
  }

  async function openReader() {
    try {
      await waitForBridge();
      var payload = await call('getBook', {});
      if (!payload || !payload.epubBase64) {
        throw new Error('No se recibieron los datos del EPUB.');
      }

      document.getElementById('loading').style.display = 'none';
      appTheme = payload.theme === 'dark' ? 'dark' : 'light';
      readingBackground = payload.backgroundColor === null ||
          payload.backgroundColor === undefined
        ? null
        : Number(payload.backgroundColor) >>> 0;
      readingTextColor = payload.textColor === null ||
          payload.textColor === undefined
        ? null
        : Number(payload.textColor) >>> 0;
      applyTheme(appTheme);

      var doublePage = !!payload.doublePage;
      document.body.classList.toggle('jb-spread-double', doublePage);
      fontStack = payload.fontFamily ? String(payload.fontFamily) : '';
      fontScale = payload.fontScale ? Number(payload.fontScale) : 100;
      if (!isFinite(fontScale) || fontScale <= 0) fontScale = 100;

      book = ePub();
      await book.open(payload.epubBase64, 'base64');
      try {
        await book.locations.generate(1600);
      } catch (e) {
        console.warn('Could not generate EPUB locations: ' + e);
      }

      rendition = book.renderTo('viewer', {
        width: '100%',
        height: '100%',
        spread: doublePage ? 'auto' : 'none',
        minSpreadWidth: 600,
        flow: 'paginated',
        manager: 'default',
        allowScriptedContent: false
      });

      setupContentHooks();
      setupRenditionEvents();

      book.loaded.navigation.then(function (navigation) {
        tocList = flattenToc(navigation.toc || [], 0, []);
        call('onToc', { toc: tocList });
      }).catch(function (e) {
        call('onError', { message: 'No se pudo leer el índice: ' + e });
      });

      (payload.annotations || []).forEach(function (annotation) {
        if (annotation && annotation.cfiStart) addAnnotation(annotation);
      });

      var initial = payload.cfi && payload.cfi.length > 0 ? payload.cfi : undefined;
      try {
        await rendition.display(initial);
      } catch (e) {
        // A stale CFI must not prevent opening the book.
        await rendition.display();
      }
      applyTheme(payload.theme || 'light');
      applyReadingColorsToAllContents();
      applyFontScaleToAllContents();
      call('onReady', {});
    } catch (e) {
      var loading = document.getElementById('loading');
      if (loading) loading.textContent = 'No se pudo abrir el EPUB';
      call('onError', { message: (e && e.message) ? e.message : String(e) });
    }
  }

  var ttsHighlightToken = 0;

  function normalizeSearchText(value) {
    return stripWordJoiners(String(value || ''))
      .replace(/\u00AD/g, '')
      .replace(/[\u00A0\u2000-\u200B\u202F\u205F\u3000]/g, ' ')
      .replace(/\s+/g, ' ')
      .trim();
  }

  function clearTtsHighlightInDocument(doc) {
    if (!doc) return;
    try {
      var marks = doc.querySelectorAll('span.jb-tts-highlight');
      for (var i = 0; i < marks.length; i++) {
        var mark = marks[i];
        var parent = mark.parentNode;
        if (!parent) continue;
        while (mark.firstChild) parent.insertBefore(mark.firstChild, mark);
        parent.removeChild(mark);
        if (parent.normalize) parent.normalize();
      }
    } catch (e) {}
  }

  function clearAllTtsHighlights(advanceToken) {
    if (advanceToken !== false) ttsHighlightToken++;
    try {
      if (rendition) {
        rendition.getContents().forEach(function (contents) {
          var doc = contents && contents.document ? contents.document : contents;
          clearTtsHighlightInDocument(doc);
        });
      }
    } catch (e) {}
  }

  function collectSearchableText(doc) {
    var map = [];
    var chars = [];
    var lastWasSpace = true;
    if (!doc || !doc.body) return { text: '', map: map };
    try {
      var walker = doc.createTreeWalker(doc.body, NodeFilter.SHOW_TEXT, null);
      var node;
      while ((node = walker.nextNode())) {
        var parent = node.parentNode;
        if (!parent) continue;
        if (parent.closest && parent.closest(
          'script, style, noscript, svg, canvas, template, nav, [hidden], [aria-hidden="true"], .jb-tts-highlight'
        )) {
          continue;
        }
        var text = node.nodeValue || '';
        for (var i = 0; i < text.length; i++) {
          var ch = text.charAt(i);
          var code = ch.charCodeAt(0);
          if (code === 0x00AD || code === 0x200B || code === 0x200C ||
              code === 0x200D || code === 0x2060 || code === 0xFEFF) {
            continue;
          }
          if (/\s/.test(ch) || code === 0x00A0) {
            if (!lastWasSpace) {
              chars.push(' ');
              map.push({ node: node, offset: i });
              lastWasSpace = true;
            }
          } else {
            chars.push(ch);
            map.push({ node: node, offset: i });
            lastWasSpace = false;
          }
        }
      }
    } catch (e) {
      console.warn('collectSearchableText error: ' + e);
    }
    return { text: chars.join(''), map: map };
  }

  function wrapSearchRangeWithHighlight(doc, map, start, end) {
    if (start < 0 || end > map.length || start >= end) return [];
    var groups = [];
    var current = null;
    for (var i = start; i < end; i++) {
      var m = map[i];
      if (!m || !m.node) continue;
      if (!current || current.node !== m.node) {
        current = { node: m.node, start: m.offset, end: m.offset + 1 };
        groups.push(current);
      } else {
        current.end = m.offset + 1;
      }
    }
    var marks = [];
    for (var g = groups.length - 1; g >= 0; g--) {
      var group = groups[g];
      var node = group.node;
      var parent = node.parentNode;
      if (!parent || !node.nodeValue) continue;
      var startOffset = Math.max(0, group.start);
      var endOffset = Math.min(node.nodeValue.length, group.end);
      if (endOffset <= startOffset) continue;
      var targetNode = node;
      try {
        if (startOffset > 0) targetNode = targetNode.splitText(startOffset);
        var length = endOffset - startOffset;
        if (length < targetNode.nodeValue.length) targetNode.splitText(length);
        var span = doc.createElement('span');
        span.className = 'jb-tts-highlight';
        span.style.backgroundColor = 'rgba(255, 193, 7, 0.45)';
        span.style.borderRadius = '2px';
        span.style.boxShadow = '0 0 0 1px rgba(255, 193, 7, 0.25)';
        span.style.transition = 'background-color 120ms ease';
        parent.insertBefore(span, targetNode);
        span.appendChild(targetNode);
        marks.push(span);
      } catch (e) {
        console.warn('wrapSearchRangeWithHighlight error: ' + e);
      }
    }
    return marks;
  }

  function highlightTargetInDocument(doc, target) {
    var search = normalizeSearchText(target);
    if (!search) return [];
    var data = collectSearchableText(doc);
    if (!data.text) return [];
    var index = data.text.indexOf(search);
    if (index < 0) {
      var lowerText = data.text.toLowerCase();
      var lowerSearch = search.toLowerCase();
      if (lowerText.length === data.text.length) {
        index = lowerText.indexOf(lowerSearch);
      }
    }
    if (index < 0) return [];
    return wrapSearchRangeWithHighlight(doc, data.map, index, index + search.length);
  }

  async function makeTtsHighlightVisible(mark, token) {
    if (!mark || !rendition) return;
    var doc = mark.ownerDocument;
    var win = doc && doc.defaultView;
    if (!win) return;
    for (var attempt = 0; attempt < 24 && token === ttsHighlightToken; attempt++) {
      var rect = mark.getBoundingClientRect();
      var width = win.innerWidth || doc.documentElement.clientWidth || 0;
      var height = win.innerHeight || doc.documentElement.clientHeight || 0;
      if (width <= 0 || height <= 0 || (rect.width === 0 && rect.height === 0)) {
        await new Promise(function (resolve) { setTimeout(resolve, 30); });
        continue;
      }
      var visible = rect.bottom > 0 && rect.top < height &&
        rect.right > 0 && rect.left < width;
      if (visible) return;
      var before = rendition.location && rendition.location.start
        ? rendition.location.start.cfi
        : '';
      try {
        if (rect.left >= width || rect.top >= height) {
          await rendition.next();
        } else {
          await rendition.prev();
        }
      } catch (e) {
        return;
      }
      var after = rendition.location && rendition.location.start
        ? rendition.location.start.cfi
        : '';
      if (after === before && attempt > 1) return;
      await new Promise(function (resolve) { setTimeout(resolve, 30); });
    }
  }

  async function ttsHighlightSentence(text) {
    if (!rendition) return;
    var token = ++ttsHighlightToken;
    clearAllTtsHighlights(false);
    var target = normalizeSearchText(text);
    if (!target) return;
    var marks = [];
    for (var attempt = 0; attempt < 15 && token === ttsHighlightToken; attempt++) {
      clearAllTtsHighlights(false);
      try {
        var contents = rendition.getContents();
        for (var i = 0; i < contents.length; i++) {
          var entry = contents[i];
          var doc = entry && entry.document ? entry.document : entry;
          marks = highlightTargetInDocument(doc, target);
          if (marks.length) break;
        }
      } catch (e) {
        console.warn('ttsHighlightSentence error: ' + e);
      }
      if (marks.length) break;
      await new Promise(function (resolve) { setTimeout(resolve, 120); });
    }
    if (!marks.length || token !== ttsHighlightToken) return;
    await makeTtsHighlightVisible(marks[0], token);
  }

  function clearTtsHighlight() {
    clearAllTtsHighlights(true);
  }

  window.JellybrisReader = {
    next: nextRaw,
    prev: prevRaw,
    nextRaw: nextRaw,
    prevRaw: prevRaw,
    goTo: goTo,
    addAnnotation: addAnnotation,
    removeAnnotation: removeAnnotation,
    clearSelection: clearSelection,
    setTheme: applyTheme,
    setDoublePage: setDoublePage,
    setFontFamily: setFontFamily,
    setFontScale: setFontScale,
    setReadingColors: setReadingColors,
    requestChapterText: requestChapterText,
    getCurrentChapterText: getCurrentChapterText,
    ttsHighlightSentence: ttsHighlightSentence,
    clearTtsHighlight: clearTtsHighlight
  };

  window.addEventListener('keydown', onKeyDown);
  attachSwipePaging(document, window);
  if (document.readyState === 'complete' || document.readyState === 'interactive') {
    openReader();
  } else {
    window.addEventListener('DOMContentLoaded', openReader);
  }
})();
