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
  var annotationCfi = new Map();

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
    var dark = theme === 'dark';
    document.body.classList.toggle('dark', dark);
    if (!rendition) return;
    try {
      rendition.themes.override('color', dark ? '#e8e8e8' : '#1a1a1a');
      rendition.themes.override('background', dark ? '#12141a' : '#ffffff');
      rendition.themes.override('a', dark ? '#7cc4ff' : '#0b5cad');
    } catch (e) {
      console.warn('Theme error: ' + e);
    }
  }

  function setupContentHooks() {
    rendition.hooks.content.register(function (contents) {
      var doc = contents.document;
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
      call('onSelected', { cfiRange: String(cfiRange), selectedText: text || '' });
    });

    rendition.on('relocated', function (location) {
      if (!location || !location.start) return;
      var cfi = location.start.cfi || '';
      if (!cfi) return;
      var pct = typeof location.start.percentage === 'number' ? location.start.percentage : 0;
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
      annotationCfi.set(annotation.id, annotation.cfiStart);
      rendition.annotations.highlight(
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
    } catch (e) {
      call('onError', { message: 'No se pudo pintar la anotación: ' + e });
    }
  }

  function removeAnnotation(id) {
    var cfi = annotationCfi.get(id);
    if (!cfi || !rendition) return;
    try {
      rendition.annotations.remove(cfi, 'highlight');
    } catch (e) {
      console.warn('Remove annotation error: ' + e);
    }
    annotationCfi.delete(id);
  }

  function next() {
    return rendition ? rendition.next().catch(function (e) { call('onError', { message: '' + e }); }) : Promise.resolve();
  }

  function prev() {
    return rendition ? rendition.prev().catch(function (e) { call('onError', { message: '' + e }); }) : Promise.resolve();
  }

  function onKeyDown(event) {
    if (!rendition) return;
    var key = event.key;
    if (key === 'ArrowRight' || key === 'PageDown' || key === ' ') {
      event.preventDefault();
      next();
    } else if (key === 'ArrowLeft' || key === 'PageUp') {
      event.preventDefault();
      prev();
    } else if (key === 'Home') {
      event.preventDefault();
      goTo(undefined);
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

  async function openReader() {
    try {
      await waitForBridge();
      var payload = await call('getBook', {});
      if (!payload || !payload.epubBase64) {
        throw new Error('No se recibieron los datos del EPUB.');
      }

      document.getElementById('loading').style.display = 'none';
      applyTheme(payload.theme || 'light');

      book = ePub();
      await book.open(payload.epubBase64, 'base64');

      rendition = book.renderTo('viewer', {
        width: '100%',
        height: '100%',
        spread: 'none',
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
      call('onReady', {});
    } catch (e) {
      var loading = document.getElementById('loading');
      if (loading) loading.textContent = 'No se pudo abrir el EPUB';
      call('onError', { message: (e && e.message) ? e.message : String(e) });
    }
  }

  window.JellybrisReader = {
    next: next,
    prev: prev,
    goTo: goTo,
    addAnnotation: addAnnotation,
    removeAnnotation: removeAnnotation,
    clearSelection: clearSelection,
    setTheme: applyTheme
  };

  window.addEventListener('keydown', onKeyDown);
  if (document.readyState === 'complete' || document.readyState === 'interactive') {
    openReader();
  } else {
    window.addEventListener('DOMContentLoaded', openReader);
  }
})();
