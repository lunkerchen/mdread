// MDRead — reading surface behaviour.
// Runs inside the app's WKWebView. Talks to Swift through three message
// handlers: copyCode, linkClick, scrollSpy. Everything degrades silently if a
// handler is absent (the same page is reused for PDF export and print).

(function () {
  'use strict';

  var bridge = (window.webkit && window.webkit.messageHandlers) || {};
  var darkQuery = window.matchMedia('(prefers-color-scheme: dark)');

  function post(name, payload) {
    var handler = bridge[name];
    if (handler) handler.postMessage(payload);
  }

  // Interface strings are injected by the app as window.MDREAD_I18N.
  function t(key, fallback) {
    var table = window.MDREAD_I18N || {};
    return table[key] || fallback;
  }

  function el(tag, className, text) {
    var node = document.createElement(tag);
    if (className) node.className = className;
    if (text != null) node.textContent = text;
    return node;
  }

  var ICON_EXPAND =
    '<svg width="13" height="13" viewBox="0 0 14 14" fill="none" stroke="currentColor" ' +
    'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">' +
    '<polyline points="9,1 13,1 13,5"/><polyline points="5,13 1,13 1,9"/>' +
    '<line x1="13" y1="1" x2="8" y2="6"/><line x1="1" y1="13" x2="6" y2="8"/></svg>';

  var ICON_COPY =
    '<svg width="13" height="13" viewBox="0 0 14 14" fill="none" stroke="currentColor" ' +
    'stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">' +
    '<rect x="4.5" y="4.5" width="8" height="8" rx="1.6"/>' +
    '<path d="M9.5 4.5V3A1.5 1.5 0 0 0 8 1.5H3A1.5 1.5 0 0 0 1.5 3v5A1.5 1.5 0 0 0 3 9.5h1.5"/></svg>';

  /* ------------------------------------------------------------------ code */

  function wireCodeBlocks() {
    document.querySelectorAll('.markdown-body pre > code').forEach(function (code) {
      var pre = code.parentElement;
      var block = el('div', 'code-block');
      pre.parentNode.insertBefore(block, pre);
      block.appendChild(pre);

      var btn = el('button', 'code-copy-btn');
      btn.title = t('w_copy', 'Copy');
      btn.setAttribute('aria-label', t('w_copy', 'Copy'));
      btn.innerHTML = ICON_COPY;

      var timer = null;
      btn.addEventListener('click', function (event) {
        event.stopPropagation();
        post('copyCode', code.textContent.replace(/\n$/, ''));
        btn.textContent = t('w_copied', 'Copied');
        btn.classList.add('copied');
        clearTimeout(timer);
        timer = setTimeout(function () {
          btn.innerHTML = ICON_COPY;
          btn.classList.remove('copied');
        }, 1400);
      });

      block.appendChild(btn);
    });
  }

  /* --------------------------------------------------------------- overlay */

  var overlay = null;
  var stage = null;
  var toolbar = null;
  var zoomLabel = null;
  var view = { scale: 1, x: 0, y: 0, dragging: false, originX: 0, originY: 0, target: null };

  function buildOverlay() {
    overlay = el('div');
    overlay.id = 'md-modal';

    toolbar = el('div', 'md-toolbar');

    var out = el('button', 'md-btn', '\u2212');
    out.title = t('zoom_out', 'Zoom out');
    zoomLabel = el('span', 'md-level', '100%');
    var zin = el('button', 'md-btn', '+');
    zin.title = t('zoom_in', 'Zoom in');
    var fit = el('button', 'md-btn', t('w_fit', 'Fit'));
    fit.title = t('w_fit', 'Fit');
    var spacer = el('div', 'spacer');
    var close = el('button', 'md-btn', '\u2715');
    close.title = t('w_close', 'Close') + ' (Esc)';

    toolbar.append(out, zoomLabel, zin, fit, spacer, close);

    stage = el('div', 'md-stage');
    overlay.append(toolbar, stage);
    document.body.appendChild(overlay);

    out.addEventListener('click', function () { zoomBy(1 / 1.25); });
    zin.addEventListener('click', function () { zoomBy(1.25); });
    fit.addEventListener('click', resetView);
    close.addEventListener('click', closeOverlay);

    overlay.addEventListener('click', function (event) {
      if (event.target === overlay) closeOverlay();
    });

    document.addEventListener('keydown', function (event) {
      if (!overlay.classList.contains('active')) return;
      if (event.key === 'Escape') closeOverlay();
      if (event.key === '+' || event.key === '=') zoomBy(1.25);
      if (event.key === '-') zoomBy(1 / 1.25);
      if (event.key === '0') resetView();
    });

    stage.addEventListener('wheel', function (event) {
      if (!view.target) return;
      event.preventDefault();
      zoomBy(event.deltaY < 0 ? 1.12 : 1 / 1.12);
    }, { passive: false });

    stage.addEventListener('pointerdown', function (event) {
      if (!view.target) return;
      view.dragging = true;
      view.originX = event.clientX - view.x;
      view.originY = event.clientY - view.y;
      stage.classList.add('panning');
      stage.setPointerCapture(event.pointerId);
    });

    stage.addEventListener('pointermove', function (event) {
      if (!view.dragging) return;
      view.x = event.clientX - view.originX;
      view.y = event.clientY - view.originY;
      applyTransform();
    });

    stage.addEventListener('pointerup', function (event) {
      view.dragging = false;
      stage.classList.remove('panning');
      try { stage.releasePointerCapture(event.pointerId); } catch (_) {}
    });
  }

  function applyTransform() {
    if (!view.target) return;
    view.target.style.transform =
      'translate(' + view.x + 'px,' + view.y + 'px) scale(' + view.scale + ')';
    zoomLabel.textContent = Math.round(view.scale * 100) + '%';
  }

  function zoomBy(factor) {
    if (!view.target) return;
    view.scale = Math.min(6, Math.max(0.2, view.scale * factor));
    applyTransform();
  }

  function resetView() {
    view.scale = 1;
    view.x = 0;
    view.y = 0;
    applyTransform();
  }

  function openOverlay(content) {
    if (!overlay) buildOverlay();
    stage.replaceChildren(content);
    view.target = content;
    view.scale = 1;
    view.x = 0;
    view.y = 0;
    applyTransform();
    overlay.classList.add('active');
  }

  function closeOverlay() {
    if (!overlay) return;
    overlay.classList.remove('active');
    view.target = null;
    setTimeout(function () { if (!view.target) stage.replaceChildren(); }, 200);
  }

  /* ---------------------------------------------------------------- tables */

  function wireTables() {
    document.querySelectorAll('.table-wrapper').forEach(function (wrapper) {
      var table = wrapper.querySelector('table');
      if (!table) return;

      var btn = el('button', 'table-expand-btn');
      btn.title = t('w_fullscreen', 'Open full screen');
      btn.setAttribute('aria-label', t('w_fullscreen', 'Open full screen'));
      btn.innerHTML = ICON_EXPAND;
      btn.addEventListener('click', function (event) {
        event.stopPropagation();
        openOverlay(table.cloneNode(true));
      });
      wrapper.appendChild(btn);
    });
  }

  /* --------------------------------------------------------------- mermaid */

  function wireMermaidDiagrams() {
    document.querySelectorAll('.markdown-body pre.mermaid').forEach(function (block) {
      var btn = el('button', 'mermaid-expand-btn');
      btn.title = t('w_fullscreen', 'Open full screen');
      btn.setAttribute('aria-label', t('w_fullscreen', 'Open full screen'));
      btn.innerHTML = ICON_EXPAND;
      btn.addEventListener('click', function (event) {
        event.stopPropagation();
        var svg = block.querySelector('svg');
        if (svg) openOverlay(svg.cloneNode(true));
      });
      block.appendChild(btn);
    });
  }

  var mermaidDone = Promise.resolve();

  // Renders run one after another, so quick theme switches cannot interleave.
  function queueMermaid() {
    mermaidDone = mermaidDone.then(renderMermaid).then(measureHeadings);
  }

  function renderMermaid() {
    if (!window.mermaid) return;
    try {
      window.mermaid.initialize({
        startOnLoad: false,
        securityLevel: 'strict',
        theme: darkQuery.matches ? 'dark' : 'default',
        fontFamily: getComputedStyle(document.body).fontFamily,
        flowchart: { htmlLabels: true, curve: 'basis' }
      });
      var nodes = Array.prototype.slice.call(
        document.querySelectorAll('.markdown-body pre.mermaid')
      );
      if (!nodes.length) return;
      nodes.forEach(function (node) {
        if (node.mdreadSource == null) {
          node.mdreadSource = node.cloneNode(true);
          return;
        }
        // Hold the height while the drawing is replaced, or the page would jump.
        node.style.minHeight = node.offsetHeight + 'px';
        node.removeAttribute('data-processed');
        node.replaceChildren.apply(node, node.mdreadSource.cloneNode(true).childNodes);
      });
      var finish = function () {
        nodes.forEach(function (node) { node.style.minHeight = ''; });
        wireMermaidDiagrams();
      };
      return window.mermaid.run({ nodes: nodes, suppressErrors: true }).then(finish, finish);
    } catch (error) {
      // A malformed diagram must not take the rest of the document with it.
      console.warn('mermaid failed:', error);
    }
  }

  /* ----------------------------------------------------------------- katex */

  function renderMath() {
    if (!window.renderMathInElement) return;
    try {
      window.renderMathInElement(document.querySelector('.markdown-body'), {
        delimiters: [
          { left: '$$', right: '$$', display: true },
          { left: '\\[', right: '\\]', display: true },
          { left: '$', right: '$', display: false },
          { left: '\\(', right: '\\)', display: false }
        ],
        throwOnError: false,
        ignoredTags: ['script', 'noscript', 'style', 'textarea', 'pre', 'code']
      });
    } catch (error) {
      console.warn('katex failed:', error);
    }
  }

  /* ------------------------------------------------------------------ links */

  // Not in boot(): an unhandled click would make WebKit load the page again.
  document.addEventListener('click', function (event) {
    var anchor = event.target.closest && event.target.closest('a[href]');
    if (!anchor) return;
    event.preventDefault();
    var href = anchor.getAttribute('href').trim();

    if (href.charAt(0) === '#') {
      var target = document.getElementById(href.slice(1));
      if (target) {
        jumpTo(target);
        post('linkClick', { kind: 'anchor', value: href.slice(1) });
      }
      return;
    }

    if (href) {
      // Resolving a relative href here would lose any leading "../".
      var absolute = /^[a-z][a-z0-9+.-]*:/i.test(href);
      post('linkClick', { kind: 'external', value: absolute ? anchor.href : href });
    }
  });

  var jumpTarget = null;

  function showJumpTarget() {
    if (jumpTarget) jumpTarget.scrollIntoView({ behavior: 'smooth', block: 'start' });
  }

  // Diagrams above the target add their height late, so jump again after them.
  function jumpTo(node) {
    restoreY = 0; // a jump is a user move too
    jumpTarget = node;
    showJumpTarget();
    mermaidDone.then(showJumpTarget);
  }

  /* --------------------------------------------------------------- scrollspy */

  var headings = [];
  var activeId = '';
  var lockedId = '';
  var unlockTimer = null;

  function collectHeadings() {
    headings = Array.prototype.slice
      .call(document.querySelectorAll('.markdown-body h1[id], .markdown-body h2[id], ' +
        '.markdown-body h3[id], .markdown-body h4[id]'))
      .map(function (node) {
        return { id: node.id, top: 0, node: node };
      });
    measureHeadings();
  }

  function measureHeadings() {
    headings.forEach(function (heading) {
      heading.top = heading.node.getBoundingClientRect().top + window.scrollY;
    });
  }

  function currentHeadingId() {
    if (!headings.length) return '';
    var line = window.scrollY + 96;
    var current = headings[0].id;
    for (var i = 0; i < headings.length; i++) {
      if (headings[i].top <= line) current = headings[i].id;
      else break;
    }
    return current;
  }

  function reportActive() {
    var id = lockedId || currentHeadingId();
    if (id && id !== activeId) {
      activeId = id;
      post('scrollSpy', id);
    }
  }

  var ticking = false;
  window.addEventListener('scroll', function () {
    if (ticking) return;
    ticking = true;
    window.requestAnimationFrame(function () {
      ticking = false;
      reportActive();
    });
  }, { passive: true });

  window.addEventListener('resize', function () {
    measureHeadings();
    reportActive();
  });

  window.addEventListener('pointerdown', function () {
    if (lockedId) {
      lockedId = '';
      clearTimeout(unlockTimer);
      reportActive();
    }
  }, { passive: true });

  // Called from Swift when the sidebar requests a jump.
  window.mdreadScrollTo = function (id) {
    var node = document.getElementById(id);
    if (!node) return false;
    lockedId = id;
    clearTimeout(unlockTimer);
    unlockTimer = setTimeout(function () {
      lockedId = '';
      reportActive();
    }, 900);
    jumpTo(node);
    post('scrollSpy', id);
    return true;
  };

  window.mdreadReady = function () {
    collectHeadings();
    reportActive();
    post('ready', { headings: headings.length });
  };

  /* --------------------------------------------------------- scroll restore */

  // Where the reader was before a live reload, passed by the app as ?y=.
  var restoreY = Number(new URLSearchParams(window.location.search).get('y')) || 0;

  function restoreScroll() {
    if (restoreY) window.scrollTo(0, restoreY);
  }

  // Once the user scrolls, their position wins. Other input does not count,
  // and scrollY cannot tell: it also changes while diagrams are being drawn.
  var SCROLL_KEYS = [' ', 'ArrowUp', 'ArrowDown', 'PageUp', 'PageDown', 'Home', 'End'];
  function userScrolled() { restoreY = 0; jumpTarget = null; }
  window.addEventListener('wheel', function (event) {
    if (event.deltaY) userScrolled();
  }, { passive: true });
  window.addEventListener('keydown', function (event) {
    // Space presses a focused control instead of scrolling.
    var presses = event.key === ' ' && event.target.closest && event.target.closest('button, summary');
    if (SCROLL_KEYS.indexOf(event.key) >= 0 && !presses) userScrolled();
  });
  window.addEventListener('pointerdown', function (event) {
    if (event.clientX >= document.documentElement.clientWidth) userScrolled(); // scrollbar
  });

  // Called from Swift before a reload; a pending restore is the true position.
  window.mdreadScrollY = function () { return restoreY || window.scrollY; };

  /* ------------------------------------------------------------------- boot */

  function boot() {
    renderMath();
    wireCodeBlocks();
    wireTables();
    queueMermaid();
    mermaidDone.then(showJumpTarget); // for a jump made before the first drawing was queued
    darkQuery.addEventListener('change', queueMermaid);
    window.mdreadReady();

    // Images and diagrams add height late, so restore now and again after both.
    restoreScroll();
    var loaded = new Promise(function (resolve) {
      if (document.readyState === 'complete') resolve();
      else window.addEventListener('load', resolve);
    });
    Promise.all([mermaidDone, loaded]).then(function () {
      restoreScroll();
      restoreY = 0;
    });
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();
