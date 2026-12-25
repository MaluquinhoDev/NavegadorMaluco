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
})();