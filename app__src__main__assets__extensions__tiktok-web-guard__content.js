/*
 * TikTok Web Guard — bloqueia somente chamadas para abrir/instalar o app.
 * Não remove vídeos, feed, login, comentários ou navegação interna.
 */
(function () {
  'use strict';

  if (window.top !== window) return;
  if (!/(^|\.)tiktok\.com$/i.test(location.hostname)) return;
  if (window.__nmTikTokWebGuardInstalled) return;
  window.__nmTikTokWebGuardInstalled = true;

  var state = window.__nmTikTokWebGuard = {
    version: 1,
    blockedClicks: 0,
    blockedWindows: 0,
    hiddenPrompts: 0
  };

  var APP_PACKAGES = [
    'com.zhiliaoapp.musically',
    'com.zhiliaoapp.musically.go',
    'com.ss.android.ugc.trill'
  ];

  var CTA_TEXT = /open\s+(the\s+)?(tiktok\s+)?app|open\s+tiktok|download\s+(the\s+)?(app|tiktok)|install\s+(the\s+)?(app|tiktok)|get\s+(the\s+)?app|continue\s+in\s+app|watch\s+in\s+app|use\s+(the\s+)?app|abrir\s+(o\s+)?(tiktok|aplicativo|app)|baixar\s+(o\s+)?(tiktok|aplicativo|app)|instalar\s+(o\s+)?(tiktok|aplicativo|app)|continuar\s+no\s+app/i;

  function isTikTokAppUrl(raw) {
    if (!raw) return false;
    try {
      var url = new URL(String(raw), location.href);
      var scheme = url.protocol.toLowerCase();
      var host = (url.hostname || '').toLowerCase();

      if (scheme.indexOf('snssdk') === 0 || scheme === 'tiktok:') return true;

      if (scheme === 'intent:') {
        var intent = String(raw).toLowerCase();
        return intent.indexOf('snssdk') >= 0 ||
          APP_PACKAGES.some(function (pkg) { return intent.indexOf(pkg) >= 0; });
      }

      if (scheme === 'market:' &&
          APP_PACKAGES.indexOf(url.searchParams.get('id')) >= 0) return true;

      if (host === 'snssdk1233.onelink.me') return true;

      if (host === 'play.google.com' &&
          url.pathname.indexOf('/store/apps/details') === 0) {
        return APP_PACKAGES.indexOf(url.searchParams.get('id')) >= 0;
      }

      if (host === 'apps.apple.com') {
        return url.pathname.indexOf('id835599320') >= 0 ||
          /\/app\/tiktok(?:\/|$)/i.test(url.pathname);
      }
    } catch (_) {}
    return false;
  }

  function stopEvent(event) {
    if (!event) return;
    event.preventDefault();
    event.stopPropagation();
    if (event.stopImmediatePropagation) event.stopImmediatePropagation();
    state.blockedClicks++;
  }

  function hide(element) {
    if (!element || element === document.body || element === document.documentElement) return;
    if (element.getAttribute('data-nm-tiktok-hidden') === '1') return;
    element.setAttribute('data-nm-tiktok-hidden', '1');
    element.setAttribute('aria-hidden', 'true');
    element.style.setProperty('display', 'none', 'important');
    element.style.setProperty('visibility', 'hidden', 'important');
    element.style.setProperty('pointer-events', 'none', 'important');
    state.hiddenPrompts++;
  }

  function isOverlay(element) {
    if (!element || element.nodeType !== 1) return false;
    var role = (element.getAttribute('role') || '').toLowerCase();
    var ariaModal = element.getAttribute('aria-modal') === 'true';
    var cls = typeof element.className === 'string' ? element.className : '';
    var classHint = /(modal|dialog|download.?app|open.?app|app.?banner|install.?app)/i.test(cls);
    var position = '';
    try { position = getComputedStyle(element).position; } catch (_) {}
    return role === 'dialog' || ariaModal || classHint ||
      position === 'fixed' || position === 'sticky';
  }

  function hidePromptFor(control) {
    if (!control) return;
    var dialog = control.closest &&
      control.closest('[role="dialog"],[aria-modal="true"],dialog,[class*="Modal"],[class*="modal"]');
    if (dialog) {
      hide(dialog);
      var parent = dialog.parentElement;
      if (parent && parent !== document.body && isOverlay(parent) &&
          !parent.querySelector('video,iframe')) hide(parent);
      return;
    }

    var node = control;
    for (var i = 0; node && i < 6; i++, node = node.parentElement) {
      if (!isOverlay(node)) continue;
      if (node.querySelector && node.querySelector('video,iframe,audio')) continue;
      var rect;
      try { rect = node.getBoundingClientRect(); } catch (_) { rect = null; }
      if (rect && rect.width > 0 && rect.height > 0 &&
          rect.height < Math.max(240, window.innerHeight * 0.72)) {
        hide(node);
        return;
      }
    }
  }

  function controlLabel(element) {
    if (!element) return '';
    return [
      element.innerText,
      element.getAttribute && element.getAttribute('aria-label'),
      element.getAttribute && element.getAttribute('title'),
      element.getAttribute && element.getAttribute('data-e2e')
    ].filter(Boolean).join(' ').trim().slice(0, 240);
  }

  function inspect(root) {
    if (!root || !root.querySelectorAll) return;

    var anchors = [];
    if (root.matches && root.matches('a[href]')) anchors.push(root);
    anchors = anchors.concat(Array.prototype.slice.call(root.querySelectorAll('a[href]')));

    anchors.forEach(function (anchor) {
      if (isTikTokAppUrl(anchor.href)) {
        anchor.setAttribute('data-nm-tiktok-app-link', '1');
        hidePromptFor(anchor);
      }
    });

    var controls = [];
    if (root.matches && root.matches('button,[role="button"],a')) controls.push(root);
    controls = controls.concat(Array.prototype.slice.call(
      root.querySelectorAll('button,[role="button"],a')
    ));

    controls.forEach(function (control) {
      if (CTA_TEXT.test(controlLabel(control))) hidePromptFor(control);
    });

    var dialogs = [];
    if (root.matches && root.matches('[role="dialog"],[aria-modal="true"],dialog')) dialogs.push(root);
    dialogs = dialogs.concat(Array.prototype.slice.call(
      root.querySelectorAll('[role="dialog"],[aria-modal="true"],dialog')
    ));
    dialogs.forEach(function (dialog) {
      var text = (dialog.innerText || '').slice(0, 500);
      if (CTA_TEXT.test(text) && !dialog.querySelector('video,iframe')) hide(dialog);
    });
  }

  function findAnchor(target) {
    var node = target;
    while (node && node !== document) {
      if (node.nodeType === 1 && node.matches && node.matches('a[href]')) return node;
      node = node.parentNode;
    }
    return null;
  }

  function handleClick(event) {
    var anchor = findAnchor(event.target);
    if (anchor && isTikTokAppUrl(anchor.href)) {
      stopEvent(event);
      hidePromptFor(anchor);
      return;
    }

    var control = event.target && event.target.closest
      ? event.target.closest('button,[role="button"]') : null;
    if (control && CTA_TEXT.test(controlLabel(control))) {
      var dialog = control.closest &&
        control.closest('[role="dialog"],[aria-modal="true"],dialog,[class*="Modal"],[class*="modal"]');
      if (dialog || isOverlay(control.parentElement)) {
        stopEvent(event);
        hidePromptFor(control);
      }
    }
  }

  document.addEventListener('click', handleClick, true);
  document.addEventListener('auxclick', handleClick, true);

  document.addEventListener('submit', function (event) {
    var form = event.target;
    if (form && isTikTokAppUrl(form.action)) stopEvent(event);
  }, true);

  // Alguns CTAs usam window.open em vez de um link HTML.
  try {
    var nativeOpen = window.open;
    Object.defineProperty(window, 'open', {
      configurable: true,
      writable: true,
      value: function (url) {
        if (isTikTokAppUrl(url)) {
          state.blockedWindows++;
          return null;
        }
        return nativeOpen.apply(this, arguments);
      }
    });
  } catch (_) {}

  // Protege também chamadas programáticas a anchor.click().
  try {
    var nativeAnchorClick = HTMLAnchorElement.prototype.click;
    HTMLAnchorElement.prototype.click = function () {
      if (isTikTokAppUrl(this.href)) {
        state.blockedClicks++;
        hidePromptFor(this);
        return;
      }
      return nativeAnchorClick.apply(this, arguments);
    };
  } catch (_) {}

  function installStyle() {
    if (!document.documentElement ||
        document.getElementById('__nmTikTokWebGuardStyle')) return;
    var style = document.createElement('style');
    style.id = '__nmTikTokWebGuardStyle';
    style.textContent = [
      'a[data-nm-tiktok-app-link="1"]{display:none!important}',
      '[data-e2e*="open-app"],[data-e2e*="download-app"],',
      '[data-e2e*="app-download"],[data-e2e*="get-app"],',
      '[class*="ButtonGetAppText"],[class*="DownloadApp"],',
      '[class*="downloadApp"],[class*="OpenApp"],[class*="openApp"]',
      '{display:none!important;visibility:hidden!important;pointer-events:none!important}'
    ].join('');
    document.documentElement.appendChild(style);
  }

  function observe() {
    if (!document.documentElement) return false;
    installStyle();
    inspect(document.documentElement);
    var observer = new MutationObserver(function (records) {
      records.forEach(function (record) {
        if (record.type === 'attributes' && record.target) inspect(record.target);
        record.addedNodes.forEach(function (node) {
          if (node.nodeType === 1) inspect(node);
        });
      });
    });
    observer.observe(document.documentElement, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ['href', 'aria-label', 'title', 'data-e2e']
    });
    return true;
  }

  if (!observe()) {
    var rootObserver = new MutationObserver(function () {
      if (observe()) rootObserver.disconnect();
    });
    rootObserver.observe(document, { childList: true, subtree: true });
  }

  (function installForYouScrollGuard() {
    function isForYouPath() { return /^\/(?:foryou\/?)?$/.test(location.pathname); }
    if (window.__nmTikTokScrollGuard) return;

    var stats = {
      version: 1, installed: true,
      touchStarts: 0, touchMoves: 0, touchEnds: 0, touchCancels: 0,
      preventedMoves: 0, pointerMoves: 0, wheelEvents: 0, scrollEvents: 0,
      repairCount: 0, recoveryAttempts: 0, recoverySuccesses: 0,
      lastScrollAt: 0, lastTouchAt: 0, lastPreventedAt: 0,
      lastRepair: 'nenhum', lastRecovery: 'nenhum',
      lastTarget: [], lastOverlay: null, lastGesture: null, lastMoveDiagnostic: null
    };
    window.__nmTikTokScrollGuard = { snapshot: snapshot };

    var activeGesture = null;
    var lastTouchTarget = null;
    var scanQueued = false;
    var scanTimer = 0;

    function isRoot(el) {
      return el === document.documentElement || el === document.body ||
        el === document.scrollingElement;
    }
    function tagName(el) { return el && el.tagName ? el.tagName.toLowerCase() : ''; }

    function metrics(el) {
      if (!el || el.nodeType !== 1) return null;
      var cs;
      try { cs = getComputedStyle(el); } catch (_) { return null; }
      var rect;
      try { rect = el.getBoundingClientRect(); } catch (_) { rect = null; }
      return {
        el: el, tag: tagName(el), role: el.getAttribute('role') || '',
        e2e: (el.getAttribute('data-e2e') || '').slice(0, 48),
        overflowY: cs.overflowY, overflowX: cs.overflowX,
        touchAction: cs.touchAction, position: cs.position,
        overscrollBehaviorY: cs.overscrollBehaviorY,
        pointerEvents: cs.pointerEvents, transform: cs.transform,
        contain: cs.contain, scrollSnapType: cs.scrollSnapType,
        userSelect: cs.userSelect,
        clientHeight: el.clientHeight || 0, scrollHeight: el.scrollHeight || 0,
        scrollTop: el.scrollTop || 0,
        width: rect ? Math.round(rect.width) : 0,
        height: rect ? Math.round(rect.height) : 0,
        scrollable: (el.scrollHeight - el.clientHeight) > 80
      };
    }

    function isFeedNode(el) {
      if (!el) return false;
      var e2e = (el.getAttribute('data-e2e') || '').toLowerCase();
      var cls = typeof el.className === 'string' ? el.className.toLowerCase() : '';
      return e2e.indexOf('recommend') >= 0 || e2e.indexOf('feed') >= 0 ||
        cls.indexOf('divvideofeed') >= 0 || cls.indexOf('video-feed') >= 0;
    }

    function modalVisible() {
      var nodes = document.querySelectorAll('[role="dialog"],[aria-modal="true"],dialog');
      for (var i = 0; i < Math.min(nodes.length, 12); i++) {
        var r = nodes[i].getBoundingClientRect(), c = getComputedStyle(nodes[i]);
        if (r.width > 0 && r.height > 0 && c.display !== 'none' &&
            c.visibility !== 'hidden') return true;
      }
      return false;
    }

    function candidates() {
      var selectors = [
        '[data-e2e="recommend-list-item-container"]',
        '[data-e2e*="recommend"]', '[data-e2e*="feed"]',
        '[class*="DivVideoFeed"]', '[class*="video-feed"]', 'main'
      ];
      var found = [], seen = new Set();
      function add(el, fromTouchPath) {
        if (!el || seen.has(el) || el.nodeType !== 1) return;
        seen.add(el);
        var m = metrics(el);
        if (m && m.scrollable && m.height >= innerHeight * 0.35 &&
            (fromTouchPath || m.width >= innerWidth * 0.35)) found.push(m);
      }
      add(document.scrollingElement);
      add(document.documentElement);
      add(document.body);
      // O TikTok altera a estrutura do feed com frequência. Inclui os ancestrais
      // reais do toque, mesmo quando não usam data-e2e/class conhecidos.
      var pathNode = lastTouchTarget;
      for (var depth = 0; pathNode && pathNode !== document && depth < 12; depth++, pathNode = pathNode.parentElement) {
        add(pathNode, true);
      }
      selectors.forEach(function (selector) {
        try { document.querySelectorAll(selector).forEach(add); } catch (_) {}
      });
      found.sort(function (a, b) {
        function score(m) {
          return (isFeedNode(m.el) ? 1000000 : 0) +
            Math.min(500000, m.scrollHeight - m.clientHeight) +
            (m.height >= innerHeight * 0.8 ? 10000 : 0);
        }
        return score(b) - score(a);
      });
      return found;
    }

    function bestScroller(target) {
      var node = target || lastTouchTarget;
      // Prioriza um ancestral efetivamente rolável sob o dedo.
      for (var depth = 0; node && node !== document && depth < 12; depth++, node = node.parentElement) {
        var m = metrics(node);
        if (m && m.scrollable && m.height >= innerHeight * 0.35) return m;
      }
      var list = candidates();
      return list.length ? list[0] : null;
    }

    function repair() {
      if (!isForYouPath() || modalVisible()) return;
      var list = candidates(), changed = [];
      list.forEach(function (m) {
        if (!(isFeedNode(m.el) || isRoot(m.el))) return;
        if (m.overflowY === 'hidden' || m.overflowY === 'clip') {
          m.el.style.setProperty('overflow-y', 'auto', 'important');
          m.el.style.setProperty('-webkit-overflow-scrolling', 'touch', 'important');
          changed.push(m.tag + ':overflow-y');
        }
        if (m.touchAction === 'none' || m.touchAction === 'pan-x') {
          m.el.style.setProperty('touch-action', 'pan-y pinch-zoom', 'important');
          changed.push(m.tag + ':touch-action');
        }
      });
      if (changed.length) {
        stats.repairCount++;
        stats.lastRepair = changed.slice(0, 4).join(',');
      }
    }

    function scheduleScan() {
      if (scanQueued) return;
      scanQueued = true;
      requestAnimationFrame(function () { scanQueued = false; repair(); });
    }

    function describeTarget(target) {
      var result = [], node = target;
      for (var i = 0; node && node !== document && i < 6; i++, node = node.parentElement) {
        var m = metrics(node);
        if (m) result.push({
          tag: m.tag, role: m.role, overflowY: m.overflowY,
          touchAction: m.touchAction, position: m.position,
          scrollable: m.scrollable, height: m.height,
          clientHeight: m.clientHeight, scrollHeight: m.scrollHeight,
          scrollTop: Math.round(m.scrollTop), width: m.width,
          overflowX: m.overflowX, overscrollBehaviorY: m.overscrollBehaviorY,
          pointerEvents: m.pointerEvents, transform: m.transform,
          contain: m.contain, scrollSnapType: m.scrollSnapType,
          userSelect: m.userSelect
        });
      }
      return result;
    }

    function hitTestAt(x, y) {
      var el = document.elementFromPoint(x, y);
      if (!el) return null;
      var m = metrics(el);
      return m ? { tag: m.tag, role: m.role, e2e: m.e2e,
        position: m.position, pointerEvents: m.pointerEvents,
        overflowY: m.overflowY, touchAction: m.touchAction } : null;
    }

    function overlayAt(x, y, target) {
      var top = document.elementFromPoint(x, y);
      if (!top || top === target || (target.contains && target.contains(top))) return null;
      var m = metrics(top);
      if (!m || m.position !== 'fixed' ||
          innerWidth * innerHeight <= 0 ||
          (m.width * m.height) / (innerWidth * innerHeight) < 0.55) return null;
      return { tag: m.tag, role: m.role, width: m.width, height: m.height,
        pointerEvents: getComputedStyle(top).pointerEvents };
    }

    function isInteractive(target) {
      return !!(target && target.closest &&
        target.closest('a,button,input,textarea,select,[role="button"],[contenteditable="true"]'));
    }

    function tryRecovery(gesture) {
      if (!isForYouPath() || !gesture || !gesture.prevented || Math.abs(gesture.deltaY) < 85 ||
          isInteractive(gesture.target) || modalVisible()) return;
      var scroller = bestScroller(gesture.target);
      if (!scroller) {
        stats.lastRecovery = 'sem contêiner vertical com área rolável';
        return;
      }
      var el = scroller.el, before = el.scrollTop;
      var amount = Math.max(320, Math.round((el.clientHeight || innerHeight) * 0.78));
      var top = gesture.deltaY < 0 ? amount : -amount;
      stats.recoveryAttempts++;
      try { el.scrollBy({ top: top, behavior: 'smooth' }); }
      catch (_) {
        el.scrollTop = Math.max(0, Math.min(el.scrollHeight - el.clientHeight, before + top));
      }
      setTimeout(function () {
        if (Math.abs(el.scrollTop - before) > 12) {
          stats.recoverySuccesses++;
          stats.lastRecovery = 'scroll assistido no contêiner ' + scroller.tag;
        } else {
          stats.lastRecovery = 'tentativa sem deslocamento; contêiner não aceitou scroll';
        }
      }, 420);
    }

    document.addEventListener('touchstart', function (event) {
      if (!event.touches || !event.touches.length) return;
      var t = event.touches[0];
      stats.touchStarts++;
      stats.lastTouchAt = Date.now();
      lastTouchTarget = event.target;
      activeGesture = {
        target: event.target, startX: t.clientX, startY: t.clientY,
        lastY: t.clientY, deltaY: 0, prevented: false,
        scrollAtStart: stats.scrollEvents,
        preventedAtStart: stats.preventedMoves
      };
      stats.lastTarget = describeTarget(event.target);
      stats.lastOverlay = overlayAt(t.clientX, t.clientY, event.target);
    }, { capture: true, passive: true });

    document.addEventListener('touchmove', function (event) {
      stats.touchMoves++;
      if (activeGesture && event.touches && event.touches.length) {
        activeGesture.lastY = event.touches[0].clientY;
        activeGesture.deltaY = activeGesture.lastY - activeGesture.startY;
        var current = event;
        var touch = event.touches[0];
        var point = { x: touch.clientX, y: touch.clientY };
        var path = typeof event.composedPath === 'function' ? event.composedPath() : [];
        var pathSummary = [];
        for (var pi = 0; pi < Math.min(path.length, 10); pi++) {
          var pm = metrics(path[pi]);
          if (pm) pathSummary.push({ tag: pm.tag, role: pm.role,
            overflowY: pm.overflowY, touchAction: pm.touchAction,
            scrollable: pm.scrollable, clientHeight: pm.clientHeight,
            scrollHeight: pm.scrollHeight, scrollTop: Math.round(pm.scrollTop),
            overscrollBehaviorY: pm.overscrollBehaviorY,
            pointerEvents: pm.pointerEvents, transform: pm.transform,
            contain: pm.contain, scrollSnapType: pm.scrollSnapType });
        }
        var hit = hitTestAt(point.x, point.y);
        var cancelable = event.cancelable;
        setTimeout(function () {
          stats.lastMoveDiagnostic = {
            cancelable: cancelable, defaultPreventedAfterDispatch: current.defaultPrevented,
            deltaY: Math.round(activeGesture ? activeGesture.deltaY : 0),
            hitTest: hit, composedPath: pathSummary
          };
          if (current.defaultPrevented) {
            stats.preventedMoves++;
            stats.lastPreventedAt = Date.now();
            if (activeGesture) activeGesture.prevented = true;
          }
        }, 0);
      }
    }, { capture: true, passive: true });

    document.addEventListener('touchend', function () {
      stats.touchEnds++;
      var finished = activeGesture;
      activeGesture = null;
      if (!finished) return;
      stats.lastGesture = {
        deltaY: Math.round(finished.deltaY),
        prevented: finished.prevented,
        scrolledDuringGesture: stats.scrollEvents > finished.scrollAtStart
      };
      setTimeout(function () {
        if (stats.preventedMoves > finished.preventedAtStart) finished.prevented = true;
        if (stats.scrollEvents === finished.scrollAtStart) tryRecovery(finished);
      }, 300);
    }, { capture: true, passive: true });

    document.addEventListener('touchcancel', function () {
      stats.touchCancels++;
      activeGesture = null;
    }, { capture: true, passive: true });
    document.addEventListener('pointermove', function () {
      stats.pointerMoves++;
    }, { capture: true, passive: true });
    document.addEventListener('wheel', function () {
      stats.wheelEvents++;
    }, { capture: true, passive: true });
    document.addEventListener('scroll', function () {
      stats.scrollEvents++;
      stats.lastScrollAt = Date.now();
    }, { capture: true, passive: true });

    if (window.MutationObserver && document.documentElement) {
      var observer = new MutationObserver(scheduleScan);
      observer.observe(document.documentElement, {
        childList: true, subtree: true, attributes: true,
        attributeFilter: ['style', 'class', 'data-e2e']
      });
    }

    function snapshot() {
      var list = candidates();
      return {
        installed: stats.installed, version: stats.version, pageKind: isForYouPath() ? 'tiktok-foryou' : 'other-tiktok-page',
        viewport: { width: innerWidth, height: innerHeight },
        input: {
          touchStarts: stats.touchStarts, touchMoves: stats.touchMoves,
          touchEnds: stats.touchEnds, touchCancels: stats.touchCancels,
          preventedMoves: stats.preventedMoves, pointerMoves: stats.pointerMoves,
          wheelEvents: stats.wheelEvents
        },
        scrolling: {
          scrollEvents: stats.scrollEvents,
          lastScrollAgoMs: stats.lastScrollAt ? Date.now() - stats.lastScrollAt : null,
          candidates: list.slice(0, 5).map(function (m) {
            return {
              tag: m.tag, role: m.role, e2e: m.e2e,
              overflowY: m.overflowY, touchAction: m.touchAction,
              clientHeight: m.clientHeight, scrollHeight: m.scrollHeight,
              scrollTop: Math.round(m.scrollTop), height: m.height
            };
          })
        },
        repair: { count: stats.repairCount, last: stats.lastRepair },
        fallback: {
          attempts: stats.recoveryAttempts, successes: stats.recoverySuccesses,
          last: stats.lastRecovery
        },
        lastGesture: stats.lastGesture, lastTarget: stats.lastTarget,
        lastMoveDiagnostic: stats.lastMoveDiagnostic,
        fixedOverlayAtTouch: stats.lastOverlay,
        privacy: 'sem URLs, texto da página, cookies, tokens ou conteúdo de vídeo'
      };
    }

    scheduleScan();
    scanTimer = window.setInterval(scheduleScan, 2200);
    window.addEventListener('pagehide', function () {
      if (scanTimer) clearInterval(scanTimer);
    }, { once: true });
  })();
})();