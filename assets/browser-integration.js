(function () {
    'use strict';

    var documentRef = document;
    var hostName = String(location.hostname || '').toLowerCase();
    var pathName = String(location.pathname || '');

    function appendEarly(node) {
        var parent = documentRef.documentElement || documentRef.head || documentRef.body;
        if (parent) {
            parent.appendChild(node);
            return true;
        }
        return false;
    }

    /* A committed WPE frame can still be the compositor's uninitialised black
     * surface.  Paint Timing is absent on some QNX pages, so publish a second
     * readiness signal after page-owned visual content survives two rAFs.
     * Keep the root canvas white for the document lifetime; only the temporary
     * body override is relaxed.  Transparent/unpainted tiles therefore remain
     * white even when a page never dispatches load. */
    (function installProgressiveWhiteBootstrap() {
        if (documentRef.getElementById('__bb10_progressive_white'))
            return;
        var style = documentRef.createElement('style');
        style.id = '__bb10_progressive_white';
        style.textContent =
            'html{background-color:#fff!important;}' +
            'body{background-color:#fff!important;}';
        if (!appendEarly(style)) {
            setTimeout(function () { appendEarly(style); }, 0);
        }
        var state = {
            version: 2,
            ready: false,
            reason: 'waiting',
            readyAtMs: 0
        };
        var observer = null;
        var checkQueued = false;
        var started = Date.now();
        window.__bb10ProgressiveWhite = state;

        function pageOwnedVisualContent() {
            var body = documentRef.body;
            if (!body)
                return false;
            for (var childIndex = 0; childIndex < body.childNodes.length; childIndex++) {
                var child = body.childNodes[childIndex];
                if (child && child.nodeType === 3 &&
                        String(child.nodeValue || '').replace(/\s+/g, ' ').trim())
                    return true;
            }
            var nodes = body.querySelectorAll('*');
            for (var i = 0; i < nodes.length && i < 128; i++) {
                var node = nodes[i];
                var id = String(node.id || '');
                var tag = String(node.tagName || '').toLowerCase();
                if (id.indexOf('__bb10_') === 0 ||
                        /^(script|style|link|meta|noscript|template)$/.test(tag))
                    continue;
                var rect;
                var computed;
                try {
                    rect = node.getBoundingClientRect();
                    computed = getComputedStyle(node);
                } catch (ignore) {
                    continue;
                }
                if (!rect || rect.width < 2 || rect.height < 2 ||
                        computed.display === 'none' ||
                        computed.visibility === 'hidden' ||
                        Number(computed.opacity || 1) <= 0)
                    continue;
                if (/^(img|svg|canvas|input|button|select|textarea|iframe)$/.test(tag) ||
                        String(node.innerText || '').replace(/\s+/g, ' ').trim() ||
                        (computed.backgroundImage && computed.backgroundImage !== 'none') ||
                        (computed.backgroundColor &&
                         computed.backgroundColor !== 'transparent' &&
                         computed.backgroundColor !== 'rgba(0, 0, 0, 0)'))
                    return true;
            }
            return false;
        }

        function finishReady(reason) {
            if (state.ready)
                return;
            state.ready = true;
            state.reason = reason;
            state.readyAtMs = Date.now() - started;
            /* The persistent root white is the fallback behind transparent
             * page backgrounds and unpainted compositor tiles. */
            style.textContent = 'html{background-color:#fff!important;}';
            if (observer) {
                try { observer.disconnect(); } catch (ignore) {}
                observer = null;
            }
        }

        function markReady(reason) {
            if (state.ready || state.reason === 'paint-pending')
                return;
            state.reason = 'paint-pending';
            if (window.requestAnimationFrame) {
                requestAnimationFrame(function () {
                    requestAnimationFrame(function () { finishReady(reason); });
                });
                /* QNX Screen can suspend rAF while the WPE child window is
                 * hidden behind the native white loading surface.  Waiting
                 * exclusively for two rAF callbacks therefore deadlocks the
                 * visibility gate: the child needs to be visible for rAF,
                 * while visibility waits for rAF.  A normal document timer
                 * still runs in that state.  Give the page two frame periods
                 * first, then publish readiness from the timer if rAF did not
                 * run.  The document-start white root is already installed,
                 * so exposing the child at this point cannot reveal the old
                 * uninitialised black canvas. */
                setTimeout(function () {
                    finishReady(reason + '-hidden-timer');
                }, 100);
            } else {
                setTimeout(function () { finishReady(reason); }, 66);
            }
        }

        function queueVisualCheck() {
            if (state.ready || checkQueued)
                return;
            checkQueued = true;
            setTimeout(function () {
                checkQueued = false;
                if (pageOwnedVisualContent())
                    markReady('visual-content');
            }, 24);
        }

        if (window.MutationObserver && documentRef.documentElement) {
            observer = new MutationObserver(queueVisualCheck);
            observer.observe(documentRef.documentElement,
                { childList: true, subtree: true, attributes: true });
        }
        if (documentRef.readyState !== 'loading')
            markReady('dom-ready');
        else
            documentRef.addEventListener('DOMContentLoaded', function () {
                markReady('dom-ready');
            }, false);
        window.addEventListener('load', function () { markReady('load'); }, false);
        queueVisualCheck();
        /* Never remove the root-white fallback.  This bound only releases the
         * temporary body override if a broken page creates no detectable
         * content and never reaches DOMContentLoaded. */
        setTimeout(function () { markReady('20s-white-fallback'); }, 20000);
    }());

    /* This is deliberately inside the already-visible Site View. Both the
     * second WPE Screen window and native post-load overlay accepted input but
     * failed to present their color buffers on this backend. A shadow root
     * isolates page CSS while keeping input and pixels on one WPE surface. */
    function installAddressBar() {
        if (window.top !== window || window.__bb10AddressBarInstalling)
            return;
        window.__bb10AddressBarInstalling = 1;

        function start() {
            /* The address strip is a fixed child of documentElement, so it
             * does not need a body. Some large sites keep the parser in
             * readyState=loading without creating body for many seconds; the
             * old body guard left the physical top edge with nothing to open. */
            if (!documentRef.documentElement)
                return false;
            if (documentRef.getElementById('__bb10_browser_chrome'))
                return true;

            var host = documentRef.createElement('div');
            host.id = '__bb10_browser_chrome';
            host.setAttribute('role', 'navigation');
            host.setAttribute('aria-label', 'Browser address bar');
            host.style.cssText =
                'all:initial!important;position:fixed!important;left:0!important;' +
                'top:0!important;width:100vw!important;height:30px!important;' +
                'z-index:2147483647!important;display:block!important;' +
                'overflow:visible!important;background:transparent!important;' +
                'pointer-events:auto!important;contain:layout style!important;';

            var root = host.attachShadow ? host.attachShadow({ mode: 'open' }) : host;
            root.innerHTML =
                '<style>' +
                ':host{all:initial}' +
                '*{box-sizing:border-box;font-family:-apple-system,"Malgun Gothic",Arial,sans-serif}' +
                '#bar{position:relative;width:100%;height:0;color:#eef6ff;background:transparent}' +
                '#trigger{position:absolute;left:0;top:0;width:100%;height:30px;' +
                'display:block;background:transparent;touch-action:none}' +
                '#summary{height:24px;line-height:23px;padding:0 9px;display:none;white-space:nowrap;' +
                'overflow:hidden;text-overflow:ellipsis;font-size:12px;cursor:pointer;user-select:none}' +
                '#summary:before{content:"BB10  ";color:#35c4ff;font-weight:bold}' +
                '#panel{height:48px;display:none;align-items:center;gap:3px;padding:5px 4px}' +
                '#bar.summary,#bar.expanded{background:rgba(14,23,34,.96);' +
                'border-bottom:1px solid rgba(52,183,255,.75);box-shadow:0 1px 3px rgba(0,0,0,.35)}' +
                '#bar.summary{height:24px}#bar.summary #trigger{display:none}' +
                '#bar.summary #summary{display:block}' +
                '#bar.expanded{height:48px}#bar.expanded #trigger,#bar.expanded #summary{display:none}' +
                '#bar.expanded #panel{display:flex}' +
                '#loadTrack{position:fixed;left:0;top:0;width:100%;height:2px;display:none;' +
                'overflow:visible;pointer-events:none;background:rgba(22,38,54,.28);z-index:3}' +
                '#loadFill{height:2px;width:0;background:#26bfff;box-shadow:0 0 3px rgba(38,191,255,.8);' +
                '-webkit-transition:width 180ms linear;transition:width 180ms linear}' +
                '#loadDot{position:absolute;left:0;top:1px;width:32px;height:32px;' +
                'border:2px solid #7e8991;border-radius:50%;background:rgba(255,255,255,.88);' +
                'box-shadow:0 0 4px rgba(255,255,255,.55);pointer-events:none;' +
                'transform:translate(-50%,-50%);-webkit-transform:translate(-50%,-50%);' +
                '-webkit-transition:left 180ms linear;transition:left 180ms linear}' +
                '#bar.summary #loadTrack{top:24px}#bar.expanded #loadTrack{top:48px}' +
                'button{height:36px;min-width:34px;padding:0 7px;border:1px solid #46566a;' +
                'border-radius:5px;color:#fff;background:#243246;font-size:15px;line-height:34px;' +
                'touch-action:manipulation}' +
                'button:active{background:#126fa4}' +
                'form{display:flex;flex:1;min-width:0;gap:3px;margin:0}' +
                'input{height:36px;min-width:0;flex:1;border:1px solid #6c8199;border-radius:5px;' +
                'padding:0 8px;background:#fff;color:#111;font-size:14px;outline:none}' +
                'input:focus{border-color:#20aee9;box-shadow:0 0 0 1px #20aee9}' +
                '#go{background:#087caf;border-color:#20aee9;font-weight:bold}' +
                '</style>' +
                '<div id="bar" class="hidden">' +
                '<div id="trigger" aria-label="주소줄 표시"></div>' +
                '<div id="summary" title="주소창 열기"></div>' +
                '<div id="panel">' +
                '<button id="back" type="button" aria-label="뒤로">&#x2039;</button>' +
                '<button id="forward" type="button" aria-label="앞으로">&#x203A;</button>' +
                '<button id="reload" type="button" aria-label="새로고침">&#x21BB;</button>' +
                '<form id="form"><input id="url" type="url" inputmode="url" ' +
                'autocomplete="url" autocapitalize="off" spellcheck="false" ' +
                'aria-label="웹 주소"><button id="go" type="submit">Go</button></form>' +
                '</div><div id="loadTrack" aria-hidden="true"><div id="loadFill"></div>' +
                '<div id="loadDot"></div></div></div>';

            var spacer = documentRef.createElement('div');
            spacer.id = '__bb10_browser_chrome_spacer';
            spacer.setAttribute('aria-hidden', 'true');
            spacer.style.cssText =
                'all:initial!important;display:none!important;width:100%!important;' +
                'height:0!important;min-height:0!important;flex:none!important;' +
                'pointer-events:none!important;visibility:hidden!important;';
            documentRef.documentElement.appendChild(host);
            var bar = root.querySelector('#bar');
            var trigger = root.querySelector('#trigger');
            var summary = root.querySelector('#summary');
            var input = root.querySelector('#url');
            var form = root.querySelector('#form');
            var go = root.querySelector('#go');
            var loadTrack = root.querySelector('#loadTrack');
            var loadFill = root.querySelector('#loadFill');
            var loadDot = root.querySelector('#loadDot');
            var chromeState = 'hidden';
            var topEdgeHeight = 30;
            var stateChangedMs = 0;
            var loadProgress = 0;
            var loadTimer = 0;
            var loadHideTimer = 0;
            var navigationPending = false;

            function ensureSpacer() {
                var body;
                if (spacer.parentNode)
                    return true;
                body = documentRef.body;
                if (!body)
                    return false;
                body.insertBefore(spacer, body.firstChild);
                return true;
            }
            function syncSpacerState() {
                if (!ensureSpacer())
                    return;
                if (chromeState === 'expanded') {
                    spacer.style.setProperty('display', 'block', 'important');
                    spacer.style.setProperty('height', '48px', 'important');
                    spacer.style.setProperty('min-height', '48px', 'important');
                } else if (chromeState === 'summary') {
                    spacer.style.setProperty('display', 'block', 'important');
                    spacer.style.setProperty('height', '24px', 'important');
                    spacer.style.setProperty('min-height', '24px', 'important');
                } else {
                    spacer.style.setProperty('display', 'none', 'important');
                    spacer.style.setProperty('height', '0', 'important');
                    spacer.style.setProperty('min-height', '0', 'important');
                }
            }

            function clearLoadTimer() {
                if (loadTimer) {
                    clearInterval(loadTimer);
                    loadTimer = 0;
                }
                if (loadHideTimer) {
                    clearTimeout(loadHideTimer);
                    loadHideTimer = 0;
                }
            }
            function paintLoadProgress() {
                if (!loadTrack || !loadFill || !loadDot)
                    return;
                loadTrack.style.setProperty('display', 'block', 'important');
                loadFill.style.setProperty('width', loadProgress + '%', 'important');
                loadDot.style.setProperty('left', loadProgress + '%', 'important');
            }
            function startLoadProgress(seed) {
                clearLoadTimer();
                loadProgress = Math.max(3, Math.min(92, Number(seed) || 5));
                paintLoadProgress();
                /* Indeterminate growth is local to the document and runs only
                 * during navigation. It avoids continuous native/WebProcess
                 * IPC while still making a slow response visibly alive. */
                loadTimer = setInterval(function () {
                    if (loadProgress >= 92) {
                        clearInterval(loadTimer);
                        loadTimer = 0;
                        return;
                    }
                    loadProgress = Math.min(92, loadProgress +
                        Math.max(1, Math.round((92 - loadProgress) / 10)));
                    paintLoadProgress();
                }, 400);
            }
            function finishLoadProgress() {
                clearLoadTimer();
                loadProgress = 100;
                paintLoadProgress();
                loadHideTimer = setTimeout(function () {
                    if (loadTrack)
                        loadTrack.style.setProperty('display', 'none', 'important');
                    loadHideTimer = 0;
                }, 240);
            }
            function setLoadProgress(percent, active) {
                var value = Number(percent);
                if (!active || value >= 100) {
                    finishLoadProgress();
                    return;
                }
                startLoadProgress(isFinite(value) ? value : 5);
            }

            function currentAddress() {
                return String(location.href || '');
            }
            function update() {
                var value = currentAddress();
                summary.textContent = value;
                /* document.activeElement is the shadow host while a
                 * shadow child owns focus. Prefer the root-local value so a
                 * pageshow/hash event cannot overwrite an address being
                 * edited on engines that expose ShadowRoot.activeElement. */
                var focused = root.activeElement || documentRef.activeElement;
                if (focused !== input)
                    input.value = value;
            }
            function setState(next) {
                if (next !== 'summary' && next !== 'expanded')
                    next = 'hidden';
                chromeState = next;
                stateChangedMs = Date.now();
                bar.className = next;
                if (next === 'expanded') {
                    host.style.height = '48px';
                } else if (next === 'summary') {
                    host.style.height = '24px';
                } else {
                    host.style.height = topEdgeHeight + 'px';
                    try { input.blur(); } catch (ignore) {}
                }
                syncSpacerState();
                window.__bb10AddressBarState = next;
            }
            function syncTopEdgeHeight() {
                var viewportWidth = Number(window.innerWidth ||
                    documentRef.documentElement.clientWidth || 720);
                /* Page zoom changes CSS pixels but Screen input remains
                 * physical. Convert the requested 30px Q20 strip. */
                topEdgeHeight = Math.max(12, Math.min(30,
                    Math.round(30 * viewportWidth / 720)));
                trigger.style.height = topEdgeHeight + 'px';
                if (chromeState === 'hidden')
                    host.style.height = topEdgeHeight + 'px';
            }
            function showSummary() {
                update();
                setState('summary');
            }
            function expand() {
                update();
                setState('expanded');
                setTimeout(function () {
                    try { input.focus(); input.select(); } catch (ignore) {}
                }, 0);
            }
            function normalize(value) {
                var text = String(value || '').replace(/^\s+|\s+$/g, '');
                if (!text)
                    return '';
                if (/^https?:\/\//i.test(text))
                    return text;
                if (/^\/\//.test(text))
                    return 'https:' + text;
                if (/^[a-z][a-z0-9+.-]*:/i.test(text))
                    return '';
                if (/\s/.test(text) || text.indexOf('.') < 0)
                    return 'https://www.google.com/search?gbv=1&hl=ko&q=' +
                        encodeURIComponent(text);
                return 'https://' + text;
            }
            function navigate() {
                var target = normalize(input.value);
                if (!target || navigationPending)
                    return;
                navigationPending = true;
                input.value = target;
                summary.textContent = '이동 중  ' + target;
                go.textContent = '이동 중';
                try { input.blur(); } catch (ignore) {}
                startLoadProgress(5);
                /* Leave the normalized destination visible briefly so Enter
                 * has immediate visual acknowledgement, then release the
                 * full 720px page before starting the navigation. */
                setTimeout(function () {
                    setState('hidden');
                    location.assign(target);
                }, 90);
                setTimeout(function () {
                    navigationPending = false;
                    go.textContent = 'Go';
                }, 3000);
            }
            function bindFastTap(node, handler) {
                var startX = 0;
                var startY = 0;
                var moved = false;
                var lastTouchMs = 0;
                node.addEventListener('touchstart', function (event) {
                    var touch = event.touches && event.touches[0];
                    if (!touch)
                        return;
                    startX = touch.clientX;
                    startY = touch.clientY;
                    moved = false;
                    event.stopPropagation();
                }, true);
                node.addEventListener('touchmove', function (event) {
                    var touch = event.touches && event.touches[0];
                    if (touch && (Math.abs(touch.clientX - startX) > 8 ||
                            Math.abs(touch.clientY - startY) > 8))
                        moved = true;
                    event.stopPropagation();
                }, true);
                node.addEventListener('touchend', function (event) {
                    event.stopPropagation();
                    if (moved)
                        return;
                    event.preventDefault();
                    lastTouchMs = Date.now();
                    handler(event);
                }, true);
                node.addEventListener('click', function (event) {
                    event.preventDefault();
                    event.stopPropagation();
                    if (Date.now() - lastTouchMs < 650)
                        return;
                    handler(event);
                }, false);
            }

            /* Capture the first contact at document level. This works even
             * when a site installs a full-screen hit target above its body,
             * and opens the summary before a pan recognizer can steal end. */
            function openFromTopEdge(event) {
                var point;
                var clientY;
                if (chromeState !== 'hidden')
                    return;
                point = event.touches && event.touches[0] ?
                    event.touches[0] : event;
                clientY = Number(point && point.clientY);
                if (!isFinite(clientY) || clientY < 0 ||
                        clientY > topEdgeHeight)
                    return;
                event.preventDefault();
                if (event.stopImmediatePropagation)
                    event.stopImmediatePropagation();
                else
                    event.stopPropagation();
                showSummary();
            }
            documentRef.addEventListener('touchstart', openFromTopEdge, true);
            documentRef.addEventListener('mousedown', openFromTopEdge, true);
            window.addEventListener('resize', syncTopEdgeHeight, false);
            documentRef.addEventListener('DOMContentLoaded', syncSpacerState, false);
            bindFastTap(summary, expand);
            bindFastTap(root.querySelector('#back'), function () {
                startLoadProgress(5); setState('hidden'); history.back();
            });
            bindFastTap(root.querySelector('#forward'), function () {
                startLoadProgress(5); setState('hidden'); history.forward();
            });
            bindFastTap(root.querySelector('#reload'), function () {
                startLoadProgress(5); setState('hidden'); location.reload();
            });
            bindFastTap(root.querySelector('#go'), navigate);
            form.addEventListener('submit', function (event) {
                event.preventDefault(); event.stopPropagation(); navigate();
            }, false);
            input.addEventListener('keydown', function (event) {
                if (event.key === 'Escape') {
                    event.preventDefault(); setState('hidden');
                } else if (event.key === 'Enter' || event.keyCode === 13) {
                    event.preventDefault(); event.stopPropagation(); navigate();
                }
            }, false);
            window.addEventListener('pageshow', function () {
                update();
                if (documentRef.readyState === 'complete')
                    finishLoadProgress();
            }, false);
            window.addEventListener('popstate', update, false);
            window.addEventListener('hashchange', update, false);
            window.addEventListener('beforeunload', function () {
                startLoadProgress(5);
            }, false);
            documentRef.addEventListener('readystatechange', function () {
                if (documentRef.readyState === 'interactive') {
                    if (loadProgress < 70)
                        startLoadProgress(70);
                } else if (documentRef.readyState === 'complete') {
                    finishLoadProgress();
                }
            }, false);
            window.addEventListener('load', finishLoadProgress, false);
            window.addEventListener('scroll', function () {
                var focused = root.activeElement || documentRef.activeElement;
                if (chromeState === 'summary' && Date.now() - stateChangedMs > 250)
                    setState('hidden');
                else if (chromeState === 'expanded' && focused !== input &&
                        Date.now() - stateChangedMs > 250)
                    setState('hidden');
            }, false);
            update();
            syncTopEdgeHeight();
            setState('hidden');
            window.__bb10BrowserChrome = {
                setLoadProgress: setLoadProgress,
                getState: function () { return chromeState; },
                showSummary: showSummary,
                expand: expand,
                hide: function () { setState('hidden'); }
            };
            window.__bb10AddressBar = 1;
            if (window.__bb10PendingAddressBarOpen) {
                window.__bb10PendingAddressBarOpen = false;
                showSummary();
            }
            if (documentRef.readyState === 'complete')
                finishLoadProgress();
            else
                startLoadProgress(documentRef.readyState === 'interactive' ? 70 : 5);
            return true;
        }

        if (!start()) {
            documentRef.addEventListener('DOMContentLoaded', start, false);
            setTimeout(start, 0);
        }
    }

    /* A separate privileged-style local Chrome View owns browser controls
     * when the native shell successfully creates it. Keep this document
     * implementation as the automatic fallback for single-view devices. */
    if (!window.__bb10ExternalChromeView) {
        installAddressBar();
    }

    /* Telegram Web K scrolls chat lists and conversations inside nested,
     * virtualized overflow elements. A document-root thumb is misleading in
     * this layout, and the former event-target overlay added work to every
     * touchmove. Keep both the site scrollbar and the retired custom overlay
     * hidden; the native shell separately clears stale compositor metrics
     * when entering this host. */
    (function installInternalScrollAppPolicy() {
        if (window.top !== window || hostName !== 'web.telegram.org')
            return;
        var retired = documentRef.getElementById(
            '__bb10_telegram_scroll_indicator');
        if (retired && retired.parentNode)
            retired.parentNode.removeChild(retired);
        if (documentRef.getElementById('__bb10_internal_scroll_app'))
            return;
        var style = documentRef.createElement('style');
        style.id = '__bb10_internal_scroll_app';
        style.textContent =
            '*::-webkit-scrollbar{width:0!important;height:0!important;' +
            'display:none!important;background:transparent!important;}';
        if (!appendEarly(style))
            setTimeout(function () { appendEarly(style); }, 0);
        window.__bb10InternalScrollAppPolicy = {
            version: 1,
            chrome: 'overlay',
            scrollbar: 'hidden'
        };
    })();

    function isSlackHost(value) {
        return value === 'slack.com' || /(^|\.)slack\.com$/.test(value);
    }
    function captchaProviderKind() {
        var lowerPath = pathName.toLowerCase();
        if (((/(^|\.)google\.[a-z.]+$/.test(hostName) ||
                /(^|\.)recaptcha\.net$/.test(hostName)) &&
                lowerPath.indexOf('/recaptcha/') >= 0))
            return 'recaptcha';
        if (/(^|\.)(hcaptcha\.com|hcaptcha\.net)$/.test(hostName))
            return 'hcaptcha';
        if (hostName === 'challenges.cloudflare.com' ||
                (/(^|\.)cloudflare\.com$/.test(hostName) &&
                 /(?:turnstile|challenge)/.test(lowerPath)))
            return 'turnstile';
        if (/(^|\.)(arkoselabs\.com|funcaptcha\.com)$/.test(hostName))
            return 'arkose';
        if (/(?:captcha|challenge)/.test(lowerPath)) {
            try {
                if (isSlackHost(new URL(documentRef.referrer).hostname.toLowerCase()))
                    return 'generic';
            } catch (ignore) {}
        }
        return '';
    }
    function captchaResponseSelector() {
        return 'textarea[name="g-recaptcha-response"],input[name="g-recaptcha-response"],' +
            'textarea[name="h-captcha-response"],input[name="h-captcha-response"],' +
            'textarea[name="cf-turnstile-response"],input[name="cf-turnstile-response"],' +
            'textarea[name="fc-token"],input[name="fc-token"]';
    }
    function slackCaptchaProbeEnabled() {
        return window.__bb10SlackCaptchaProbeEnabled === true;
    }

    /* Slack is a pointer-heavy application. manipulation removes the legacy
     * synthetic-click wait without changing pan or pinch behaviour. */
    function installSlackInteractionPolicy() {
        if (window.top !== window || !isSlackHost(hostName) ||
                documentRef.getElementById('__bb10_slack_touch'))
            return;
        var style = documentRef.createElement('style');
        style.id = '__bb10_slack_touch';
        style.textContent =
            'a,button,input,select,textarea,[role="button"],[role="link"]{' +
            'touch-action:manipulation!important;}';
        if (!appendEarly(style))
            setTimeout(function () { appendEarly(style); }, 0);
    }

    installSlackInteractionPolicy();

    /* CAPTCHA instrumentation is observation-only. It never reads response
     * contents, form values, request bodies, email addresses or tokens; only
     * presence/count/timing and sanitized origin+path resource names leave JS. */
    function installSlackTopProbe() {
        if (!slackCaptchaProbeEnabled() || window.top !== window ||
                !isSlackHost(hostName) ||
                window.__bb10SlackCaptchaProbe)
            return;
        var probe = {
            version: 8,
            startedMs: Date.now(),
            samples: 0,
            captchaFrames: 0,
            captchaMessages: 0,
            frameOrigins: [],
            frameEvents: [],
            responsePresent: false,
            responseLength: 0,
            alertFlags: [],
            errors: [],
            resources: [],
            consoleMessages: [],
            failedElements: [],
            slowResources: [],
            scripts: [],
            performanceMarks: [],
            boot: {},
            compatibility: {},
            lastStage: 'installed'
        };
        var seenResources = {};
        window.__bb10SlackCaptchaProbe = probe;

        function boundedPush(list, value, limit) {
            list.push(value);
            while (list.length > limit)
                list.shift();
        }
        function safeResourceName(value) {
            try {
                var parsed = new URL(String(value || ''), location.href);
                return parsed.origin + parsed.pathname;
            } catch (ignore) {
                return String(value || '').split('?')[0].slice(0, 180);
            }
        }
        function safeDetail(value) {
            return String(value == null ? '' : value)
                .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/ig,
                    '[email]')
                .replace(/(https?:\/\/[^\s?#]+)[?#][^\s]*/ig, '$1')
                .replace(/\b(?:token|code|secret|password|authorization)\s*[:=]\s*[^\s,;]+/ig,
                    '$1=[redacted]')
                .replace(/\s+/g, ' ')
                .slice(0, 240);
        }
        function relevantResource(name) {
            return /(?:captcha|recaptcha|hcaptcha|turnstile|arkose|funcaptcha|challenge|signin|auth|check|verify)/i.test(name);
        }
        function captureConsole() {
            if (!window.console || window.console.__bb10SlackBootstrapCapture)
                return;
            try {
                Object.defineProperty(window.console,
                    '__bb10SlackBootstrapCapture', {
                        configurable: true,
                        value: true
                    });
            } catch (ignore) {
                window.console.__bb10SlackBootstrapCapture = true;
            }
            ['error', 'warn'].forEach(function (kind) {
                var original = window.console[kind];
                if (typeof original !== 'function')
                    return;
                window.console[kind] = function () {
                    var parts = [];
                    for (var index = 0;
                            index < arguments.length && index < 4; index++) {
                        var value = arguments[index];
                        try {
                            if (value && typeof value === 'object') {
                                parts.push(String(value.name || '') + ':' +
                                    String(value.message || value));
                            } else {
                                parts.push(String(value));
                            }
                        } catch (ignore) {
                            parts.push('[unprintable]');
                        }
                    }
                    boundedPush(probe.consoleMessages, {
                        kind: kind,
                        detail: safeDetail(parts.join(' | ')),
                        atMs: Date.now() - probe.startedMs
                    }, 24);
                    try {
                        return original.apply(window.console, arguments);
                    } catch (ignore) {
                        return undefined;
                    }
                };
            });
        }
        captureConsole();
        function classifyAlerts() {
            var flags = {};
            try {
                var nodes = documentRef.querySelectorAll(
                    '[role="alert"],[aria-live="assertive"],.c-alert,.p-get_started__error'
                );
                for (var i = 0; i < nodes.length && i < 24; i++) {
                    var text = String(nodes[i].textContent || '').toLowerCase();
                    if (/captcha|robot|verification|challenge|캡차|로봇|인증/.test(text))
                        flags.captcha = 1;
                    if (/browser.*(?:unsupported|not supported)|upgrade.*browser|브라우저.*(?:지원|업그레이드)/.test(text))
                        flags.unsupportedBrowser = 1;
                    if (/network|connection|offline|timed out|네트워크|연결/.test(text))
                        flags.network = 1;
                    if (/error|failed|wrong|problem|unable|오류|실패|문제/.test(text))
                        flags.genericError = 1;
                }
            } catch (ignore) {}
            probe.alertFlags = Object.keys(flags).slice(0, 8);
        }
        function sampleBootstrap() {
            var bodyText = '';
            try {
                bodyText = String(documentRef.body &&
                    (documentRef.body.innerText ||
                    documentRef.body.textContent) || '');
            } catch (ignore) {}
            var loadFailure = /Slack (?:couldn.t|could not) load|Slack에서 로드하지 못했습니다/i
                .test(bodyText);
            var root = documentRef.documentElement;
            probe.boot = {
                readyState: documentRef.readyState,
                title: String(documentRef.title || '').slice(0, 100),
                bodyChildren: documentRef.body ?
                    documentRef.body.children.length : -1,
                bodyTextLength: bodyText.length,
                loadFailure: loadFailure,
                cdn: safeResourceName(root &&
                    root.getAttribute('data-cdn') || ''),
                versionTs: String(root &&
                    root.getAttribute('data-version-ts') || '').slice(0, 32),
                buildNumber: String(root &&
                    root.getAttribute('data-build-number') || '').slice(0, 32),
                appContext: String(root &&
                    root.getAttribute('data-app-context') || '').slice(0, 48)
            };
            if (loadFailure)
                probe.lastStage = 'slack-load-failure';

            try {
                var scripts = documentRef.scripts || [];
                var scriptPaths = [];
                for (var scriptIndex = 0;
                        scriptIndex < scripts.length && scriptIndex < 24;
                        scriptIndex++) {
                    if (scripts[scriptIndex].src)
                        scriptPaths.push(safeResourceName(
                            scripts[scriptIndex].src).slice(0, 180));
                }
                probe.scripts = scriptPaths;
            } catch (ignore) {}

            try {
                var entries = performance.getEntriesByType('resource');
                var slow = [];
                for (var entryIndex = 0;
                        entryIndex < entries.length; entryIndex++) {
                    var entry = entries[entryIndex];
                    var duration = Math.max(0,
                        Math.round(entry.duration || 0));
                    var resourceName = safeResourceName(entry.name);
                    if (duration < 1000 &&
                            !/(?:gantry|boot|client|slack-edge)/i.test(
                                resourceName))
                        continue;
                    slow.push({
                        name: resourceName.slice(0, 180),
                        initiator: String(entry.initiatorType || '')
                            .slice(0, 24),
                        startMs: Math.max(0,
                            Math.round(entry.startTime || 0)),
                        durationMs: duration,
                        transferBytes: Math.max(0,
                            Math.round(entry.transferSize || 0))
                    });
                }
                slow.sort(function (left, right) {
                    return right.durationMs - left.durationMs;
                });
                probe.slowResources = slow.slice(0, 24);
            } catch (ignore) {}

            try {
                var marks = performance.getEntriesByType('mark')
                    .concat(performance.getEntriesByType('measure'));
                var summaries = [];
                for (var markIndex = 0;
                        markIndex < marks.length && markIndex < 80;
                        markIndex++) {
                    var mark = marks[markIndex];
                    if (!/(?:boot|gantry|fatal|error|client|load)/i.test(
                            String(mark.name || '')))
                        continue;
                    summaries.push({
                        name: safeDetail(mark.name).slice(0, 100),
                        type: String(mark.entryType || '').slice(0, 16),
                        startMs: Math.max(0,
                            Math.round(mark.startTime || 0)),
                        durationMs: Math.max(0,
                            Math.round(mark.duration || 0))
                    });
                }
                probe.performanceMarks = summaries.slice(-24);
            } catch (ignore) {}
        }
        function sample() {
            probe.samples++;
            probe.compatibility = {
                cookieEnabled: !!navigator.cookieEnabled,
                secureContext: !!window.isSecureContext,
                worker: typeof Worker === 'function',
                webAssembly: typeof WebAssembly === 'object',
                indexedDB: typeof indexedDB === 'object',
                crypto: !!window.crypto,
                subtleCrypto: !!(window.crypto && window.crypto.subtle)
            };
            try {
                var frames = documentRef.querySelectorAll('iframe');
                var frameCount = 0;
                for (var frameIndex = 0; frameIndex < frames.length; frameIndex++) {
                    var signature = String(frames[frameIndex].src || '') + ' ' +
                        String(frames[frameIndex].name || '') + ' ' +
                        String(frames[frameIndex].title || '');
                    if (/(?:captcha|recaptcha|hcaptcha|turnstile|arkose|funcaptcha|challenge)/i.test(signature))
                        frameCount++;
                }
                probe.captchaFrames = frameCount;
                var responses = documentRef.querySelectorAll(
                    captchaResponseSelector());
                var maxLength = 0;
                for (var index = 0; index < responses.length; index++) {
                    var length = String(responses[index].value || '').length;
                    if (length > maxLength)
                        maxLength = length;
                }
                probe.responseLength = maxLength;
                probe.responsePresent = maxLength > 0;
                if (probe.responsePresent)
                    probe.lastStage = 'response-present';
            } catch (ignore) {}
            classifyAlerts();
            sampleBootstrap();
            try {
                var entries = performance.getEntriesByType('resource');
                for (var resourceIndex = 0; resourceIndex < entries.length; resourceIndex++) {
                    var entry = entries[resourceIndex];
                    var key = String(entry.name) + '|' + String(entry.startTime);
                    if (seenResources[key])
                        continue;
                    seenResources[key] = 1;
                    var safeName = safeResourceName(entry.name);
                    if (!relevantResource(safeName))
                        continue;
                    boundedPush(probe.resources, {
                        name: safeName.slice(0, 180),
                        startMs: Math.round(entry.startTime || 0),
                        durationMs: Math.round(entry.duration || 0),
                        transferBytes: Math.max(0, Math.round(entry.transferSize || 0))
                    }, 10);
                    probe.lastStage = 'captcha-resource';
                }
            } catch (ignore) {}
        }
        window.addEventListener('message', function (event) {
            var data = event.data;
            var origin = String(event.origin || '');
            var originHost = origin.replace(/^https?:\/\//i, '').split(':')[0];
            if (data && data.__bb10MessagePortProbe === 1) {
                var transferredPortCount = event.ports ? event.ports.length : 0;
                boundedPush(probe.frameEvents, {
                    provider: 'diagnostic',
                    kind: 'window-port-top-received',
                    responsePresent: false,
                    responseLength: 0,
                    detail: 'ports=' + transferredPortCount,
                    atMs: Date.now() - probe.startedMs
                }, 64);
                probe.lastStage = 'window-port-top-received';
                if (transferredPortCount > 0) {
                    try {
                        event.ports[0].postMessage({
                            __bb10MessagePortProbeAck: 1
                        });
                        setTimeout(function () {
                            try { event.ports[0].close(); } catch (ignore) {}
                        }, 1000);
                    } catch (error) {
                        boundedPush(probe.frameEvents, {
                            provider: 'diagnostic',
                            kind: 'window-port-top-ack-error',
                            responsePresent: false,
                            responseLength: 0,
                            detail: String(error && error.name || error || '')
                                .slice(0, 80),
                            atMs: Date.now() - probe.startedMs
                        }, 64);
                        probe.lastStage = 'window-port-top-ack-error';
                    }
                }
                return;
            }
            if (data && data.__bb10FrameInventory === 1) {
                boundedPush(probe.frameOrigins, {
                    provider: String(data.provider || '').slice(0, 24),
                    host: String(data.host || originHost || 'opaque').slice(0, 80),
                    path: String(data.path || '/').split('?')[0].slice(0, 120)
                }, 16);
                if (data.provider)
                    probe.lastStage = 'provider-frame-seen';
                return;
            }
            if (!/(?:google\.[a-z.]+|recaptcha\.net|hcaptcha\.(?:com|net)|challenges\.cloudflare\.com|arkoselabs\.com|funcaptcha\.com)$/i.test(
                    originHost) && origin !== 'null')
                return;
            probe.captchaMessages++;
            if (data && data.__bb10CaptchaFrame === 1) {
                boundedPush(probe.frameEvents, {
                    provider: String(data.provider || '').slice(0, 24),
                    kind: String(data.kind || 'unknown').slice(0, 40),
                    responsePresent: !!data.responsePresent,
                    responseLength: Math.max(0, Number(data.responseLength) || 0),
                    detail: String(data.detail || '').slice(0, 240),
                    atMs: Math.max(0, Number(data.atMs) || 0)
                }, 64);
                if (data.responsePresent) {
                    probe.responsePresent = true;
                    probe.responseLength = Math.max(probe.responseLength,
                        Number(data.responseLength) || 0);
                    probe.lastStage = 'frame-response-present';
                } else {
                    probe.lastStage = String(data.kind || 'frame-message').slice(0, 40);
                }
            }
        }, false);
        window.addEventListener('error', function (event) {
            var target = event && event.target;
            if (target && target !== window) {
                var elementUrl = target.src || target.href || '';
                boundedPush(probe.failedElements, {
                    tag: String(target.tagName || '').toLowerCase()
                        .slice(0, 16),
                    source: safeResourceName(elementUrl).slice(0, 180),
                    atMs: Date.now() - probe.startedMs
                }, 16);
                probe.lastStage = 'resource-element-error';
                return;
            }
            boundedPush(probe.errors, {
                kind: 'script-error',
                source: safeResourceName(event && event.filename || '').slice(0, 180),
                line: Math.max(0, Number(event && event.lineno) || 0),
                detail: safeDetail(event && event.message || '')
            }, 8);
            probe.lastStage = 'script-error';
        }, true);
        window.addEventListener('unhandledrejection', function (event) {
            var reason = event && event.reason;
            boundedPush(probe.errors, {
                kind: 'unhandled-rejection',
                name: String(reason && reason.name || typeof reason).slice(0, 40)
            }, 8);
            probe.lastStage = 'unhandled-rejection';
        }, false);
        window.__bb10SlackCaptchaProbeSnapshot = function () {
            sample();
            return JSON.stringify({
                version: probe.version,
                ageMs: Date.now() - probe.startedMs,
                samples: probe.samples,
                captchaFrames: probe.captchaFrames,
                captchaMessages: probe.captchaMessages,
                responsePresent: probe.responsePresent,
                responseLength: probe.responseLength,
                lastStage: probe.lastStage,
                alertFlags: probe.alertFlags.slice(0, 8),
                errors: probe.errors.slice(-6),
                frameOrigins: probe.frameOrigins.slice(-10),
                frameEvents: probe.frameEvents.slice(-48),
                resources: probe.resources.slice(-6),
                consoleMessages: probe.consoleMessages.slice(-20),
                failedElements: probe.failedElements.slice(-12),
                slowResources: probe.slowResources.slice(0, 20),
                scripts: probe.scripts.slice(0, 20),
                performanceMarks: probe.performanceMarks.slice(-20),
                boot: probe.boot,
                compatibility: probe.compatibility
            });
        };
        sample();
    }

    function installFrameInventory() {
        if (!slackCaptchaProbeEnabled() || window.top === window ||
                window.__bb10FrameInventory)
            return;
        var provider = captchaProviderKind();
        var referrerHost = '';
        try {
            referrerHost = new URL(documentRef.referrer).hostname.toLowerCase();
        } catch (ignore) {}
        if (!provider && !isSlackHost(referrerHost))
            return;
        window.__bb10FrameInventory = 1;
        function publishInventory() {
            try {
                window.top.postMessage({
                    __bb10FrameInventory: 1,
                    provider: provider,
                    host: hostName.slice(0, 80),
                    path: pathName.split('?')[0].slice(0, 120)
                }, '*');
            } catch (ignore) {}
        }
        publishInventory();
        setTimeout(publishInventory, 500);
        setTimeout(publishInventory, 2000);
    }

    function installCaptchaFrameProbe() {
        var provider = captchaProviderKind();
        if (!slackCaptchaProbeEnabled() || !provider ||
                window.__bb10CaptchaFrameProbe)
            return;
        window.__bb10CaptchaFrameProbe = 1;
        var started = Date.now();
        var lastSignature = '';
        var seenFrameResources = {};
        function safePath(value) {
            try {
                var parsed = new URL(String(value || ''), location.href);
                return parsed.origin + parsed.pathname;
            } catch (ignore) {
                return String(value || '').split('?')[0].slice(0, 180);
            }
        }
        function safeDetail(value) {
            try {
                return String(value || '')
                    .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/ig,
                        '[email]')
                    .replace(/([?&])[^#\s]+/g, '?[redacted]')
                    .replace(/\b[A-Za-z0-9_-]{48,}\b/g, '[id]')
                    .slice(0, 240);
            } catch (ignore) {
                return '[unprintable]';
            }
        }
        function isVisible(node) {
            if (!node)
                return false;
            try {
                var style = getComputedStyle(node);
                var rect = node.getBoundingClientRect();
                return style.display !== 'none' && style.visibility !== 'hidden' &&
                    Number(style.opacity || 1) !== 0 && rect.width > 0 &&
                    rect.height > 0;
            } catch (ignore) {
                return false;
            }
        }
        function compatibilityDetail() {
            var userAgent = String(navigator.userAgent || '');
            var userAgentMatch = userAgent.match(/(?:Chrome|CriOS)\/([0-9.]+)/i) ||
                userAgent.match(/Version\/([0-9.]+).*Safari\//i) ||
                userAgent.match(/Firefox\/([0-9.]+)/i);
            var result = {
                ua: /(?:Chrome|CriOS)\//i.test(userAgent) ? 'chromium' :
                    /Safari\//i.test(userAgent) ? 'safari' :
                    /Firefox\//i.test(userAgent) ? 'firefox' : 'other',
                uaVersion: userAgentMatch ? userAgentMatch[1] : '',
                worker: typeof Worker === 'function',
                wasm: typeof WebAssembly === 'object',
                bigint: false,
                log2: typeof Math.log2 === 'function' && Math.log2(8) === 3,
                textEncoder: typeof TextEncoder === 'function',
                textDecoder: typeof TextDecoder === 'function',
                urlSearchParams: typeof URLSearchParams === 'function',
                abortController: typeof AbortController === 'function',
                fetch: typeof fetch === 'function',
                xhr: typeof XMLHttpRequest === 'function',
                crypto: !!window.crypto,
                subtle: !!(window.crypto && window.crypto.subtle)
            };
            try {
                result.bigint = typeof BigInt === 'function' &&
                    String(BigInt(256)) === '256';
            } catch (ignore) {}
            return JSON.stringify(result);
        }
        function report(kind, detail) {
            var length = 0;
            try {
                var responses = documentRef.querySelectorAll(
                    captchaResponseSelector());
                for (var responseIndex = 0;
                        responseIndex < responses.length; responseIndex++) {
                    var candidateLength = String(
                        responses[responseIndex].value || '').length;
                    if (candidateLength > length)
                        length = candidateLength;
                }
            } catch (ignore) {}
            try {
                window.top.postMessage({
                    __bb10CaptchaFrame: 1,
                    provider: provider,
                    kind: kind,
                    responsePresent: length > 0,
                    responseLength: length,
                    detail: String(detail || '').slice(0, 240),
                    atMs: Date.now() - started
                }, '*');
            } catch (ignore) {}
        }
        function messageShape(value) {
            var type = typeof value;
            var tag = '';
            var keys = 0;
            try { tag = Object.prototype.toString.call(value).slice(8, -1); }
            catch (ignore) {}
            try {
                if (value && (type === 'object' || type === 'function'))
                    keys = Object.keys(value).length;
            } catch (ignore) {}
            return type + ':' + tag + ':keys=' + keys;
        }
        function installWindowMessageDiagnostics() {
            var messageCount = 0;
            window.addEventListener('message', function (event) {
                var data = event && event.data;
                if (data && (data.__bb10CaptchaFrame === 1 ||
                        data.__bb10FrameInventory === 1 ||
                        data.__bb10MessagePortProbe === 1))
                    return;
                messageCount++;
                var portCount = event && event.ports ? event.ports.length : 0;
                if (messageCount > 16 && portCount === 0)
                    return;
                var sourceKind = event && event.source === window ? 'self' :
                    event && event.source === window.parent ? 'parent' :
                    event && event.source === window.top ? 'top' : 'other';
                report('frame-window-message',
                    'count=' + messageCount + '|ports=' + portCount +
                    '|source=' + sourceKind + '|' + messageShape(data));
            }, true);
            report('window-message-hook-ok');
        }
        function runCrossFrameMessagePortProbe() {
            if (window.top === window)
                return;
            if (typeof MessageChannel !== 'function') {
                report('window-port-test-missing');
                return;
            }
            var channel;
            var finished = false;
            function finish(kind, detail) {
                if (finished)
                    return;
                finished = true;
                report(kind, detail);
                try { channel.port1.close(); } catch (ignore) {}
            }
            try {
                channel = new MessageChannel();
                channel.port1.addEventListener('message', function (event) {
                    var data = event && event.data;
                    finish(data && data.__bb10MessagePortProbeAck === 1 ?
                        'window-port-test-ack' : 'window-port-test-bad-ack',
                        'ports=' + (event && event.ports ?
                            event.ports.length : 0));
                }, false);
                channel.port1.addEventListener('messageerror', function () {
                    finish('window-port-test-message-error', '');
                }, false);
                channel.port1.start();
                setTimeout(function () {
                    if (finished)
                        return;
                    try {
                        window.top.postMessage({
                            __bb10MessagePortProbe: 1
                        }, '*', [channel.port2]);
                        report('window-port-test-sent', 'transfer=1');
                    } catch (error) {
                        finish('window-port-test-send-error', safeDetail(
                            String(error && error.name || '') + '|' +
                            String(error && error.message || error || '')));
                    }
                }, 100);
                setTimeout(function () {
                    finish('window-port-test-timeout', '');
                }, 4000);
            } catch (error) {
                finish('window-port-test-create-error', safeDetail(
                    String(error && error.name || '') + '|' +
                    String(error && error.message || error || '')));
            }
        }
        function installWorkerDiagnostics() {
            if (typeof Worker !== 'function' || !Worker.prototype ||
                    window.__bb10CaptchaWorkerDiagnostics)
                return;
            window.__bb10CaptchaWorkerDiagnostics = 1;
            var prototype = Worker.prototype;
            var originalPostMessage = prototype.postMessage;
            var postCount = 0;
            var messageCount = 0;
            var nextWorkerId = 0;
            if (typeof originalPostMessage !== 'function') {
                report('worker-hook-missing-postmessage');
                return;
            }
            function attach(worker) {
                if (!worker || worker.__bb10CaptchaWorkerObserved)
                    return;
                var workerId = ++nextWorkerId;
                try {
                    Object.defineProperty(worker, '__bb10CaptchaWorkerObserved', {
                        configurable: true,
                        value: workerId
                    });
                } catch (ignore) {
                    worker.__bb10CaptchaWorkerObserved = workerId;
                }
                try {
                    worker.addEventListener('error', function (event) {
                        report('worker-error', safeDetail(
                            'id=' + workerId + '|' +
                            String(event && event.message || 'Error') + '|' +
                            safePath(event && event.filename || '') + ':' +
                            String(event && event.lineno || 0) + ':' +
                            String(event && event.colno || 0)));
                    }, false);
                    worker.addEventListener('messageerror', function () {
                        report('worker-message-error', 'id=' + workerId);
                    }, false);
                    worker.addEventListener('message', function (event) {
                        messageCount++;
                        if (messageCount <= 6 || messageCount === 10 ||
                                messageCount === 25 || messageCount === 50) {
                            report('worker-message', 'id=' + workerId +
                                '|count=' + messageCount + '|' +
                                messageShape(event && event.data) +
                                '|ports=' + (event && event.ports ?
                                    event.ports.length : 0));
                        }
                    }, false);
                } catch (error) {
                    report('worker-listener-error', safeDetail(
                        'id=' + workerId + '|' +
                        String(error && error.name || '') + '|' +
                        String(error && error.message || error || '')));
                }
            }
            function observedPostMessage(message) {
                var transferCount = 0;
                attach(this);
                postCount++;
                try {
                    transferCount = arguments.length > 1 && arguments[1] &&
                        typeof arguments[1].length === 'number' ?
                        Number(arguments[1].length) : 0;
                } catch (ignore) {}
                if (postCount <= 6 || postCount === 10 || postCount === 25 ||
                        postCount === 50) {
                    report('worker-post', 'id=' +
                        String(this && this.__bb10CaptchaWorkerObserved || 0) +
                        '|count=' + postCount + '|' + messageShape(message) +
                        '|transfer=' + transferCount);
                }
                try {
                    return originalPostMessage.apply(this, arguments);
                } catch (error) {
                    report('worker-post-error', safeDetail(
                        'id=' + String(this &&
                            this.__bb10CaptchaWorkerObserved || 0) + '|' +
                        String(error && error.name || '') + '|' +
                        String(error && error.message || error || '')));
                    throw error;
                }
            }
            try {
                prototype.postMessage = observedPostMessage;
                report(prototype.postMessage === observedPostMessage ?
                    'worker-hook-ok' : 'worker-hook-rejected');
            } catch (error) {
                report('worker-hook-error', safeDetail(
                    String(error && error.name || '') + '|' +
                    String(error && error.message || error || '')));
            }
        }
        function installRequestDiagnostics() {
            if (window.__bb10CaptchaRequestDiagnostics)
                return;
            window.__bb10CaptchaRequestDiagnostics = 1;
            var requestCount = 0;
            function relevant(path) {
                return /(?:recaptcha|captcha|challenge|reload|userverify|fallback|payload|\/pat(?:$|\/))/i.test(path);
            }
            function reportRequest(kind, path, status, detail) {
                requestCount++;
                if (requestCount > 24)
                    return;
                report(kind, safePath(path).slice(0, 170) +
                    '|status=' + String(status == null ? -1 : status) +
                    (detail ? '|' + safeDetail(detail).slice(0, 50) : ''));
            }
            try {
                if (typeof XMLHttpRequest === 'function' &&
                        XMLHttpRequest.prototype) {
                    var xhrPrototype = XMLHttpRequest.prototype;
                    var originalOpen = xhrPrototype.open;
                    var originalSend = xhrPrototype.send;
                    if (typeof originalOpen === 'function' &&
                            typeof originalSend === 'function') {
                        xhrPrototype.open = function (method, url) {
                            try {
                                this.__bb10CaptchaRequestPath = safePath(url);
                                this.__bb10CaptchaRequestMethod =
                                    String(method || '').slice(0, 12);
                            } catch (ignore) {}
                            return originalOpen.apply(this, arguments);
                        };
                        xhrPrototype.send = function () {
                            var xhr = this;
                            var path = String(xhr.__bb10CaptchaRequestPath || '');
                            if (path && relevant(path) &&
                                    !xhr.__bb10CaptchaRequestObserved) {
                                xhr.__bb10CaptchaRequestObserved = 1;
                                reportRequest('xhr-start', path, -1,
                                    String(xhr.__bb10CaptchaRequestMethod || ''));
                                xhr.addEventListener('loadend', function () {
                                    reportRequest('xhr-end', path,
                                        Number(xhr.status) || 0,
                                        String(xhr.statusText || ''));
                                }, false);
                                xhr.addEventListener('error', function () {
                                    reportRequest('xhr-error', path,
                                        Number(xhr.status) || 0, 'error');
                                }, false);
                                xhr.addEventListener('timeout', function () {
                                    reportRequest('xhr-timeout', path,
                                        Number(xhr.status) || 0, 'timeout');
                                }, false);
                                xhr.addEventListener('abort', function () {
                                    reportRequest('xhr-abort', path,
                                        Number(xhr.status) || 0, 'abort');
                                }, false);
                            }
                            try {
                                return originalSend.apply(this, arguments);
                            } catch (error) {
                                if (path && relevant(path))
                                    reportRequest('xhr-send-error', path, -1,
                                        String(error && error.name || error));
                                throw error;
                            }
                        };
                        report('xhr-hook-ok');
                    }
                }
            } catch (error) {
                report('xhr-hook-error', safeDetail(
                    String(error && error.name || '') + '|' +
                    String(error && error.message || error || '')));
            }
            try {
                if (typeof window.fetch === 'function') {
                    var originalFetch = window.fetch;
                    window.fetch = function (input) {
                        var path = '';
                        try { path = safePath(input && input.url || input); }
                        catch (ignore) {}
                        if (path && relevant(path))
                            reportRequest('fetch-start', path, -1, '');
                        var promise;
                        try {
                            promise = originalFetch.apply(this, arguments);
                        } catch (error) {
                            if (path && relevant(path))
                                reportRequest('fetch-call-error', path, -1,
                                    String(error && error.name || error));
                            throw error;
                        }
                        if (path && relevant(path) && promise &&
                                typeof promise.then === 'function') {
                            promise.then(function (response) {
                                reportRequest('fetch-end', path,
                                    response ? Number(response.status) || 0 : 0,
                                    response && response.ok ? 'ok' : 'not-ok');
                            }, function (error) {
                                reportRequest('fetch-rejection', path, -1,
                                    String(error && error.name || error));
                            });
                        }
                        return promise;
                    };
                    report('fetch-hook-ok');
                }
            } catch (error) {
                report('fetch-hook-error', safeDetail(
                    String(error && error.name || '') + '|' +
                    String(error && error.message || error || '')));
            }
        }
        function runSecureWorkerCryptoProbe() {
            if (!window.isSecureContext || typeof Worker !== 'function' ||
                    typeof Blob !== 'function' || !window.URL ||
                    typeof URL.createObjectURL !== 'function') {
                report('secure-worker-test-skipped',
                    'secure=' + !!window.isSecureContext +
                    '|worker=' + (typeof Worker === 'function') +
                    '|blob=' + (typeof Blob === 'function'));
                return;
            }
            var blobUrl = '';
            var worker = null;
            var finished = false;
            function close(kind, detail) {
                if (finished)
                    return;
                finished = true;
                report(kind, detail);
                try { if (worker) worker.terminate(); } catch (ignore) {}
                try { if (blobUrl) URL.revokeObjectURL(blobUrl); }
                catch (ignore) {}
            }
            try {
                var source =
                    "self.onmessage=function(){var r={secure:!!self.isSecureContext,crypto:!!self.crypto,subtle:!!(self.crypto&&self.crypto.subtle)};" +
                    "if(!r.subtle){self.postMessage(r);return;}try{self.crypto.subtle.digest('SHA-256',new Uint8Array([1,2,3])).then(function(v){r.digest=!!v&&v.byteLength===32;self.postMessage(r);},function(e){r.error=String(e&&e.name||e);self.postMessage(r);});}catch(e){r.error=String(e&&e.name||e);self.postMessage(r);}};";
                blobUrl = URL.createObjectURL(new Blob([source], {
                    type: 'application/javascript'
                }));
                worker = new Worker(blobUrl);
                worker.addEventListener('message', function (event) {
                    var value = event && event.data || {};
                    close(value.secure && value.crypto && value.subtle &&
                        value.digest ? 'secure-worker-crypto-ok' :
                        'secure-worker-crypto-fail',
                        'secure=' + !!value.secure +
                        '|crypto=' + !!value.crypto +
                        '|subtle=' + !!value.subtle +
                        '|digest=' + !!value.digest +
                        '|error=' + safeDetail(value.error || ''));
                }, false);
                worker.addEventListener('error', function (event) {
                    close('secure-worker-crypto-error', safeDetail(
                        String(event && event.message || 'worker-error')));
                }, false);
                worker.postMessage('start');
                setTimeout(function () {
                    close('secure-worker-crypto-timeout');
                }, 5000);
            } catch (error) {
                close('secure-worker-crypto-error', safeDetail(
                    String(error && error.name || '') + '|' +
                    String(error && error.message || error || '')));
            }
        }
        function sampleFrame() {
            var signature = '';
            try {
                var anchorError = documentRef.querySelector('.rc-anchor-error-msg');
                signature = (documentRef.querySelector('.rc-imageselect') ? 'image' : '') +
                    (documentRef.querySelector('.rc-audiochallenge') ? 'audio' : '') +
                    (documentRef.querySelector('.recaptcha-checkbox-checked') ? 'checked' : '') +
                    (documentRef.querySelector('.rc-doscaptcha-body') ? 'blocked' : '') +
                    (isVisible(anchorError) && String(anchorError.textContent || '').trim() ?
                        'anchor-error-visible' : '') +
                    (documentRef.querySelector('[aria-checked="true"]') ? 'aria-checked' : '');
                var response = documentRef.querySelector(
                    captchaResponseSelector());
                if (response && String(response.value || '').length)
                    signature += 'response';
            } catch (ignore) {}
            if (signature && signature !== lastSignature) {
                lastSignature = signature;
                report(signature);
            }
            try {
                var entries = performance.getEntriesByType('resource');
                for (var entryIndex = 0; entryIndex < entries.length; entryIndex++) {
                    var entry = entries[entryIndex];
                    var path = safePath(entry.name);
                    if (!/(?:recaptcha|captcha|challenge|reload|userverify|fallback|payload)/i.test(path))
                        continue;
                    var key = path + '|' + String(entry.startTime || 0);
                    if (seenFrameResources[key])
                        continue;
                    seenFrameResources[key] = 1;
                    report('frame-resource', path.slice(0, 180) +
                        '|d=' + Math.round(entry.duration || 0));
                }
            } catch (ignore) {}
        }
        documentRef.addEventListener('click', function () {
            report('frame-click');
            setTimeout(function () { report('frame-post-click-250ms'); }, 250);
            setTimeout(function () { report('frame-post-click-1s'); }, 1000);
            setTimeout(function () { report('frame-post-click-3s'); }, 3000);
        }, true);
        window.addEventListener('error', function (event) {
            var error = event && event.error;
            report('frame-script-error', safeDetail(
                String(error && error.name || 'Error') + '|' +
                String(error && error.message || event && event.message || '') + '|' +
                safePath(event && event.filename || '') + ':' +
                String(event && event.lineno || 0) + ':' +
                String(event && event.colno || 0)));
        }, false);
        window.addEventListener('unhandledrejection', function (event) {
            var reason = event && event.reason;
            report('frame-rejection', safeDetail(
                String(reason && reason.name || typeof reason) + '|' +
                String(reason && reason.message || reason || '') + '|' +
                String(reason && reason.stack || '')));
        }, false);
        window.addEventListener('securitypolicyviolation', function (event) {
            report('frame-csp', safeDetail(
                String(event && event.violatedDirective || '') + '|' +
                safePath(event && event.blockedURI || '')));
        }, false);
        window.addEventListener('messageerror', function () {
            report('frame-message-error');
        }, false);
        installWindowMessageDiagnostics();
        runCrossFrameMessagePortProbe();
        installWorkerDiagnostics();
        installRequestDiagnostics();
        runSecureWorkerCryptoProbe();
        report('frame-ready');
        report('frame-compat', compatibilityDetail());
        try {
            if (window.crypto && window.crypto.subtle &&
                    typeof window.crypto.subtle.digest === 'function') {
                window.crypto.subtle.digest('SHA-256', new Uint8Array([1, 2, 3]))
                    .then(function (value) {
                        report(value && value.byteLength === 32 ?
                            'frame-crypto-ok' : 'frame-crypto-bad-length');
                    }, function (error) {
                        report('frame-crypto-error', safeDetail(
                            String(error && error.name || '') + '|' +
                            String(error && error.message || error || '')));
                    });
            } else {
                report('frame-crypto-missing');
            }
        } catch (error) {
            report('frame-crypto-error', safeDetail(
                String(error && error.name || '') + '|' +
                String(error && error.message || error || '')));
        }
        var frameTimer = setInterval(sampleFrame, 2000);
        setTimeout(function () { clearInterval(frameTimer); }, 600000);
    }

    installSlackTopProbe();
    installFrameInventory();
    installCaptchaFrameProbe();

    /* The port intentionally has video playback disabled. YouTube's mobile
     * application nevertheless names the media constructors while building
     * its home/search list. Restore only standards-shaped constructor/probe
     * surfaces and continue to report every codec as unsupported. */
    function installYouTubeListMode() {
        if (window.top !== window ||
                !/(^|\.)(youtube\.com|youtu\.be)$/.test(hostName) ||
                window.__bb10YouTubeListMode)
            return;
        var originalCreateElement = documentRef.createElement;
        var state = {
            version: 3,
            videoConstructor: 'native',
            mediaConstructor: 'native',
            audioConstructor: 'native'
        };
        window.__bb10YouTubeListMode = state;
        try {
            var video = originalCreateElement.call(documentRef, 'video');
            var audio = originalCreateElement.call(documentRef, 'audio');
            var plain = originalCreateElement.call(documentRef, 'div');
            var videoPrototype = Object.getPrototypeOf(video);
            var mediaPrototype = videoPrototype && Object.getPrototypeOf(videoPrototype);
            var audioPrototype = Object.getPrototypeOf(audio);

            function unsupportedCodec() { return ''; }
            function unsupportedLoad() {}
            function unsupportedPause() {}
            function unsupportedPlay() {
                return window.Promise ? window.Promise.resolve() : undefined;
            }
            function installUnsupportedAudioSurface(element) {
                if (!element)
                    return element;
                try {
                    Object.defineProperty(element, 'canPlayType', {
                        configurable: true,
                        value: unsupportedCodec
                    });
                } catch (ignore) {}
                try {
                    Object.defineProperty(element, 'load', {
                        configurable: true,
                        value: unsupportedLoad
                    });
                } catch (ignore) {}
                try {
                    Object.defineProperty(element, 'pause', {
                        configurable: true,
                        value: unsupportedPause
                    });
                } catch (ignore) {}
                try {
                    Object.defineProperty(element, 'play', {
                        configurable: true,
                        value: unsupportedPlay
                    });
                } catch (ignore) {}
                return element;
            }

            function validVideoConstructor(Constructor) {
                try {
                    return typeof Constructor === 'function' &&
                        video instanceof Constructor &&
                        !(audio instanceof Constructor) &&
                        !(plain instanceof Constructor);
                } catch (ignore) {
                    return false;
                }
            }

            function validMediaConstructor(Constructor) {
                try {
                    return typeof Constructor === 'function' &&
                        video instanceof Constructor &&
                        audio instanceof Constructor &&
                        !(plain instanceof Constructor);
                } catch (ignore) {
                    return false;
                }
            }

            if (!validVideoConstructor(window.HTMLVideoElement)) {
                var VideoConstructor = function HTMLVideoElement() {
                    throw new TypeError('Illegal constructor');
                };
                VideoConstructor.prototype = videoPrototype ||
                    (window.HTMLElement && window.HTMLElement.prototype) || {};
                if (validVideoConstructor(VideoConstructor)) {
                    state.videoConstructor = 'prototype-bridge';
                } else {
                    VideoConstructor.prototype = Object.create(
                        videoPrototype ||
                        (window.HTMLElement && window.HTMLElement.prototype) ||
                        Object.prototype);
                    state.videoConstructor = 'unsupported-sentinel';
                }
                Object.defineProperty(window, 'HTMLVideoElement', {
                    configurable: true,
                    writable: true,
                    value: VideoConstructor
                });
            }
            if (!validMediaConstructor(window.HTMLMediaElement)) {
                var MediaConstructor = function HTMLMediaElement() {
                    throw new TypeError('Illegal constructor');
                };
                MediaConstructor.prototype = mediaPrototype ||
                    (window.HTMLElement && window.HTMLElement.prototype) || {};
                if (validMediaConstructor(MediaConstructor)) {
                    state.mediaConstructor = 'prototype-bridge';
                } else {
                    MediaConstructor.prototype = Object.create(
                        mediaPrototype ||
                        (window.HTMLElement && window.HTMLElement.prototype) ||
                        Object.prototype);
                    state.mediaConstructor = 'unsupported-sentinel';
                }
                Object.defineProperty(window, 'HTMLMediaElement', {
                    configurable: true,
                    writable: true,
                    value: MediaConstructor
                });
            }
            if (typeof window.Audio !== 'function') {
                var AudioConstructor = function Audio(source) {
                    var element = installUnsupportedAudioSurface(
                        originalCreateElement.call(documentRef, 'audio'));
                    if (source !== undefined && source !== null) {
                        try { element.src = String(source); } catch (ignore) {}
                    }
                    return element;
                };
                AudioConstructor.prototype = audioPrototype ||
                    (window.HTMLElement && window.HTMLElement.prototype) || {};
                Object.defineProperty(window, 'Audio', {
                    configurable: true,
                    writable: true,
                    value: AudioConstructor
                });
                state.audioConstructor = 'unsupported-element-factory';
            }
            var codecPrototype = null;
            if (validMediaConstructor(window.HTMLMediaElement))
                codecPrototype = window.HTMLMediaElement.prototype;
            else if (validVideoConstructor(window.HTMLVideoElement))
                codecPrototype = window.HTMLVideoElement.prototype;
            if (codecPrototype && typeof codecPrototype.canPlayType !== 'function')
                Object.defineProperty(codecPrototype, 'canPlayType', {
                    configurable: true,
                    writable: true,
                    value: unsupportedCodec
                });
            documentRef.createElement = function (name, options) {
                var element = originalCreateElement.call(this, name, options);
                var tag = String(name || '').toLowerCase();
                if ((tag === 'video' || tag === 'audio') &&
                        typeof element.canPlayType !== 'function') {
                    try {
                        Object.defineProperty(element, 'canPlayType', {
                            configurable: true,
                            value: unsupportedCodec
                        });
                    } catch (ignore) {}
                }
                if (tag === 'audio')
                    installUnsupportedAudioSurface(element);
                return element;
            };
            state.canPlayType = 'unsupported-empty-string';
            state.videoElementCreated = !!video;
            state.audioElementCreated = !!audio;
        } catch (error) {
            state.error = String(error && error.message || error).slice(0, 160);
        }
    }

    installYouTubeListMode();
}());
