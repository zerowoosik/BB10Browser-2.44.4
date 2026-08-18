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
            version: 3,
            ready: false,
            reason: 'waiting',
            readyAtMs: 0
        };
        var observer = null;
        var started = Date.now();
        window.__bb10ProgressiveWhite = state;

        /* This callback runs on the page's hottest DOM-loading path. The old
         * implementation queried the entire body and forced layout/style for
         * up to 128 nodes every 24ms. A bounded structural scan is enough to
         * know that page-owned content exists; paint readiness is still
         * confirmed by the two-rAF/hidden-timer gate below. */
        function pageOwnedNode(node, budget) {
            if (!node || budget.left-- <= 0)
                return false;
            if (node.nodeType === 3)
                return /\S/.test(String(node.nodeValue || ''));
            if (node.nodeType !== 1)
                return false;
            var id = String(node.id || '');
            var tag = String(node.tagName || '').toLowerCase();
            if (id.indexOf('__bb10_') === 0 ||
                    /^(html|head|body|script|style|link|meta|noscript|template)$/.test(tag)) {
                if (id.indexOf('__bb10_') === 0 ||
                        /^(script|style|link|meta|noscript|template)$/.test(tag))
                    return false;
            } else if (/^(img|svg|canvas|input|button|select|textarea|iframe|video|audio)$/.test(tag)) {
                return true;
            }
            for (var child = node.firstChild; child && budget.left > 0;
                    child = child.nextSibling) {
                if (pageOwnedNode(child, budget))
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

        function observeAdded(records) {
            if (state.ready || state.reason === 'paint-pending')
                return;
            var budget = { left: 32 };
            for (var i = 0; i < records.length && budget.left > 0; i++) {
                var added = records[i].addedNodes;
                for (var j = 0; added && j < added.length &&
                        budget.left > 0; j++) {
                    if (pageOwnedNode(added[j], budget)) {
                        markReady('visual-node');
                        return;
                    }
                }
            }
        }

        if (window.MutationObserver && documentRef.documentElement) {
            observer = new MutationObserver(observeAdded);
            observer.observe(documentRef.documentElement,
                { childList: true, subtree: true });
        }
        if (documentRef.readyState !== 'loading')
            markReady('dom-ready');
        else
            documentRef.addEventListener('DOMContentLoaded', function () {
                markReady('dom-ready');
            }, false);
        window.addEventListener('load', function () { markReady('load'); }, false);
        if (documentRef.body &&
                pageOwnedNode(documentRef.body, { left: 32 }))
            markReady('visual-existing');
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

    /* Q20 media integration. WebCore owns the standard HTMLMediaElement,
     * playback methods, DOM geometry and controls. QNX mm-renderer owns only
     * H.264/AAC decoding and the Screen video surface below the RGBA page. */
    function installNativeMediaBridge() {
        /* This bundle is TOP_FRAME. Privacy-enhanced embed URLs therefore
         * mean direct top-document /embed/ navigation, not a third-party
         * iframe. Keep this exact set aligned with the native allowlist and
         * browser_url_is_youtube_media_document(). */
        /* BB10_YOUTUBE_HOST_NORMALIZATION_B263_R1: the native exact-host
         * parser ignores every trailing DNS root dot. Normalize only that
         * suffix here; leading labels and embedded dots remain significant. */
        function youtubeDocumentHostName(value) {
            return String(value || '').toLowerCase().replace(/\.+$/, '');
        }
        var youtubeHostName = youtubeDocumentHostName(location.hostname);
        var isYouTubeHost = youtubeHostName === 'youtube.com' ||
            youtubeHostName === 'www.youtube.com' ||
            youtubeHostName === 'm.youtube.com' ||
            youtubeHostName === 'music.youtube.com' ||
            youtubeHostName === 'youtu.be' ||
            (youtubeHostName === 'youtube-nocookie.com' ||
             youtubeHostName === 'www.youtube-nocookie.com') &&
                pathName.indexOf('/embed/') === 0;
        var youtubeMseDisabled = 0;
        var youtubePlaybackSurfacePolicy = null;
        var refreshYouTubePlaybackSurfacePolicy = null;
        var refreshYouTubeFullscreenState = null;
        var scheduleYouTubeAdaptiveControls = null;
        var restoreYouTubeAdaptiveControls = null;

        function youtubeRealFullscreenElement() {
            return documentRef.fullscreenElement ||
                documentRef.webkitFullscreenElement ||
                documentRef.webkitCurrentFullScreenElement || null;
        }

        function youtubeFauxFullscreenActive() {
            var body = documentRef.body;
            return !!(body &&
                (body.getAttribute('faux-fullscreen') === 'true' ||
                 body.getAttribute(
                    'data-bb10-youtube-controls-fullscreen') === 'true'));
        }

        function youtubeFullscreenActive() {
            return !!(youtubeRealFullscreenElement() ||
                youtubeFauxFullscreenActive());
        }

        /* BB10_YOUTUBE_PLAYBACK_IDENTITY_B263_R1: keep this exact parser in
         * lockstep with browser_url_youtube_playback_identity(). Only raw
         * HTTPS top-document routes with one validated video ID are active;
         * ID routes may have one trailing slash, while /watch/ remains denied.
         * Query time/hash changes intentionally retain the same kind+ID key. */
        function youtubePlaybackVideoId(value) {
            value = String(value || '');
            return /^[A-Za-z0-9_-]{3,128}$/.test(value) ? value : '';
        }

        function youtubePlaybackQueryValue(name) {
            var query = String(location.search || '').replace(/^\?/, '');
            var fields = query ? query.split('&') : [];
            for (var index = 0; index < fields.length; index++) {
                var separator = fields[index].indexOf('=');
                var key = separator >= 0 ?
                    fields[index].slice(0, separator) : fields[index];
                var value = separator >= 0 ?
                    fields[index].slice(separator + 1) : '';
                if (key === name && youtubePlaybackVideoId(value))
                    return value;
            }
            return '';
        }

        function youtubePlaybackIdentity() {
            var currentHost = youtubeDocumentHostName(location.hostname);
            var currentPath = String(location.pathname || '/');
            var currentProtocol = String(location.protocol || '').toLowerCase();
            var match;
            var videoId = '';
            var kind = 'inactive';
            if (currentProtocol !== 'https:')
                return { kind: kind, videoId: '', key: 'inactive' };
            if (currentHost === 'youtu.be') {
                match = currentPath.match(/^\/([^/]+)\/?$/);
                videoId = youtubePlaybackVideoId(match && match[1]);
                if (videoId)
                    kind = 'short-link';
                return { kind: kind, videoId: videoId,
                    key: videoId ? kind + ':' + videoId : 'inactive' };
            }
            var regularHost = currentHost === 'youtube.com' ||
                currentHost === 'www.youtube.com' ||
                currentHost === 'm.youtube.com' ||
                currentHost === 'music.youtube.com';
            var noCookieHost = currentHost === 'youtube-nocookie.com' ||
                currentHost === 'www.youtube-nocookie.com';
            if (!regularHost && !noCookieHost)
                return { kind: kind, videoId: '', key: 'inactive' };
            if (regularHost && currentPath === '/watch') {
                videoId = youtubePlaybackVideoId(
                    youtubePlaybackQueryValue('v'));
                if (videoId)
                    kind = 'watch';
            } else if (regularHost &&
                    (match = currentPath.match(/^\/shorts\/([^/]+)\/?$/))) {
                videoId = youtubePlaybackVideoId(match[1]);
                if (videoId)
                    kind = 'shorts';
            } else if (regularHost &&
                    (match = currentPath.match(/^\/live\/([^/]+)\/?$/))) {
                videoId = youtubePlaybackVideoId(match[1]);
                if (videoId)
                    kind = 'live';
            } else if ((regularHost || noCookieHost) &&
                    (match = currentPath.match(/^\/embed\/([^/]+)\/?$/))) {
                videoId = youtubePlaybackVideoId(match[1]);
                if (videoId)
                    kind = 'embed';
            }
            return { kind: kind, videoId: videoId,
                key: videoId ? kind + ':' + videoId : 'inactive' };
        }

        function youtubePlaybackRouteKind() {
            return youtubePlaybackIdentity().kind;
        }

        /* BB10_YOUTUBE_PROGRESSIVE_DOCUMENT_START_R2: this gate must run
         * before the GStreamer/WebCore fast return below. B245 placed the
         * same mutation after that return, so it was present in the BAR but
         * never executed and YouTube still selected a blob/MSE source. Keep
         * the change top-frame and YouTube-only; HTMLMediaElement methods,
         * source assignment, controls and geometry remain page/WebCore owned. */
        if (window.top === window && isYouTubeHost) {
            var mseNames = ['MediaSource', 'WebKitMediaSource',
                'ManagedMediaSource'];
            for (var mseIndex = 0; mseIndex < mseNames.length; mseIndex++) {
                try {
                    if (typeof window[mseNames[mseIndex]] === 'undefined')
                        continue;
                    Object.defineProperty(window, mseNames[mseIndex], {
                        configurable: true,
                        writable: true,
                        value: undefined
                    });
                    if (typeof window[mseNames[mseIndex]] === 'undefined')
                        youtubeMseDisabled++;
                } catch (ignore) {
                    try {
                        window[mseNames[mseIndex]] = undefined;
                        if (typeof window[mseNames[mseIndex]] === 'undefined')
                            youtubeMseDisabled++;
                    } catch (ignoreAgain) {}
                }
            }
            try {
                Object.defineProperty(window,
                    '__bb10YouTubeProgressivePolicy', {
                        configurable: false,
                        enumerable: false,
                        writable: false,
                        value: {
                            version: 2,
                            mode: 'progressive-h264-aac',
                            mediaSourceDisabled: youtubeMseDisabled,
                            javascriptPlaybackBridge: false
                        }
                    });
            } catch (ignorePolicyMarker) {}
        }

        /* BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B260_R1: YouTube mobile can
         * implement fullscreen by toggling body[faux-fullscreen=true]
         * without invoking the Fullscreen API. Publish only that one-bit UI
         * state so the app can hide its independent browser chrome. This
         * observer never calls, replaces or forwards media playback methods
         * and never creates a control. */
        function installYouTubeFullscreenStateSync() {
            if (!isYouTubeHost || window.top !== window ||
                    window.__bb10YouTubeFullscreenState)
                return;
            var handler = window.webkit && window.webkit.messageHandlers &&
                window.webkit.messageHandlers.bb10FullscreenState;
            var state = {
                version: 1,
                installed: !!handler,
                active: false,
                source: 'youtube-document-state-only',
                javascriptPlaybackBridge: false
            };
            var observer = null;
            var lastPublished = -1;
            var realFullscreenWasActive = false;
            var fullscreenTransitionGeneration = 0;
            window.__bb10YouTubeFullscreenState = state;

            function currentState() {
                var playbackState =
                    window.__bb10YouTubePlaybackSurfacePolicy;
                if (youtubePlaybackRouteKind() === 'inactive' ||
                        playbackState && playbackState.navigationPending)
                    return false;
                return youtubeFullscreenActive();
            }

            function publish() {
                var active = currentState() ? 1 : 0;
                state.active = active === 1;
                if (refreshYouTubePlaybackSurfacePolicy)
                    refreshYouTubePlaybackSurfacePolicy(
                        'fullscreen-state');
                if (active === lastPublished)
                    return;
                lastPublished = active;
                if (!handler)
                    return;
                try { handler.postMessage(active); } catch (ignorePost) {}
            }

            /* BB10_YOUTUBE_FULLSCREEN_EXIT_STALE_FAUX_B261_R1: YouTube can
             * set faux-fullscreen before requesting real WebKit fullscreen,
             * then leave that attribute behind when the real element exits.
             * Remember an observed real element so a pure faux-fullscreen
             * session is never altered. On the real true-to-false transition,
             * let the page finish its own exit handler, then recheck the exit
             * generation and remove only the stale true value. */
            function handleFullscreenChange() {
                var fullscreenElement = youtubeRealFullscreenElement();
                if (fullscreenElement) {
                    fullscreenTransitionGeneration += 1;
                    realFullscreenWasActive = true;
                    publish();
                    return;
                }
                if (realFullscreenWasActive) {
                    realFullscreenWasActive = false;
                    var exitGeneration = ++fullscreenTransitionGeneration;
                    window.setTimeout(function () {
                        if (fullscreenTransitionGeneration !== exitGeneration ||
                                youtubeRealFullscreenElement()) {
                            publish();
                            return;
                        }
                        var body = documentRef.body;
                        if (body && body.getAttribute('faux-fullscreen') ===
                                'true')
                            body.removeAttribute('faux-fullscreen');
                        if (body && body.getAttribute(
                                'data-bb10-youtube-controls-fullscreen') ===
                                'true')
                            body.removeAttribute(
                                'data-bb10-youtube-controls-fullscreen');
                        publish();
                    }, 0);
                }
                publish();
            }

            function observeBody() {
                if (!documentRef.body)
                    return;
                if (!observer && window.MutationObserver) {
                    observer = new MutationObserver(publish);
                    observer.observe(documentRef.body, {
                        attributes: true,
                        attributeFilter: ['faux-fullscreen',
                            'data-bb10-youtube-controls-fullscreen']
                    });
                }
                publish();
            }

            realFullscreenWasActive = !!youtubeRealFullscreenElement();
            refreshYouTubeFullscreenState = publish;
            documentRef.addEventListener('fullscreenchange',
                handleFullscreenChange, false);
            documentRef.addEventListener('webkitfullscreenchange',
                handleFullscreenChange, false);
            if (documentRef.body)
                observeBody();
            else
                documentRef.addEventListener('DOMContentLoaded', observeBody,
                    false);
        }

        /* BB10_YOUTUBE_PLAYBACK_SURFACE_B263_R1: a YouTube document is also
         * the lifetime of many SPA routes. Keep the native-video hole and the
         * HTMLVideoElement fallback dormant on home, feed and search routes,
         * and while a watch page is scrolled. BB10 deliberately does not use
         * YouTube's sticky/miniplayer surface: only an exact playback route at
         * the root scroll position, or fullscreen, may expose native geometry.
         * This state changes CSS markers only; it never calls a media method. */
        function installYouTubePlaybackSurfacePolicy() {
            if (!isYouTubeHost || window.top !== window)
                return null;
            if (window.__bb10YouTubePlaybackSurfacePolicy)
                return window.__bb10YouTubePlaybackSurfacePolicy;

            var state = {
                version: 2,
                marker: 'BB10_YOUTUBE_PLAYBACK_SURFACE_B263_R1',
                policy: 'exact-playback-route-root-viewport-b263',
                route: 'inactive',
                videoId: '',
                routeKey: '',
                routeActive: false,
                viewport: 'hidden',
                fullscreen: false,
                navigationPending: false,
                navigationAwaitingFreshMedia: false,
                playbackMediaEpoch: 0,
                playingFreshMediaRecoveries: 0,
                freshMediaRetryPass: 0,
                scrolling: false,
                scrollOffset: 0,
                playerSlot: 'missing',
                playerSurfaceKind: 'missing',
                selectedVideo: 'missing',
                selectionGeneration: 0,
                playerRect: '',
                transitions: 0,
                routeTransitions: 0,
                scrollHides: 0,
                nestedShortsScrollHides: 0,
                flowSurfaceParked: false,
                staleFauxFullscreenClears: 0,
                lastReason: 'install'
            };
            var scrollSettleTimer = 0;
            var deferredRefreshTimer = 0;
            var freshMediaRetryTimer = 0;
            var lastRouteKey = '';
            var lastMarkerSignature = '';
            var lastMarkerRoot = null;
            var selectedSurface = null;
            var selectedVideo = null;
            var lastPlaybackVideo = null;
            var parkedFlowSurface = null;
            var parkedPlayerSurface = null;
            var navigationEventPending = false;
            var awaitingFreshMedia = false;
            var navigationStartRouteKey = '';
            var navigationStartVideo = null;
            var navigationStartVideoEpoch = 0;
            var playbackMediaEpoch = 0;
            var playbackMediaRecords = [];
            window.__bb10YouTubePlaybackSurfacePolicy = state;

            function pageScrollOffset() {
                var scrollingElement = documentRef.scrollingElement ||
                    documentRef.documentElement || documentRef.body;
                var offset = Number(window.pageYOffset || 0);
                var elementOffset = Number(scrollingElement &&
                    scrollingElement.scrollTop || 0);
                if (!isFinite(offset) || offset < 0)
                    offset = 0;
                if (isFinite(elementOffset) && elementOffset > offset)
                    offset = elementOffset;
                return offset;
            }

            function playerFlowSurface(slot) {
                var node = slot;
                var depth = 0;
                while (node && node !== documentRef && depth++ < 8) {
                    if (String(node.nodeName || '').toLowerCase() ===
                            'ytm-player')
                        return node;
                    node = node.parentNode;
                }
                return slot;
            }

            function clearParkedFlowSurface() {
                if (parkedFlowSurface) {
                    try {
                        parkedFlowSurface.removeAttribute(
                            'data-bb10-youtube-flow-surface-b263');
                    } catch (ignoreFlowMarkerRemoval) {}
                }
                if (parkedPlayerSurface) {
                    try {
                        parkedPlayerSurface.removeAttribute(
                            'data-bb10-youtube-flow-slot-b265');
                    } catch (ignoreFlowSlotMarkerRemoval) {}
                }
                parkedFlowSurface = null;
                parkedPlayerSurface = null;
                state.flowSurfaceParked = false;
            }

            function clearSelectedSurface(parkForFlow) {
                var hadSelection = !!(selectedSurface || selectedVideo);
                var nextFlowSurface = parkForFlow ?
                    (selectedSurface ? playerFlowSurface(selectedSurface) :
                        parkedFlowSurface) : null;
                var nextPlayerSurface = parkForFlow ?
                    (selectedSurface || parkedPlayerSurface) : null;
                if (parkedFlowSurface !== nextFlowSurface ||
                        parkedPlayerSurface !== nextPlayerSurface)
                    clearParkedFlowSurface();
                if (nextFlowSurface) {
                    parkedFlowSurface = nextFlowSurface;
                    parkedPlayerSurface = nextPlayerSurface;
                    try {
                        parkedFlowSurface.setAttribute(
                            'data-bb10-youtube-flow-surface-b263', 'parked');
                        if (parkedPlayerSurface)
                            parkedPlayerSurface.setAttribute(
                                'data-bb10-youtube-flow-slot-b265', 'parked');
                        state.flowSurfaceParked = true;
                    } catch (ignoreFlowMarker) {
                        clearParkedFlowSurface();
                    }
                }
                if (selectedVideo) {
                    if (restoreYouTubeAdaptiveControls)
                        restoreYouTubeAdaptiveControls(selectedVideo);
                    try {
                        selectedVideo.removeAttribute(
                            'data-bb10-youtube-native-video-b263');
                    } catch (ignoreVideoMarkerRemoval) {}
                    selectedVideo = null;
                }
                if (selectedSurface) {
                    try {
                        selectedSurface.removeAttribute(
                            'data-bb10-youtube-player-surface-b263');
                        selectedSurface.removeAttribute(
                            'data-bb10-youtube-player-surface-b265');
                    } catch (ignoreSurfaceMarkerRemoval) {}
                    selectedSurface = null;
                }
                state.playerSurfaceKind = 'missing';
                state.selectedVideo = 'missing';
                if (hadSelection)
                    state.selectionGeneration++;
            }

            function nodeConnected(node) {
                try {
                    return !!(node && documentRef.documentElement &&
                        documentRef.documentElement.contains(node));
                } catch (ignoreNodeConnection) {}
                return false;
            }

            function playerVideoMediaEpoch(video) {
                for (var index = playbackMediaRecords.length - 1;
                        index >= 0; index--) {
                    if (playbackMediaRecords[index].video === video)
                        return playbackMediaRecords[index].epoch;
                }
                return 0;
            }

            function isPlaybackPlayerVideo(video) {
                if (!video || String(video.nodeName || '').toLowerCase() !==
                        'video')
                    return false;
                if (selectedSurface) {
                    try {
                        if (selectedSurface.contains(video))
                            return true;
                    } catch (ignoreSelectedContainment) {}
                }
                var ancestor = video.parentNode;
                var depth = 0;
                while (ancestor && ancestor !== documentRef && depth++ < 16) {
                    if (ancestor.id === 'movie_player' ||
                            ancestor.id === 'player-container-id' ||
                            ancestor.id === 'player-container' ||
                            String(ancestor.nodeName || '').toLowerCase() ===
                                'ytm-player')
                        return true;
                    ancestor = ancestor.parentNode;
                }
                return false;
            }

            /* BB10_YOUTUBE_CANONICAL_OUTER_SURFACE_B265_R3: YouTube nests
             * #movie_player inside #player-container-id.  Geometry and height
             * ownership must stay on the outer slot: selecting the inner
             * player lets a controls/touch class change move the marker and
             * leaves faux fullscreen constrained by the old 16:9 ancestor. */
            function canonicalPlayerSurface(video) {
                var node = video;
                var fallbackContainer = null;
                var fallbackShell = null;
                var fallbackPlayer = null;
                var depth = 0;
                while (node && node !== documentRef && depth++ < 24) {
                    if (node.id === 'player-container-id')
                        return node;
                    if (node.id === 'player-container')
                        fallbackContainer = node;
                    else if (String(node.nodeName || '').toLowerCase() ===
                            'ytm-player')
                        fallbackShell = node;
                    else if (!fallbackPlayer && node.id === 'movie_player')
                        fallbackPlayer = node;
                    node = node.parentNode;
                }
                return fallbackContainer || fallbackShell || fallbackPlayer;
            }

            function playerSurfaceKind(slot) {
                return slot && slot.id === 'player-container-id' ?
                    'outer' : 'fallback';
            }

            /* BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1: active-to-active
             * navigation may reuse the old DOM/video after yt-navigate-finish.
             * A timeout is never a positive signal. Re-open only after the
             * navigation event finishes and either a new video element is
             * selected or the old element emits a post-start loadstart/
             * emptied epoch. Same-ID cold hydration follows this evidence. */
            function syncNavigationPendingState() {
                state.navigationAwaitingFreshMedia = awaitingFreshMedia;
                state.navigationPending = !!(navigationEventPending ||
                    awaitingFreshMedia);
            }

            function cancelFreshMediaRetry() {
                if (freshMediaRetryTimer) {
                    clearTimeout(freshMediaRetryTimer);
                    freshMediaRetryTimer = 0;
                }
            }

            function clearFreshMediaGate() {
                cancelFreshMediaRetry();
                awaitingFreshMedia = false;
                navigationStartRouteKey = '';
                navigationStartVideo = null;
                navigationStartVideoEpoch = 0;
                state.freshMediaRetryPass = 0;
                syncNavigationPendingState();
            }

            function armFreshMediaGate(startRouteKey) {
                if (awaitingFreshMedia)
                    return;
                navigationStartRouteKey = String(startRouteKey ||
                    state.routeKey || lastRouteKey || 'inactive');
                navigationStartVideo = selectedVideo || lastPlaybackVideo;
                navigationStartVideoEpoch =
                    playerVideoMediaEpoch(navigationStartVideo);
                awaitingFreshMedia = true;
                state.freshMediaRetryPass = 0;
                syncNavigationPendingState();
            }

            function freshMediaCandidateReady(routeKey, video) {
                return !!(!navigationEventPending && video &&
                    (video !== navigationStartVideo ||
                    playerVideoMediaEpoch(video) >
                        navigationStartVideoEpoch));
            }

            function scheduleFreshMediaRetry() {
                if (!awaitingFreshMedia || navigationEventPending ||
                        freshMediaRetryTimer ||
                        state.freshMediaRetryPass >= 8)
                    return;
                var retryDelay = Math.min(500,
                    50 * Math.pow(2, Math.min(3,
                        state.freshMediaRetryPass)));
                state.freshMediaRetryPass++;
                freshMediaRetryTimer = setTimeout(function () {
                    freshMediaRetryTimer = 0;
                    refresh('fresh-media-retry-' +
                        state.freshMediaRetryPass);
                }, retryDelay);
            }

            function handlePlaybackMediaEpoch(event) {
                var video = event && event.target;
                if (!isPlaybackPlayerVideo(video))
                    return;
                if (event.type === 'playing')
                    lastPlaybackVideo = video;
                playbackMediaEpoch++;
                state.playbackMediaEpoch = playbackMediaEpoch;
                var existing = -1;
                for (var index = 0; index < playbackMediaRecords.length;
                        index++) {
                    if (playbackMediaRecords[index].video === video) {
                        existing = index;
                        break;
                    }
                }
                if (existing >= 0)
                    playbackMediaRecords.splice(existing, 1);
                playbackMediaRecords.push({
                    video: video,
                    epoch: playbackMediaEpoch
                });
                while (playbackMediaRecords.length > 16)
                    playbackMediaRecords.shift();
                /* BB10_YOUTUBE_PLAYING_FRESH_MEDIA_RECOVERY_B265_R1:
                 * YouTube can create and start the cold-watch media element
                 * before its SPA finish notification.  In that ordering the
                 * post-start loadstart/emptied edge is already gone, while a
                 * real playing event proves that this exact route/video has
                 * entered a new playable epoch.  Release only the same-route
                 * navigation edge; a watch A -> watch B transition cannot
                 * reuse A's playing event because its URL identity differs. */
                if (awaitingFreshMedia && event.type === 'playing') {
                    var identity = youtubePlaybackIdentity();
                    if (identity.kind !== 'inactive' &&
                            identity.key === navigationStartRouteKey) {
                        navigationEventPending = false;
                        state.playingFreshMediaRecoveries++;
                        syncNavigationPendingState();
                    }
                }
                if (awaitingFreshMedia || event.type === 'playing')
                    deferRefresh('fresh-media-event', 0);
            }

            function fullscreenContainsNode(node) {
                var fullscreenElement = youtubeRealFullscreenElement();
                if (!fullscreenElement || !node)
                    return false;
                try {
                    return fullscreenElement === node ||
                        fullscreenElement.contains &&
                            fullscreenElement.contains(node) ||
                        node.contains && node.contains(fullscreenElement);
                } catch (ignoreFullscreenContainment) {}
                return false;
            }

            function videoSelectionScore(video, slot) {
                var score = 0;
                var className;
                var style = null;
                if (!video || !slot || !nodeConnected(video) ||
                        String(video.nodeName || '').toLowerCase() !== 'video')
                    return -1;
                try {
                    if (!slot.contains(video))
                        return -1;
                    /* YouTube may leave the actively playing media element
                     * hidden while it swaps its progressive player surface.
                     * Do not discard that element before the exact scoped
                     * recovery rule below can restore its compositor layer.
                     * Hidden non-playing siblings remain heavily penalized. */
                    if (video.hasAttribute('hidden') ||
                            video.getAttribute('aria-hidden') === 'true')
                        score -= 120;
                    if (window.getComputedStyle)
                        style = window.getComputedStyle(video);
                } catch (ignoreVideoEligibility) {
                    return -1;
                }
                if (style && style.display === 'none')
                    score -= 120;
                if (style && (style.visibility === 'hidden' ||
                        parseFloat(style.opacity) === 0))
                    score -= 80;
                className = ' ' + String(video.className || '') + ' ';
                if (className.indexOf(' html5-main-video ') >= 0)
                    score += 80;
                if (video.currentSrc || video.src)
                    score += 20;
                if (Number(video.readyState || 0) > 0)
                    score += 10;
                if (video.paused === false)
                    score += 500;
                if (video.ended === false)
                    score += 2;
                if (fullscreenContainsNode(video))
                    score += 300;
                if (selectedVideo === video)
                    score += 15;
                try {
                    className += ' ' + String(slot.className || '') + ' ';
                    if (className.indexOf(' ad-showing ') >= 0 ||
                            className.indexOf(' ad-interrupting ') >= 0)
                        score -= 40;
                } catch (ignoreAdState) {}
                return score;
            }

            function bestVideoInSlot(slot) {
                var videos = [];
                var bestVideo = null;
                var bestScore = -1;
                try {
                    videos = slot.querySelectorAll(
                        'video.html5-main-video,video');
                } catch (ignoreVideoCandidates) {}
                for (var index = 0; index < videos.length; index++) {
                    var score = videoSelectionScore(videos[index], slot);
                    if (score > bestScore) {
                        bestScore = score;
                        bestVideo = videos[index];
                    }
                }
                return bestVideo;
            }

            function playerSlotScore(slot, requireTopViewport) {
                var rect;
                var score = 0;
                if (!nodeConnected(slot) || !bestVideoInSlot(slot) ||
                        requireTopViewport && !playerSlotAtTopViewport(slot))
                    return -1;
                if (fullscreenContainsNode(slot))
                    score += 1000;
                if (slot.id === 'player-container-id')
                    score += 2000;
                if (lastPlaybackVideo && bestVideoInSlot(slot) ===
                        lastPlaybackVideo)
                    score += 4000;
                if (selectedSurface === slot)
                    score += 25;
                try {
                    rect = slot.getBoundingClientRect();
                    if (rect && rect.width > 0 && rect.height > 0) {
                        score += Math.min(300,
                            Math.round(rect.width * rect.height / 1000));
                        score += Math.max(0, 100 - Math.abs(
                            Math.round(rect.top)));
                    }
                } catch (ignoreSlotScoreGeometry) {}
                return score;
            }

            function findPlayerSlot(requireTopViewport) {
                var selectors = ['#player-container-id',
                    'ytm-player #player-container', '#movie_player'];
                var bestSlot = null;
                var bestScore = -1;
                try {
                    for (var selectorIndex = 0;
                            selectorIndex < selectors.length;
                            selectorIndex++) {
                        var candidates = documentRef.querySelectorAll(
                            selectors[selectorIndex]);
                        for (var candidateIndex = 0;
                                candidateIndex < candidates.length;
                                candidateIndex++) {
                            var candidate = candidates[candidateIndex];
                            var candidateVideo = bestVideoInSlot(candidate);
                            var canonical = canonicalPlayerSurface(
                                candidateVideo) || candidate;
                            var score = playerSlotScore(
                                canonical,
                                requireTopViewport);
                            if (score > bestScore) {
                                bestScore = score;
                                bestSlot = canonical;
                            }
                        }
                    }
                } catch (ignorePlayerSlot) {}
                return bestSlot;
            }

            function selectPlayerSurface(slot) {
                var video = null;
                if (!slot)
                    return false;
                video = bestVideoInSlot(slot);
                if (!video)
                    return false;
                slot = canonicalPlayerSurface(video) || slot;
                video = bestVideoInSlot(slot);
                if (!video)
                    return false;
                clearParkedFlowSurface();
                if (selectedSurface !== slot || selectedVideo !== video) {
                    clearSelectedSurface();
                    state.selectionGeneration++;
                }
                selectedSurface = slot;
                selectedVideo = video;
                state.playerSurfaceKind = playerSurfaceKind(slot);
                try {
                    if (selectedSurface.getAttribute(
                            'data-bb10-youtube-player-surface-b263') !==
                            'active') {
                        selectedSurface.setAttribute(
                            'data-bb10-youtube-player-surface-b263', 'active');
                    }
                    selectedSurface.setAttribute(
                        'data-bb10-youtube-player-surface-b265',
                        state.playerSurfaceKind);
                    if (selectedVideo.getAttribute(
                            'data-bb10-youtube-native-video-b263') !==
                            'active') {
                        selectedVideo.setAttribute(
                            'data-bb10-youtube-native-video-b263', 'active');
                    }
                } catch (ignoreSurfaceMarker) {
                    clearSelectedSurface();
                    return false;
                }
                state.selectedVideo = String(video.className ||
                    video.nodeName || 'video').slice(0, 96);
                return true;
            }

            function playerSlotAtTopViewport(slot) {
                var rect;
                var style = null;
                var viewportWidth = Number(window.innerWidth ||
                    documentRef.documentElement &&
                    documentRef.documentElement.clientWidth || 0);
                var viewportHeight = Number(window.innerHeight ||
                    documentRef.documentElement &&
                    documentRef.documentElement.clientHeight || 0);
                if (!slot || pageScrollOffset() > 2)
                    return false;
                try {
                    rect = slot.getBoundingClientRect();
                    if (window.getComputedStyle)
                        style = window.getComputedStyle(slot);
                } catch (ignoreSlotGeometry) {
                    return false;
                }
                if (!rect || rect.width < 2 || rect.height < 2 ||
                        rect.right <= 0 || rect.bottom <= 0 ||
                        viewportWidth > 0 && rect.left >= viewportWidth ||
                        viewportHeight > 0 && rect.top >=
                            Math.min(160, Math.max(64,
                                Math.round(viewportHeight / 3)))) {
                    return false;
                }
                if (slot.hasAttribute && (slot.hasAttribute('hidden') ||
                        slot.getAttribute('aria-hidden') === 'true'))
                    return false;
                if (style && (style.display === 'none' ||
                        style.visibility === 'hidden' ||
                        parseFloat(style.opacity) === 0))
                    return false;
                state.playerRect = Math.round(rect.left) + ',' +
                    Math.round(rect.top) + ',' + Math.round(rect.width) + ',' +
                    Math.round(rect.height);
                return true;
            }

            function writeRootMarkers(identity, viewport, fullscreen,
                    reason) {
                var root = documentRef.documentElement;
                var routeKind = identity.kind;
                var routeActive = routeKind !== 'inactive';
                var markerChanged = false;
                var signature = (routeActive ? 'active' : 'inactive') + '|' +
                    routeKind + '|' + identity.videoId + '|' + viewport + '|' +
                    (fullscreen ? 'true' : 'false');
                if (signature !== lastMarkerSignature) {
                    lastMarkerSignature = signature;
                    state.transitions++;
                    markerChanged = true;
                }
                state.route = routeKind;
                state.videoId = identity.videoId;
                state.routeActive = routeActive;
                state.viewport = viewport;
                state.fullscreen = !!fullscreen;
                state.lastReason = String(reason || 'refresh');
                if (!routeActive)
                    clearSelectedSurface(false);
                else if (viewport !== 'visible')
                    clearSelectedSurface(routeKind !== 'shorts');
                if (!root)
                    return;
                if (!markerChanged && lastMarkerRoot === root)
                    return;
                lastMarkerRoot = root;
                try {
                    root.setAttribute('data-bb10-youtube-playback-route',
                        routeActive ? 'active' : 'inactive');
                    root.setAttribute('data-bb10-youtube-playback-kind',
                        routeKind);
                    root.setAttribute('data-bb10-youtube-playback-id',
                        identity.videoId || 'none');
                    root.setAttribute('data-bb10-youtube-player-viewport',
                        viewport);
                    root.setAttribute('data-bb10-youtube-player-fullscreen',
                        fullscreen ? 'true' : 'false');
                } catch (ignoreRootMarker) {}
                if (markerChanged && scheduleYouTubeAdaptiveControls)
                    scheduleYouTubeAdaptiveControls(0);
            }

            function refresh(reason) {
                var identity = youtubePlaybackIdentity();
                var routeKind = identity.kind;
                var routeKey = identity.key;
                var routeActive = routeKind !== 'inactive';
                var realFullscreen = !!youtubeRealFullscreenElement();
                var fauxFullscreen = youtubeFauxFullscreenActive();
                var slot = null;
                var viewport = 'hidden';
                var fullscreen = false;

                if (routeKey !== lastRouteKey) {
                    if (lastRouteKey && lastRouteKey !== 'inactive' &&
                            routeKey !== 'inactive')
                        armFreshMediaGate(lastRouteKey);
                    lastRouteKey = routeKey;
                    state.routeKey = routeKey;
                    state.routeTransitions++;
                }
                state.scrollOffset = pageScrollOffset();
                state.playerRect = '';
                if (!routeActive) {
                    clearFreshMediaGate();
                    lastPlaybackVideo = null;
                } else if (awaitingFreshMedia && !state.scrolling &&
                        (realFullscreen || state.scrollOffset <= 2)) {
                    slot = findPlayerSlot(!realFullscreen);
                    if (freshMediaCandidateReady(routeKey,
                            bestVideoInSlot(slot)))
                        clearFreshMediaGate();
                    else
                        scheduleFreshMediaRetry();
                }
                syncNavigationPendingState();
                /* BB10_YOUTUBE_ROUTE_EXIT_STALE_FAUX_B263_R1: a pure faux
                 * fullscreen bit belongs to the playback route that set it.
                 * Never carry it onto home/search/feed. A real Fullscreen API
                 * element remains page-owned until its normal exit event. */
                if ((!routeActive || state.navigationPending) &&
                        !realFullscreen && fauxFullscreen) {
                    try {
                        if (documentRef.body) {
                            documentRef.body.removeAttribute(
                                'faux-fullscreen');
                            documentRef.body.removeAttribute(
                                'data-bb10-youtube-controls-fullscreen');
                        }
                    } catch (ignoreStaleFauxRemoval) {}
                    fauxFullscreen = false;
                    state.staleFauxFullscreenClears++;
                }

                fullscreen = routeActive && !state.navigationPending &&
                    (realFullscreen || fauxFullscreen);
                if (fullscreen) {
                    slot = findPlayerSlot(false);
                    if (selectPlayerSurface(slot))
                        viewport = 'visible';
                } else if (routeActive && !state.navigationPending &&
                        !state.scrolling && state.scrollOffset <= 2) {
                    slot = findPlayerSlot(true);
                    if (selectPlayerSurface(slot))
                        viewport = 'visible';
                }
                state.playerSlot = slot ?
                    String(slot.id || slot.nodeName || 'present').toLowerCase() :
                    'missing';
                writeRootMarkers(identity, viewport, fullscreen, reason);
                return state;
            }

            function deferRefresh(reason, delay) {
                if (deferredRefreshTimer)
                    clearTimeout(deferredRefreshTimer);
                deferredRefreshTimer = setTimeout(function () {
                    deferredRefreshTimer = 0;
                    refresh(reason);
                }, delay || 0);
            }

            function beginSpaNavigation() {
                var nextIdentity = youtubePlaybackIdentity();
                /* yt-navigate-start can precede History/URL mutation. Treat
                 * that event as a fail-closed negative edge even when the
                 * still-visible URL has the old identity. Plain t/hash
                 * changes use hashchange below and keep their stable key. */
                navigationEventPending = true;
                if (awaitingFreshMedia)
                    clearFreshMediaGate();
                armFreshMediaGate(state.routeKey || nextIdentity.key);
                syncNavigationPendingState();
                state.scrolling = false;
                if (scrollSettleTimer) {
                    clearTimeout(scrollSettleTimer);
                    scrollSettleTimer = 0;
                }
                if (!youtubeRealFullscreenElement() &&
                        youtubeFauxFullscreenActive()) {
                    try {
                        if (documentRef.body) {
                            documentRef.body.removeAttribute(
                                'faux-fullscreen');
                            documentRef.body.removeAttribute(
                                'data-bb10-youtube-controls-fullscreen');
                        }
                    } catch (ignoreNavigationFauxRemoval) {}
                    state.staleFauxFullscreenClears++;
                }
                writeRootMarkers(nextIdentity, 'hidden', false,
                    'spa-start');
                if (refreshYouTubeFullscreenState)
                    refreshYouTubeFullscreenState();
            }

            function finishSpaNavigation(reason) {
                navigationEventPending = false;
                syncNavigationPendingState();
                state.scrolling = false;
                refresh(reason);
                if (refreshYouTubeFullscreenState)
                    refreshYouTubeFullscreenState();
            }

            function handleScroll() {
                if (youtubeFullscreenActive()) {
                    state.scrolling = false;
                    refresh('scroll-fullscreen');
                    return;
                }
                state.scrolling = true;
                state.scrollOffset = pageScrollOffset();
                state.scrollHides++;
                writeRootMarkers(youtubePlaybackIdentity(), 'hidden', false,
                    'scroll-start');
                if (scrollSettleTimer)
                    clearTimeout(scrollSettleTimer);
                scrollSettleTimer = setTimeout(function () {
                    scrollSettleTimer = 0;
                    state.scrolling = false;
                    refresh('scroll-settle-100ms');
                }, 100);
            }

            function handleNestedShortsScroll(event) {
                var target = event && event.target;
                if (youtubePlaybackRouteKind() !== 'shorts' ||
                        !target || target === documentRef ||
                        target === documentRef.documentElement ||
                        target === documentRef.body)
                    return;
                state.nestedShortsScrollHides++;
                handleScroll();
            }

            refreshYouTubePlaybackSurfacePolicy = refresh;
            documentRef.addEventListener('loadstart',
                handlePlaybackMediaEpoch, true);
            documentRef.addEventListener('emptied',
                handlePlaybackMediaEpoch, true);
            documentRef.addEventListener('playing',
                handlePlaybackMediaEpoch, true);
            documentRef.addEventListener('yt-navigate-start',
                beginSpaNavigation, true);
            documentRef.addEventListener('yt-navigate-finish', function () {
                finishSpaNavigation('yt-navigate-finish');
            }, true);
            window.addEventListener('popstate', function () {
                finishSpaNavigation('popstate');
            }, false);
            window.addEventListener('hashchange', function () {
                finishSpaNavigation('hashchange');
            }, false);
            window.addEventListener('scroll', handleScroll, false);
            documentRef.addEventListener('scroll',
                handleNestedShortsScroll, true);
            window.addEventListener('resize', function () {
                deferRefresh('resize', 0);
            }, false);
            window.addEventListener('orientationchange', function () {
                deferRefresh('orientationchange', 0);
            }, false);
            if (documentRef.readyState === 'loading')
                documentRef.addEventListener('DOMContentLoaded', function () {
                    refresh('dom-content-loaded');
                }, false);
            refresh('install');
            return state;
        }

        installYouTubeFullscreenStateSync();

        /* E10 uses WebCore's ordinary GStreamer HTMLMediaElement backend.
         * Do not disable MSE, rewrite video geometry, replace media methods,
         * or add controls: the page and WebCore retain full ownership. */
        if (window.__bb10GStreamerDOMMedia === true)
            return;
        if (window.top !== window || window.__bb10NativeMediaBridge &&
                window.__bb10NativeMediaBridge.javascriptPlaybackBridge !==
                    false)
            return;
        var messageHandler = window.webkit && window.webkit.messageHandlers &&
            window.webkit.messageHandlers.bb10Media;

        /* E28 uses WebCore's Q20 codec policy. The page keeps its real
         * HTMLMediaElement and source; JavaScript does not forward playback or
         * geometry to the UI process. On YouTube, the WebKit
         * setting and the document-start capability gate select progressive
         * H.264/AAC for QNX mm-renderer; other sites keep MediaSource. */
        /* BB10_YOUTUBE_STABLE_CONTROLS_B265_R4: WebKit 2.44's standard video
         * controller mutates its media/fullscreen presentation when tapped.
         * On Q20 that changed the selected YouTube element's height, exposed
         * the misleading "Live Broadcast" controller, and left no reliable
         * exit control. Keep decoding in WebCore/QNX, but use one small,
         * page-local controller whose fullscreen mode is a reversible CSS
         * state. No media prototype or page player method is replaced. */
        function installYouTubeAdaptiveVideoControls() {
            if (window.__bb10YouTubeAdaptiveVideoControls)
                return;
            var controlsState = {
                version: 3,
                marker: 'BB10_YOUTUBE_STABLE_CONTROLS_B265_R4',
                policy: 'active-route-bb10-dom-controls-b265-r4',
                installed: true,
                owner: 'pending',
                routeActive: false,
                routeKey: '',
                matchedVideos: 0,
                ownerSwitches: 0,
                observer: 'pending',
                youtubeInteractiveCount: 0,
                youtubeSeekCount: 0,
                youtubeLargePlayVisible: false,
                youtubeControlHostState: 'pending',
                fallbackGraceMs: 250,
                fallbackGraceUntilMs: 0,
                fallbackGraceRemainingMs: 0,
                fallbackDeferred: false,
                mediaGeneration: 0,
                ownerPinned: false,
                restoredVideos: 0,
                overlayAttached: false,
                overlayVisible: false,
                fullscreen: false,
                fullscreenTransitions: 0,
                backgroundTaps: 0,
                playPauseActions: 0,
                seekActions: 0
            };
            var controlsObserver = null;
            var controlsDiscoveryObserver = null;
            var controlsDiscoveryTarget = null;
            var controlsDiscoverySurface = null;
            var controlsObservationRoot = null;
            var controlsMutationObserverConstructor = null;
            var controlsFallbackTimer = 0;
            var evaluationTimer = 0;
            var evaluationDueAt = 0;
            var controlsGraceRouteKey = '';
            var controlsGraceVideo = null;
            var controlsGraceSelectionGeneration = -1;
            var controlsMediaGeneration = 0;
            var controlsGraceMediaGeneration = -1;
            var controlsOwnedVideo = null;
            var controlsOriginalState = null;
            var controlsPinnedVideo = null;
            var controlsPinnedMediaGeneration = -1;
            var controlsPinnedOwner = '';
            var controlsOverlay = null;
            var controlsBar = null;
            var controlsCenterButton = null;
            var controlsPlayButton = null;
            var controlsTimeLabel = null;
            var controlsFullscreenButton = null;
            var controlsAutoHideTimer = 0;
            var controlsTapStartX = 0;
            var controlsTapStartY = 0;
            var controlsTapMoved = false;
            var controlsLastTouchMs = 0;
            window.__bb10YouTubeAdaptiveVideoControls = controlsState;

            function restoreB263VideoControls(expectedVideo) {
                var video = controlsOwnedVideo;
                var original = controlsOriginalState;
                if (expectedVideo && video !== expectedVideo)
                    return;
                controlsOwnedVideo = null;
                controlsOriginalState = null;
                if (!video || !original)
                    return;
                try {
                    video.controls = !!original.controls;
                    if (original.hadAttribute) {
                        if (!video.hasAttribute('controls'))
                            video.setAttribute('controls', '');
                    } else if (video.hasAttribute('controls')) {
                        video.removeAttribute('controls');
                    }
                    controlsState.restoredVideos++;
                } catch (ignoreControlsRestore) {}
            }

            restoreYouTubeAdaptiveControls = function (expectedVideo) {
                detachControlOverlay(expectedVideo);
                restoreB263VideoControls(expectedVideo);
            };

            function rememberB263VideoControls(video) {
                if (controlsOwnedVideo === video)
                    return;
                restoreB263VideoControls();
                controlsOwnedVideo = video;
                controlsOriginalState = {
                    controls: !!video.controls,
                    hadAttribute: !!video.hasAttribute('controls')
                };
            }

            function isYouTubePlayerVideo(video) {
                if (!video || String(video.nodeName).toLowerCase() !== 'video')
                    return false;
                var className = ' ' + String(video.className || '') + ' ';
                if (className.indexOf(' html5-main-video ') >= 0)
                    return true;
                var ancestor = video.parentNode;
                var depth = 0;
                while (ancestor && ancestor !== documentRef && depth++ < 16) {
                    if (ancestor.id === 'movie_player' ||
                            ancestor.id === 'player-container-id' ||
                            ancestor.id === 'player-container')
                        return true;
                    ancestor = ancestor.parentNode;
                }
                return false;
            }

            function controlSurfaceForVideo(video) {
                var surface = null;
                try {
                    surface = documentRef.querySelector(
                        '[data-bb10-youtube-player-surface-b263="active"]');
                    if (surface && video && surface.contains(video))
                        return surface;
                } catch (ignoreControlSurfaceQuery) {}
                var node = video;
                var fallback = null;
                var depth = 0;
                while (node && node !== documentRef && depth++ < 24) {
                    if (node.id === 'player-container-id')
                        return node;
                    if (!fallback && (node.id === 'player-container' ||
                            node.id === 'movie_player' ||
                            String(node.nodeName || '').toLowerCase() ===
                                'ytm-player'))
                        fallback = node;
                    node = node.parentNode;
                }
                return fallback;
            }

            function controlNodeConnected(node) {
                try {
                    return !!(node && documentRef.documentElement &&
                        documentRef.documentElement.contains(node));
                } catch (ignoreNodeConnection) {}
                return false;
            }

            function controlPlayerApi(surface) {
                var player = null;
                try {
                    player = surface && surface.querySelector('#movie_player');
                    if (!player)
                        player = documentRef.getElementById('movie_player');
                } catch (ignorePlayerApiQuery) {}
                return player;
            }

            function formatControlTime(value) {
                value = Number(value);
                if (!isFinite(value) || value < 0)
                    return '--:--';
                value = Math.floor(value);
                var hours = Math.floor(value / 3600);
                var minutes = Math.floor((value % 3600) / 60);
                var seconds = value % 60;
                return (hours ? hours + ':' +
                    (minutes < 10 ? '0' : '') : '') + minutes + ':' +
                    (seconds < 10 ? '0' : '') + seconds;
            }

            function stopControlEvent(event) {
                if (!event)
                    return;
                try { event.preventDefault(); } catch (ignorePrevent) {}
                try { event.stopPropagation(); } catch (ignoreStop) {}
            }

            function controlFullscreenActive() {
                var body = documentRef.body;
                return !!(body && body.getAttribute(
                    'data-bb10-youtube-controls-fullscreen') === 'true');
            }

            function setControlsVisible(visible) {
                controlsState.overlayVisible = !!visible;
                if (!controlsOverlay)
                    return;
                try {
                    controlsOverlay.setAttribute('data-visible',
                        visible ? 'true' : 'false');
                } catch (ignoreVisibleMarker) {}
            }

            function cancelControlsAutoHide() {
                if (controlsAutoHideTimer) {
                    clearTimeout(controlsAutoHideTimer);
                    controlsAutoHideTimer = 0;
                }
            }

            function scheduleControlsAutoHide(video) {
                cancelControlsAutoHide();
                if (!video || video.paused || video.ended)
                    return;
                controlsAutoHideTimer = setTimeout(function () {
                    controlsAutoHideTimer = 0;
                    setControlsVisible(false);
                }, 2600);
            }

            function refreshAfterControlsFullscreen(reason) {
                if (refreshYouTubeFullscreenState)
                    refreshYouTubeFullscreenState();
                else if (refreshYouTubePlaybackSurfacePolicy)
                    refreshYouTubePlaybackSurfacePolicy(reason);
                scheduleEvaluation(0);
            }

            /* BB10_YOUTUBE_REVERSIBLE_FULLSCREEN_B265_R4: never invoke the
             * broken WebKit media-controller fullscreen path. One body bit
             * drives the already-scoped outer-surface CSS and the native
             * chrome message. The same button and Escape always clear it. */
            function setControlFullscreen(active, reason) {
                var body = documentRef.body;
                if (!body)
                    return;
                active = !!active;
                try {
                    if (active)
                        body.setAttribute(
                            'data-bb10-youtube-controls-fullscreen', 'true');
                    else
                        body.removeAttribute(
                            'data-bb10-youtube-controls-fullscreen');
                } catch (ignoreFullscreenMarker) {
                    return;
                }
                if (controlsState.fullscreen !== active)
                    controlsState.fullscreenTransitions++;
                controlsState.fullscreen = active;
                setControlsVisible(true);
                refreshAfterControlsFullscreen(reason ||
                    'bb10-controls-fullscreen');
            }

            function updateControlOverlay() {
                var video = controlsOwnedVideo;
                var surface = controlSurfaceForVideo(video);
                var playing = !!(video && !video.paused && !video.ended);
                if (!controlsOverlay || !controlsState.routeActive || !video ||
                        !surface || !controlNodeConnected(video) ||
                        !controlNodeConnected(surface)) {
                    if (controlsOverlay)
                        controlsOverlay.style.setProperty(
                            'display', 'none', 'important');
                    controlsState.overlayAttached = false;
                    return;
                }
                try {
                    if (controlsOverlay.parentNode !== surface)
                        surface.appendChild(controlsOverlay);
                    controlsOverlay.style.setProperty(
                        'display', 'block', 'important');
                    controlsOverlay.setAttribute('data-playing',
                        playing ? 'true' : 'false');
                    controlsState.overlayAttached = true;
                } catch (ignoreOverlayAttach) {
                    controlsState.overlayAttached = false;
                    return;
                }
                if (controlsPlayButton) {
                    controlsPlayButton.textContent = playing ? 'II' : '>';
                    controlsPlayButton.setAttribute('aria-label',
                        playing ? 'Pause video' : 'Play video');
                }
                if (controlsCenterButton) {
                    controlsCenterButton.textContent = '>';
                    controlsCenterButton.setAttribute('aria-label',
                        playing ? 'Show video controls' : 'Play video');
                }
                if (controlsTimeLabel)
                    controlsTimeLabel.textContent =
                        formatControlTime(video.currentTime) + ' / ' +
                        formatControlTime(video.duration);
                controlsState.fullscreen = controlFullscreenActive();
                if (controlsFullscreenButton) {
                    controlsFullscreenButton.textContent =
                        controlsState.fullscreen ? 'EXIT' : 'FULL';
                    controlsFullscreenButton.setAttribute('aria-label',
                        controlsState.fullscreen ?
                            'Exit fullscreen' : 'Enter fullscreen');
                }
                if (!playing)
                    setControlsVisible(true);
            }

            function toggleControlPlayback(event) {
                stopControlEvent(event);
                var video = controlsOwnedVideo;
                var surface = controlSurfaceForVideo(video);
                var player = controlPlayerApi(surface);
                if (!video)
                    return;
                controlsState.playPauseActions++;
                try {
                    if (!video.paused && !video.ended) {
                        if (player && typeof player.pauseVideo === 'function')
                            player.pauseVideo();
                        else
                            video.pause();
                    } else {
                        if (video.ended && isFinite(video.duration)) {
                            if (player && typeof player.seekTo === 'function')
                                player.seekTo(0, true);
                            else
                                video.currentTime = 0;
                        }
                        if (player && typeof player.playVideo === 'function')
                            player.playVideo();
                        else {
                            var result = video.play();
                            if (result && typeof result.catch === 'function')
                                result.catch(function () {});
                        }
                    }
                } catch (ignorePlayPause) {}
                setControlsVisible(true);
                setTimeout(function () {
                    updateControlOverlay();
                    scheduleControlsAutoHide(controlsOwnedVideo);
                }, 0);
            }

            function seekControlVideo(seconds, event) {
                stopControlEvent(event);
                var video = controlsOwnedVideo;
                var surface = controlSurfaceForVideo(video);
                var player = controlPlayerApi(surface);
                if (!video)
                    return;
                var duration = Number(video.duration);
                var target = Number(video.currentTime) + Number(seconds || 0);
                if (!isFinite(target))
                    return;
                target = Math.max(0, target);
                if (isFinite(duration) && duration > 0)
                    target = Math.min(duration, target);
                try {
                    if (player && typeof player.seekTo === 'function')
                        player.seekTo(target, true);
                    else
                        video.currentTime = target;
                    controlsState.seekActions++;
                } catch (ignoreSeek) {}
                setControlsVisible(true);
                updateControlOverlay();
                scheduleControlsAutoHide(video);
            }

            function bindControlButton(node, handler) {
                var lastTouchMs = 0;
                node.addEventListener('touchstart', function (event) {
                    try { event.stopPropagation(); } catch (ignore) {}
                }, true);
                node.addEventListener('touchend', function (event) {
                    lastTouchMs = Date.now();
                    stopControlEvent(event);
                    handler(event);
                }, true);
                node.addEventListener('click', function (event) {
                    stopControlEvent(event);
                    if (Date.now() - lastTouchMs < 650)
                        return;
                    handler(event);
                }, false);
            }

            function makeControlButton(className, label, text) {
                var button = documentRef.createElement('button');
                button.type = 'button';
                button.className = className;
                button.setAttribute('aria-label', label);
                button.textContent = text;
                return button;
            }

            function ensureControlOverlay() {
                if (controlsOverlay || !documentRef.documentElement)
                    return !!controlsOverlay;
                var style = documentRef.createElement('style');
                style.id = '__bb10_youtube_controls_b265_r4_style';
                style.textContent =
                    'html[data-bb10-youtube-controls-owner="bb10"] ' +
                    '[data-bb10-youtube-player-surface-b263="active"] ' +
                    '#player-control-container,' +
                    'html[data-bb10-youtube-controls-owner="bb10"] ' +
                    '[data-bb10-youtube-player-surface-b263="active"] ' +
                    '.ytp-chrome-bottom,' +
                    'html[data-bb10-youtube-controls-owner="bb10"] ' +
                    '[data-bb10-youtube-player-surface-b263="active"] ' +
                    '.ytp-chrome-controls,' +
                    'html[data-bb10-youtube-controls-owner="bb10"] ' +
                    '[data-bb10-youtube-player-surface-b263="active"] ' +
                    '.ytp-large-play-button{' +
                    'visibility:hidden!important;opacity:0!important;' +
                    'pointer-events:none!important;}' +
                    '#__bb10_youtube_controls_b265_r4{' +
                    'position:absolute!important;inset:0!important;' +
                    'left:0!important;top:0!important;' +
                    'width:100%!important;height:100%!important;' +
                    'margin:0!important;padding:0!important;' +
                    'display:none;overflow:hidden!important;' +
                    'z-index:2147483600!important;' +
                    'background:transparent!important;' +
                    'pointer-events:auto!important;' +
                    'touch-action:pan-y!important;' +
                    'font-family:Arial,sans-serif!important;' +
                    'box-sizing:border-box!important;}' +
                    '#__bb10_youtube_controls_b265_r4 *{' +
                    'box-sizing:border-box!important;}' +
                    '#__bb10_youtube_controls_b265_r4 .bb10-center{' +
                    'position:absolute!important;left:50%!important;' +
                    'top:50%!important;width:64px!important;' +
                    'height:64px!important;margin:-32px 0 0 -32px!important;' +
                    'padding:0 0 2px 4px!important;border:2px solid #fff!important;' +
                    'border-radius:32px!important;background:rgba(0,0,0,.68)!important;' +
                    'color:#fff!important;font:bold 34px/60px Arial,sans-serif!important;' +
                    'text-align:center!important;pointer-events:auto!important;}' +
                    '#__bb10_youtube_controls_b265_r4[data-playing="true"] ' +
                    '.bb10-center{display:none!important;}' +
                    '#__bb10_youtube_controls_b265_r4 .bb10-bar{' +
                    'position:absolute!important;left:0!important;' +
                    'right:0!important;bottom:0!important;height:56px!important;' +
                    'padding:8px!important;display:flex!important;' +
                    'align-items:center!important;gap:6px!important;' +
                    'background:rgba(0,0,0,.78)!important;' +
                    'transition:none!important;pointer-events:auto!important;}' +
                    '#__bb10_youtube_controls_b265_r4[data-visible="false"] ' +
                    '.bb10-bar{visibility:hidden!important;opacity:0!important;' +
                    'pointer-events:none!important;}' +
                    '#__bb10_youtube_controls_b265_r4 .bb10-button{' +
                    'display:block!important;height:40px!important;' +
                    'min-width:48px!important;margin:0!important;' +
                    'padding:0 7px!important;border:1px solid #aaa!important;' +
                    'border-radius:4px!important;background:#202020!important;' +
                    'color:#fff!important;font:bold 14px/38px Arial,sans-serif!important;' +
                    'text-align:center!important;pointer-events:auto!important;' +
                    'touch-action:manipulation!important;}' +
                    '#__bb10_youtube_controls_b265_r4 .bb10-time{' +
                    'display:block!important;flex:1 1 auto!important;' +
                    'min-width:120px!important;color:#fff!important;' +
                    'font:14px/40px Arial,sans-serif!important;' +
                    'text-align:center!important;white-space:nowrap!important;}';
                appendEarly(style);

                controlsOverlay = documentRef.createElement('div');
                controlsOverlay.id = '__bb10_youtube_controls_b265_r4';
                controlsOverlay.setAttribute('data-visible', 'true');
                controlsOverlay.setAttribute('data-playing', 'false');
                controlsOverlay.setAttribute('role', 'group');
                controlsOverlay.setAttribute('aria-label',
                    'BB10 video controls');
                controlsState.overlayVisible = true;
                controlsCenterButton = makeControlButton(
                    'bb10-center', 'Play video', '>');
                controlsBar = documentRef.createElement('div');
                controlsBar.className = 'bb10-bar';
                controlsPlayButton = makeControlButton(
                    'bb10-button', 'Play video', '>');
                var backButton = makeControlButton(
                    'bb10-button', 'Back 10 seconds', '-10');
                controlsTimeLabel = documentRef.createElement('span');
                controlsTimeLabel.className = 'bb10-time';
                controlsTimeLabel.textContent = '--:-- / --:--';
                var forwardButton = makeControlButton(
                    'bb10-button', 'Forward 10 seconds', '+10');
                controlsFullscreenButton = makeControlButton(
                    'bb10-button', 'Enter fullscreen', 'FULL');
                controlsBar.appendChild(controlsPlayButton);
                controlsBar.appendChild(backButton);
                controlsBar.appendChild(controlsTimeLabel);
                controlsBar.appendChild(forwardButton);
                controlsBar.appendChild(controlsFullscreenButton);
                controlsOverlay.appendChild(controlsCenterButton);
                controlsOverlay.appendChild(controlsBar);
                appendEarly(controlsOverlay);

                bindControlButton(controlsCenterButton,
                    toggleControlPlayback);
                bindControlButton(controlsPlayButton,
                    toggleControlPlayback);
                bindControlButton(backButton, function (event) {
                    seekControlVideo(-10, event);
                });
                bindControlButton(forwardButton, function (event) {
                    seekControlVideo(10, event);
                });
                bindControlButton(controlsFullscreenButton,
                    function (event) {
                        stopControlEvent(event);
                        setControlFullscreen(!controlFullscreenActive(),
                            'bb10-controls-button');
                        updateControlOverlay();
                    });

                controlsOverlay.addEventListener('touchstart',
                    function (event) {
                        if (event.target !== controlsOverlay)
                            return;
                        var touch = event.touches && event.touches[0];
                        controlsTapStartX = touch ? Number(touch.clientX) : 0;
                        controlsTapStartY = touch ? Number(touch.clientY) : 0;
                        controlsTapMoved = false;
                        try { event.stopPropagation(); } catch (ignore) {}
                    }, true);
                controlsOverlay.addEventListener('touchmove',
                    function (event) {
                        if (event.target !== controlsOverlay)
                            return;
                        var touch = event.touches && event.touches[0];
                        if (touch && (Math.abs(Number(touch.clientX) -
                                controlsTapStartX) > 10 ||
                                Math.abs(Number(touch.clientY) -
                                controlsTapStartY) > 10))
                            controlsTapMoved = true;
                        try { event.stopPropagation(); } catch (ignore) {}
                    }, true);
                controlsOverlay.addEventListener('touchend',
                    function (event) {
                        if (event.target !== controlsOverlay)
                            return;
                        try { event.stopPropagation(); } catch (ignore) {}
                        controlsLastTouchMs = Date.now();
                        if (controlsTapMoved)
                            return;
                        try { event.preventDefault(); } catch (ignoreAgain) {}
                        controlsState.backgroundTaps++;
                        setControlsVisible(!controlsState.overlayVisible);
                        if (controlsState.overlayVisible)
                            scheduleControlsAutoHide(controlsOwnedVideo);
                    }, true);
                controlsOverlay.addEventListener('click', function (event) {
                    if (event.target !== controlsOverlay)
                        return;
                    stopControlEvent(event);
                    if (Date.now() - controlsLastTouchMs < 650)
                        return;
                    controlsState.backgroundTaps++;
                    setControlsVisible(!controlsState.overlayVisible);
                    if (controlsState.overlayVisible)
                        scheduleControlsAutoHide(controlsOwnedVideo);
                }, false);
                documentRef.addEventListener('keydown', function (event) {
                    var key = String(event && (event.key || event.keyIdentifier)
                        || '');
                    var keyCode = Number(event && event.keyCode || 0);
                    if (controlFullscreenActive() &&
                            (key === 'Escape' || key === 'Esc' ||
                             keyCode === 27)) {
                        stopControlEvent(event);
                        setControlFullscreen(false,
                            'bb10-controls-escape');
                        updateControlOverlay();
                    }
                }, true);
                return true;
            }

            function detachControlOverlay(expectedVideo) {
                if (expectedVideo && controlsOwnedVideo !== expectedVideo)
                    return;
                cancelControlsAutoHide();
                if (controlsOverlay)
                    controlsOverlay.style.setProperty(
                        'display', 'none', 'important');
                controlsState.overlayAttached = false;
                if (controlFullscreenActive())
                    setControlFullscreen(false, 'bb10-controls-detach');
            }

            function overlapsPlayer(node, playerRect) {
                if (!playerRect || playerRect.width <= 0 ||
                        playerRect.height <= 0)
                    return false;
                var rect;
                try { rect = node.getBoundingClientRect(); }
                catch (ignoreRect) { return false; }
                if (!rect || rect.width <= 0 || rect.height <= 0 ||
                        rect.right <= playerRect.left ||
                        rect.left >= playerRect.right ||
                        rect.bottom <= playerRect.top ||
                        rect.top >= playerRect.bottom)
                    return false;
                return true;
            }

            function inspectControlTree(root, result, visited) {
                if (!root || visited.indexOf(root) >= 0)
                    return;
                visited.push(root);
                var nodes = [];
                try {
                    /* Do not scan every player descendant. Progress and
                     * thumbnail trees are large on old WebKit and are not
                     * control evidence. Include the known custom hosts only
                     * so their open shadow roots can still be inspected. */
                    nodes = root.querySelectorAll ? root.querySelectorAll(
                        'button,input,[role="button"],[role="slider"],' +
                        '.ytp-progress-bar,.ytp-scrubber-container,' +
                        '.player-progress,.scrubber,.timeline,' +
                        'ytm-custom-control,ytm-watch-player-controls,' +
                        'ytm-player-controls') : [];
                } catch (ignoreQuery) {}
                for (var index = 0; index < nodes.length; index++) {
                    var node = nodes[index];
                    var name = String(node.nodeName || '').toLowerCase();
                    var role = String(node.getAttribute &&
                        node.getAttribute('role') || '').toLowerCase();
                    var className = ' ' + String(node.className || '') + ' ';
                    var interactive = name === 'button' || name === 'input' ||
                        role === 'button' || role === 'slider';
                    var seek = role === 'slider' || name === 'input' &&
                        String(node.type || '').toLowerCase() === 'range' ||
                        / (?:ytp-progress-bar|ytp-scrubber-container|player-progress|scrubber|timeline) /.test(
                            className);
                    if (interactive)
                        result.interactive++;
                    if (seek)
                        result.seek++;
                    try {
                        if (node.shadowRoot)
                            inspectControlTree(node.shadowRoot, result, visited);
                    } catch (ignoreShadowRoot) {}
                }
            }

            function youtubeLargePlayButtonVisible(playerRect, playerRoot) {
                var button = null;
                try {
                    button = playerRoot && playerRoot.querySelector(
                        '.ytp-large-play-button');
                } catch (ignoreLargePlayQuery) {}
                if (!button || !overlapsPlayer(button, playerRect))
                    return false;
                try {
                    if (button.hasAttribute('hidden') ||
                            button.getAttribute('aria-hidden') === 'true')
                        return false;
                    var style = window.getComputedStyle ?
                        window.getComputedStyle(button) : null;
                    if (style && (style.display === 'none' ||
                            style.visibility === 'hidden' ||
                            parseFloat(style.opacity) <= 0))
                        return false;
                } catch (ignoreLargePlayStyle) {}
                return true;
            }

            function youtubeOwnControlsReady() {
                var result = {
                    interactive: 0,
                    seek: 0
                };
                var roots = [];
                var playerRect = null;
                var playerRoot = null;
                try {
                    playerRoot = documentRef.querySelector(
                        '[data-bb10-youtube-player-surface-b263="active"]');
                    if (playerRoot)
                        playerRect = playerRoot.getBoundingClientRect();
                } catch (ignorePlayerRect) {}
                var youtubeLargePlayVisible =
                    youtubeLargePlayButtonVisible(playerRect, playerRoot);
                try {
                    var desktopChrome = playerRoot &&
                        playerRoot.querySelector(
                            '.ytp-chrome-bottom,.ytp-chrome-controls');
                    if (desktopChrome)
                        roots.push(desktopChrome);
                } catch (ignoreDesktopChrome) {}
                try {
                    var mobileControls = playerRoot &&
                        playerRoot.querySelector('#player-control-container');
                    if (mobileControls)
                        roots.push(mobileControls);
                } catch (ignoreMobileControls) {}
                for (var index = 0; index < roots.length; index++)
                    inspectControlTree(roots[index], result, []);
                controlsState.youtubeInteractiveCount = result.interactive;
                controlsState.youtubeSeekCount = result.seek;
                controlsState.youtubeLargePlayVisible =
                    youtubeLargePlayVisible;
                /* A full YouTube controller has a seek surface plus a
                 * transport button. Its momentary geometry does not decide
                 * ownership: B259 anchors the control host to the player slot
                 * below, while this test decides only whether real controls
                 * exist. Four or more interactive descendants is the
                 * conservative fallback for revisions whose seek surface is
                 * hidden in a closed custom-element root. The empty WPE host
                 * has zero of both. YouTube's visible large-play button is
                 * itself a page-owned transport control, so it also selects
                 * YouTube ownership and suppresses HTMLVideoElement controls.
                 * The empty sibling control host is made hit-test transparent
                 * below so it cannot intercept this button's real click. */
                return youtubeLargePlayVisible ||
                    result.interactive > 0 && result.seek > 0 ||
                    result.interactive >= 4;
            }

            function applyOwner(video, youtubeOwnsControls) {
                if (!isYouTubePlayerVideo(video) ||
                        !video.hasAttribute(
                            'data-bb10-youtube-native-video-b263'))
                    return;
                try {
                    rememberB263VideoControls(video);
                    if (video.controls)
                        video.controls = false;
                    if (video.hasAttribute('controls'))
                        video.removeAttribute('controls');
                } catch (ignoreControlsMutation) {}
                ensureControlOverlay();
                updateControlOverlay();
            }

            function evaluateControlOwner() {
                evaluationTimer = 0;
                evaluationDueAt = 0;
                if (refreshYouTubePlaybackSurfacePolicy)
                    refreshYouTubePlaybackSurfacePolicy(
                        'adaptive-controls-evaluation');
                bindControlObservationRoot();
                var playbackState = youtubePlaybackSurfacePolicy ||
                    window.__bb10YouTubePlaybackSurfacePolicy;
                var navigationPending = !!(playbackState &&
                    playbackState.navigationPending);
                var policyRouteActive = !!(playbackState &&
                    playbackState.routeActive &&
                    !navigationPending);
                var discoveryRouteActive = !!(playbackState &&
                    playbackState.routeActive &&
                    (!navigationPending ||
                     playbackState.navigationAwaitingFreshMedia));
                var routeActive = !!(policyRouteActive &&
                    playbackState.viewport === 'visible');
                var routeKey = playbackState ?
                    String(playbackState.routeKey || '') : '';
                var selectionGeneration = playbackState ?
                    Number(playbackState.selectionGeneration || 0) : 0;
                var video = null;
                var youtubeOwnsControls = false;
                var owner = 'pending';
                var now = Date.now();
                var remainingGrace = 0;
                var newControlEpoch = false;
                try {
                    video = documentRef.querySelector(
                        'video[data-bb10-youtube-native-video-b263="active"]');
                } catch (ignoreSelectedVideo) {}
                routeActive = routeActive && !!video;
                newControlEpoch = !!(routeActive &&
                    (controlsGraceRouteKey !== routeKey ||
                     controlsGraceVideo !== video ||
                     controlsGraceSelectionGeneration !==
                        selectionGeneration ||
                     controlsGraceMediaGeneration !==
                        controlsMediaGeneration));
                bindDiscoveryObservation(!!(discoveryRouteActive &&
                    (playbackState.fullscreen ||
                     !playbackState.scrolling &&
                        Number(playbackState.scrollOffset || 0) <= 2)));
                if (!routeActive || controlsOwnedVideo &&
                        (controlsOwnedVideo !== video ||
                         controlsGraceRouteKey !== routeKey ||
                         newControlEpoch))
                    restoreYouTubeAdaptiveControls();
                controlsState.routeActive = routeActive;
                controlsState.routeKey = routeKey;
                controlsState.matchedVideos = video ? 1 : 0;

                if (!routeActive) {
                    controlsPinnedVideo = null;
                    controlsPinnedMediaGeneration = -1;
                    controlsPinnedOwner = '';
                    controlsGraceRouteKey = '';
                    controlsGraceVideo = null;
                    controlsGraceSelectionGeneration = -1;
                    controlsGraceMediaGeneration = -1;
                    controlsState.fallbackGraceUntilMs = 0;
                    controlsState.fallbackGraceRemainingMs = 0;
                    controlsState.fallbackDeferred = false;
                    controlsState.youtubeInteractiveCount = 0;
                    controlsState.youtubeSeekCount = 0;
                    controlsState.youtubeLargePlayVisible = false;
                    detachControlOverlay();
                } else {
                    if (newControlEpoch) {
                        controlsPinnedVideo = null;
                        controlsPinnedMediaGeneration = -1;
                        controlsPinnedOwner = '';
                        controlsGraceRouteKey = routeKey;
                        controlsGraceVideo = video;
                        controlsGraceSelectionGeneration =
                            selectionGeneration;
                        controlsGraceMediaGeneration =
                            controlsMediaGeneration;
                        controlsState.fallbackGraceUntilMs = now;
                    }
                    youtubeOwnsControls = false;
                    remainingGrace = 0;
                    controlsState.fallbackGraceRemainingMs = 0;
                    controlsState.fallbackDeferred = false;
                    owner = 'bb10';
                    controlsPinnedVideo = video;
                    controlsPinnedMediaGeneration = controlsMediaGeneration;
                    controlsPinnedOwner = owner;
                }
                controlsState.ownerPinned = !!(video &&
                    controlsPinnedVideo === video && controlsPinnedOwner);
                var controlHostState =
                    navigationPending ? 'pending-navigation' :
                    !routeActive ? 'inactive' :
                    owner === 'pending' ? 'pending' :
                    owner === 'bb10' ? 'bb10' :
                    controlsState.youtubeInteractiveCount > 0 ||
                    controlsState.youtubeSeekCount > 0 ?
                        'interactive' : 'empty';
                if (controlsState.owner !== owner) {
                    controlsState.owner = owner;
                    controlsState.ownerSwitches++;
                }
                controlsState.youtubeControlHostState = controlHostState;
                try {
                    documentRef.documentElement.setAttribute(
                        'data-bb10-youtube-controls-owner', owner);
                    documentRef.documentElement.setAttribute(
                        'data-bb10-youtube-control-host', controlHostState);
                } catch (ignoreOwnerMarker) {}
                if (routeActive && owner !== 'pending')
                    applyOwner(video, youtubeOwnsControls);
                if (routeActive && owner === 'pending')
                    scheduleEvaluation(Math.max(50, remainingGrace));
            }

            function scheduleEvaluation(delay) {
                var actualDelay = typeof delay === 'number' &&
                    isFinite(delay) ? Math.max(0, Math.round(delay)) : 50;
                var dueAt = Date.now() + actualDelay;
                if (evaluationTimer && evaluationDueAt <= dueAt)
                    return;
                if (evaluationTimer)
                    clearTimeout(evaluationTimer);
                evaluationDueAt = dueAt;
                evaluationTimer = setTimeout(evaluateControlOwner,
                    actualDelay);
            }

            function findControlObservationRoot() {
                try {
                    var surface = documentRef.querySelector(
                        '[data-bb10-youtube-player-surface-b263="active"]');
                    return surface && (surface.querySelector(
                        '#player-control-container,.ytp-chrome-bottom,' +
                        '.ytp-chrome-controls') || surface);
                } catch (ignoreObservationRoot) {}
                return null;
            }

            function bindDiscoveryObservation(active) {
                if (!controlsDiscoveryObserver)
                    return;
                var nextTarget = null;
                var nextSurface = null;
                if (active) {
                    try {
                        nextSurface =
                            documentRef.querySelector(
                            '[data-bb10-youtube-player-surface-b263="active"]');
                        nextTarget = nextSurface && nextSurface.parentNode ||
                            documentRef.documentElement;
                    } catch (ignoreDiscoveryTarget) {
                        nextTarget = documentRef.documentElement;
                    }
                }
                if (nextTarget === controlsDiscoveryTarget &&
                        nextSurface === controlsDiscoverySurface)
                    return;
                try { controlsDiscoveryObserver.disconnect(); }
                catch (ignoreDiscoveryDisconnect) {}
                controlsDiscoveryTarget = nextTarget;
                controlsDiscoverySurface = nextSurface;
                if (!nextTarget) {
                    controlsState.observer = 'inactive-route';
                    return;
                }
                try {
                    controlsDiscoveryObserver.observe(nextTarget, {
                        childList: true,
                        subtree: nextTarget === documentRef.documentElement
                    });
                    if (nextSurface && nextSurface !== nextTarget)
                        controlsDiscoveryObserver.observe(nextSurface, {
                            childList: true,
                            subtree: false
                        });
                    controlsState.observer = controlsObservationRoot ?
                        'player-root-local-plus-parent-discovery' :
                        'active-route-player-root-discovery';
                } catch (ignoreDiscoveryObserve) {
                    controlsDiscoveryTarget = null;
                }
            }

            function bindControlObservationRoot() {
                if (!controlsMutationObserverConstructor)
                    return;
                var nextRoot = findControlObservationRoot();
                if (nextRoot === controlsObservationRoot) {
                    if (!nextRoot)
                        controlsState.observer = 'player-root-discovery';
                    return;
                }
                if (controlsObserver) {
                    try { controlsObserver.disconnect(); }
                    catch (ignoreDisconnect) {}
                    controlsObserver = null;
                }
                controlsObservationRoot = nextRoot;
                if (!nextRoot) {
                    controlsState.observer = 'player-root-discovery';
                    return;
                }
                controlsObserver = new controlsMutationObserverConstructor(
                    scheduleEvaluation);
                controlsObserver.observe(nextRoot, {
                    childList: true,
                    subtree: true,
                    attributes: true,
                    attributeFilter: ['controls', 'class', 'hidden',
                        'aria-hidden']
                });
                controlsState.observer =
                    'player-root-local-plus-child-discovery';
            }

            function startAdaptiveControls() {
                if (controlsState.observer !== 'pending' ||
                        !documentRef.documentElement)
                    return;
                var MutationObserverConstructor = window.MutationObserver ||
                    window.WebKitMutationObserver;
                if (MutationObserverConstructor) {
                    controlsMutationObserverConstructor =
                        MutationObserverConstructor;
                    /* Structural discovery runs only on an eligible playback
                     * route. Once the selected surface exists, observe its
                     * immediate parent rather than the whole YouTube document;
                     * attribute churn remains local to the selected root. */
                    controlsDiscoveryObserver =
                        new MutationObserverConstructor(scheduleEvaluation);
                    bindControlObservationRoot();
                } else {
                    controlsFallbackTimer = setInterval(
                        evaluateControlOwner, 1000);
                    controlsState.observer = 'one-second-fallback';
                }
                evaluateControlOwner();
            }

            function handleMediaEpoch(event) {
                if (isYouTubePlayerVideo(event && event.target)) {
                    controlsMediaGeneration++;
                    controlsState.mediaGeneration =
                        controlsMediaGeneration;
                }
                scheduleEvaluation(0);
            }

            function handleControlPlaybackState(event) {
                if (!controlsOwnedVideo || event && event.target !==
                        controlsOwnedVideo)
                    return;
                updateControlOverlay();
                if (event && event.type === 'playing')
                    scheduleControlsAutoHide(controlsOwnedVideo);
                else if (event && (event.type === 'pause' ||
                        event.type === 'ended')) {
                    cancelControlsAutoHide();
                    setControlsVisible(true);
                }
            }

            var mediaEpochEvents = ['loadstart', 'emptied'];
            var mediaEvents = ['loadedmetadata', 'loadeddata', 'play',
                'playing', 'pause', 'ended'];
            scheduleYouTubeAdaptiveControls = scheduleEvaluation;
            for (var epochIndex = 0; epochIndex < mediaEpochEvents.length;
                    epochIndex++)
                documentRef.addEventListener(mediaEpochEvents[epochIndex],
                    handleMediaEpoch, true);
            for (var eventIndex = 0; eventIndex < mediaEvents.length;
                    eventIndex++) {
                documentRef.addEventListener(mediaEvents[eventIndex],
                    scheduleEvaluation, true);
                documentRef.addEventListener(mediaEvents[eventIndex],
                    handleControlPlaybackState, true);
            }
            documentRef.addEventListener('timeupdate',
                handleControlPlaybackState, true);
            documentRef.addEventListener('durationchange',
                handleControlPlaybackState, true);
            documentRef.addEventListener('yt-navigate-start', function () {
                scheduleEvaluation(0);
            }, true);
            documentRef.addEventListener('yt-navigate-finish', function () {
                scheduleEvaluation(0);
            }, true);
            window.addEventListener('popstate', function () {
                scheduleEvaluation(0);
            }, false);
            if (documentRef.readyState === 'loading')
                documentRef.addEventListener('DOMContentLoaded',
                    startAdaptiveControls, false);
            startAdaptiveControls();
        }

        if (!messageHandler) {
            var nativeState = {
                version: 2,
                backend: 'webcore-qnx-mmrenderer',
                codecPolicy: 'h264-aac-mp4-hls',
                javascriptPlaybackBridge: false,
                geometryOwner: 'texturemapper-holepunch',
                youtubeMsePolicy: 'webkit-setting-youtube-progressive-auto',
                youtubeMseCapabilityGate:
                    'youtube-progressive-document-start-before-gstreamer-gate-r2',
                youtubeMseDisabled: youtubeMseDisabled
            };
            if (isYouTubeHost) {
                youtubePlaybackSurfacePolicy =
                    installYouTubePlaybackSurfacePolicy();
                /* YouTube's current mobile shell parks the real video one
                 * full frame above its visible player slot (for example
                 * top:-270px on a 480x270 player) while switching sources.
                 * Older WebKit leaves that inline offset in place after the
                 * progressive source starts, so TextureMapper correctly
                 * reports a clipped 0x0 hole even though mm-renderer audio is
                 * playing. Keep playback and controls owned by WebCore; only
                 * put the real HTMLMediaElement back in its existing player
                 * slot so the compositor can publish visible geometry. */
                var nativeGeometryStyle =
                    documentRef.createElement('style');
                nativeGeometryStyle.id =
                    '__bb10_youtube_native_media_geometry';
                var activeSurfaceScope =
                    'html[data-bb10-youtube-playback-route="active"]' +
                    '[data-bb10-youtube-player-viewport="visible"] ';
                var layoutSurfaceScope =
                    'html[data-bb10-youtube-playback-route="active"]' +
                    '[data-bb10-youtube-player-viewport="visible"]' +
                    ':not([data-bb10-youtube-playback-kind="shorts"]) ';
                var normalLayoutSurfaceScope =
                    'html[data-bb10-youtube-playback-route="active"]' +
                    '[data-bb10-youtube-player-viewport="visible"]' +
                    '[data-bb10-youtube-player-fullscreen="false"]' +
                    ':not([data-bb10-youtube-playback-kind="shorts"]) ';
                var parkedFlowScope =
                    'html[data-bb10-youtube-playback-route="active"]' +
                    '[data-bb10-youtube-player-viewport="hidden"]' +
                    '[data-bb10-youtube-player-fullscreen="false"]' +
                    ':not([data-bb10-youtube-playback-kind="shorts"]) ';
                var selectedSurface =
                    '[data-bb10-youtube-player-surface-b263="active"]';
                var canonicalOuterSurface =
                    '[data-bb10-youtube-player-surface-b263="active"]' +
                    '[data-bb10-youtube-player-surface-b265="outer"]';
                var selectedVideo =
                    'video[data-bb10-youtube-native-video-b263="active"]';
                var fullscreenSurfaceScope =
                    'html[data-bb10-youtube-playback-route="active"]' +
                    '[data-bb10-youtube-player-viewport="visible"]' +
                    '[data-bb10-youtube-player-fullscreen="true"] ';
                var emptyControlScope =
                    'html[data-bb10-youtube-playback-route="active"]' +
                    '[data-bb10-youtube-player-viewport="visible"]' +
                    '[data-bb10-youtube-control-host="empty"] ';
                nativeGeometryStyle.textContent =
                    /* BB10_YOUTUBE_SELECTED_SURFACE_CSS_B263_R1: every rule
                     * requires the exact playback-route/root-viewport marker
                     * and the one selected player surface. Parked homepage,
                     * feed and SPA sibling videos never match these selectors. */
                    activeSurfaceScope + selectedSurface + ',' +
                    activeSurfaceScope + selectedSurface + ' #player,' +
                    activeSurfaceScope + selectedSurface + ' #movie_player,' +
                    activeSurfaceScope + selectedSurface +
                        ' .html5-video-container{' +
                    'background-color:transparent!important;' +
                    'background-image:none!important;' +
                    '}' +
                    /* Shorts retain YouTube's vertical size. The 16:9 slot and
                     * parked-offset repair apply only to nonfullscreen,
                     * non-Shorts playback surfaces at root scroll. */
                    normalLayoutSurfaceScope + canonicalOuterSurface + '{' +
                    'position:relative!important;' +
                    'width:100%!important;' +
                    'height:56.25vw!important;' +
                    'max-height:calc(100vh - 48px)!important;}' +
                    /* BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1: Mobile
                     * YouTube normally uses body[faux-fullscreen=true], while
                     * other player revisions request Fullscreen API on the
                     * container, #player or #movie_player. Old WebKit can keep
                     * the inline containing block in either path, leaving the
                     * video and YouTube's sibling control host at the old 16:9
                     * size. Expand only the active fullscreen target to the
                     * viewport; the shared inset rules below then keep the
                     * page-owned video and controls in the same geometry. */
                    activeSurfaceScope + 'body[faux-fullscreen=true] ' +
                        canonicalOuterSurface + '{' +
                    'position:fixed!important;inset:0!important;' +
                    'left:0!important;top:0!important;' +
                    'width:100vw!important;height:100vh!important;' +
                    'min-width:100vw!important;min-height:100vh!important;' +
                    'max-width:none!important;max-height:none!important;' +
                    'margin:0!important;padding:0!important;' +
                    'overflow:hidden!important;' +
                    'z-index:2147483000!important;}' +
                    /* BB10_YOUTUBE_CANONICAL_FULLSCREEN_SURFACE_B265_R3:
                     * Fullscreen state is already synchronized onto the root.
                     * Use that state to size the canonical outer slot directly
                     * instead of relying only on a transient body attribute or
                     * a pseudo-class on the nested #movie_player. */
                    fullscreenSurfaceScope + 'body{' +
                    'overflow:hidden!important;}' +
                    fullscreenSurfaceScope + canonicalOuterSurface + '{' +
                    'position:fixed!important;inset:0!important;' +
                    'left:0!important;top:0!important;' +
                    'width:100vw!important;height:100vh!important;' +
                    'min-width:100vw!important;min-height:100vh!important;' +
                    'max-width:none!important;max-height:none!important;' +
                    'margin:0!important;padding:0!important;' +
                    'overflow:hidden!important;' +
                    'transform:none!important;' +
                    'z-index:2147483000!important;}' +
                    activeSurfaceScope + selectedSurface +
                        ':-webkit-full-screen,' +
                    activeSurfaceScope + selectedSurface +
                        ' #player:-webkit-full-screen,' +
                    activeSurfaceScope + selectedSurface +
                        ' #movie_player:-webkit-full-screen{' +
                    'position:fixed!important;inset:0!important;' +
                    'left:0!important;top:0!important;' +
                    'width:100vw!important;height:100vh!important;' +
                    'max-width:none!important;max-height:none!important;' +
                    'margin:0!important;padding:0!important;' +
                    'overflow:hidden!important;}' +
                    activeSurfaceScope + selectedSurface + ':fullscreen,' +
                    activeSurfaceScope + selectedSurface +
                        ' #player:fullscreen,' +
                    activeSurfaceScope + selectedSurface +
                        ' #movie_player:fullscreen{' +
                    'position:fixed!important;inset:0!important;' +
                    'left:0!important;top:0!important;' +
                    'width:100vw!important;height:100vh!important;' +
                    'max-width:none!important;max-height:none!important;' +
                    'margin:0!important;padding:0!important;' +
                    'overflow:hidden!important;}' +
                    layoutSurfaceScope + selectedSurface + ' #player{' +
                    'position:absolute!important;inset:0!important;' +
                    'left:0!important;top:0!important;' +
                    'width:100%!important;height:100%!important;' +
                    'padding-bottom:0!important;transform:none!important;' +
                    'z-index:0!important;}' +
                    /* BB10_YOUTUBE_CONTROL_HOST_SLOT_B259_R2: The mobile
                     * control host is a sibling of absolute #player. Give the
                     * host the same containing block and stacking slot so a
                     * populated YouTube controller paints over the video,
                     * rather than at the document top or behind the native
                     * media plane. This does not create any controls. */
                    layoutSurfaceScope + selectedSurface +
                        ' #player-control-container{' +
                    'display:block!important;position:absolute!important;' +
                    'inset:0!important;left:0!important;top:0!important;' +
                    'width:100%!important;height:100%!important;' +
                    'margin:0!important;overflow:hidden!important;' +
                    'z-index:2!important;transform:none!important;}' +
                    layoutSurfaceScope + selectedSurface +
                        ' #player-control-container>' +
                    'ytm-custom-control,' +
                    layoutSurfaceScope + selectedSurface +
                        ' #player-control-container ' +
                    'ytm-watch-player-controls{' +
                    'display:block!important;position:absolute!important;' +
                    'inset:0!important;left:0!important;top:0!important;' +
                    'width:100%!important;height:100%!important;' +
                    'margin:0!important;transform:none!important;}' +
                    /* BB10_YOUTUBE_EMPTY_CONTROL_HOST_PASSTHROUGH_B259_R5:
                     * YouTube's current WPE shell creates an empty mobile
                     * control host as a sibling above #player. Its full-size
                     * box otherwise intercepts the click intended for the
                     * real .ytp-large-play-button below it. Keep YouTube's
                     * own button and thumbnail untouched; only make the
                     * proven-empty host transparent to hit testing. If the
                     * host later gains controls, the observer switches this
                     * marker to interactive and normal hit testing resumes. */
                    emptyControlScope + selectedSurface +
                        ' #player-control-container,' +
                    emptyControlScope + selectedSurface +
                        ' #player-control-container>' +
                    'ytm-custom-control,' +
                    emptyControlScope + selectedSurface +
                        ' #player-control-container ' +
                    'ytm-watch-player-controls{' +
                    'pointer-events:none!important;}' +
                    layoutSurfaceScope + selectedSurface + ' #movie_player,' +
                    layoutSurfaceScope + selectedSurface +
                        ' .html5-video-container{' +
                    'position:absolute!important;inset:0!important;' +
                    'left:0!important;top:0!important;' +
                    'width:100%!important;height:100%!important;' +
                    'transform:none!important;}' +
                    layoutSurfaceScope + selectedSurface + ' ' +
                        selectedVideo + '{' +
                    /* BB10_YOUTUBE_SELECTED_VIDEO_VISIBILITY_RECOVERY_B265_R2:
                     * B262 proved that old WebKit needs these three paint
                     * properties to bring YouTube's parked playing element
                     * back into TextureMapper. B263 removed their global
                     * form to protect home/feed. Restore them only for the
                     * exact active-route, root-viewport, selected video. */
                    'display:block!important;' +
                    'visibility:visible!important;' +
                    'opacity:1!important;' +
                    'position:absolute!important;' +
                    'inset:0!important;left:0!important;top:0!important;' +
                    'width:100%!important;height:100%!important;' +
                    'background:transparent!important;' +
                    'transform:none!important;object-fit:contain!important;' +
                    /* BB10_YOUTUBE_TAP_GEOMETRY_ISOLATION_B265_R4: the
                     * selected video is still rendered by WebCore/QNX, but
                     * touch belongs only to the stable overlay above it. */
                    'pointer-events:none!important;}' +
                    activeSurfaceScope + selectedSurface +
                        ' #movie_player.playing-mode ' +
                        '.ytp-cued-thumbnail-overlay,' +
                    activeSurfaceScope + selectedSurface +
                        ' #movie_player.playing-mode ' +
                        '.ytp-cued-thumbnail-overlay-image,' +
                    activeSurfaceScope + selectedSurface +
                        '.playing-mode .ytp-cued-thumbnail-overlay,' +
                    activeSurfaceScope + selectedSurface +
                        '.playing-mode .ytp-cued-thumbnail-overlay-image{' +
                    'background-color:transparent!important;' +
                    'background-image:none!important;' +
                    'pointer-events:none!important;}' +
                    /* When the viewport marker hides, native main.c hides the
                     * independent video plane at once. Keep the exact former
                     * player host in document flow as well so YouTube's
                     * sticky/miniplayer transform cannot cover the list. */
                    parkedFlowScope +
                        '[data-bb10-youtube-flow-surface-b263="parked"]{' +
                    'position:relative!important;left:auto!important;' +
                    'right:auto!important;top:auto!important;' +
                    'bottom:auto!important;transform:none!important;' +
                    'z-index:auto!important;}' +
                    /* Keep the canonical 16:9 slot stable while the native
                     * plane is deliberately hidden during root scrolling.
                     * This prevents the white collapsed gap and keeps the
                     * metadata/list below the player instead of under it. */
                    parkedFlowScope +
                        '[data-bb10-youtube-flow-slot-b265="parked"]{' +
                    'position:relative!important;' +
                    'height:56.25vw!important;' +
                    'max-height:calc(100vh - 48px)!important;' +
                    'overflow:hidden!important;' +
                    'transform:none!important;' +
                    'background:#000!important;}';
                if (!appendEarly(nativeGeometryStyle)) {
                    setTimeout(function () {
                        appendEarly(nativeGeometryStyle);
                    }, 0);
                }
                nativeState.youtubeGeometryPolicy =
                    'canonical-outer-route-viewport-native-underlay-b265-r4';
                nativeState.youtubeControlsPolicy =
                    'active-route-bb10-dom-controls-b265-r4';
                installYouTubeAdaptiveVideoControls();
            }
            window.__bb10WebCoreNativeMedia = nativeState;
            window.__bb10NativeMediaBridge = nativeState;
            return;
        }
        var originalCreateElement = documentRef.createElement;
        var CONTROL_HEIGHT = 44;
        var states = [];
        var active = null;
        var updateTimer = 0;
        var scrollSettleTimer = 0;
        var scrollHidden = false;
        var youtubeTimer = 0;
        var youtubeNavigationTimer = 0;
        var autoplayTimer = 0;
        var youtubeRouteKey = '';
        var youtubeResourceFloorMs = 0;
        var youtubeRejectedUrls = {};
        var youtubeNavigationPending = false;
        var youtubeDiscoveryPass = 0;
        var autoplaySmoke = /(?:[?&#])bb10_media_autoplay=1(?:&|$)/.test(
            String(location.search || '') + String(location.hash || ''));
        var fullscreenSmoke = /(?:[?&#])bb10_media_fullscreen=1(?:&|$)/.test(
            String(location.search || '') + String(location.hash || ''));
        var bridge = {
            version: 1,
            backend: messageHandler ? 'qnx-mmrenderer' : 'unavailable',
            codecPolicy: 'h264-aac-mp4-hls',
            playing: false,
            fullscreen: false,
            error: '',
            videoCount: 0,
            lastRect: null,
            scrollPolicy: 'hide-until-settled',
            scrollSettleMs: 80,
            scrollHidden: false,
            youtubeRoute: 'none',
            youtubeRouteEligible: false
        };
        window.__bb10NativeMediaBridge = bridge;
        youtubeRouteKey = youtubeRouteIdentity();
        bridge.youtubeRoute = youtubeRouteKey || 'none';
        bridge.youtubeRouteEligible = !!youtubeRouteKey;

        /* The legacy message-handler path consumes the same document-start
         * result. Keep this diagnostic state for old BAR comparisons without
         * reapplying the capability mutation. */
        if (isYouTubeHost) {
            bridge.youtubeMsePolicy = 'progressive-native';
            bridge.youtubeMseDisabled = youtubeMseDisabled;
        }

        function post(parts) {
            if (!messageHandler)
                return false;
            try {
                messageHandler.postMessage(parts.join('|'));
                return true;
            } catch (error) {
                bridge.error = String(error && error.message || error).slice(0, 120);
                return false;
            }
        }

        function youtubeRouteIdentity() {
            var identity;
            if (!isYouTubeHost)
                return '';
            identity = youtubePlaybackIdentity();
            return identity.kind === 'inactive' ? '' : identity.key;
        }

        function nodeConnected(node) {
            try {
                return !!(node && documentRef.documentElement &&
                    documentRef.documentElement.contains(node));
            } catch (ignore) {
                return false;
            }
        }

        function youtubePlayerContainer(video) {
            var selectors = ['#player-container-id', 'ytm-player',
                '.player-container', '#player'];
            for (var i = 0; i < selectors.length; i++) {
                try {
                    var candidate = documentRef.querySelector(selectors[i]);
                    if (candidate && candidate.contains(video))
                        return candidate;
                } catch (ignore) {}
            }
            return null;
        }

        function youtubeVideoCandidate() {
            var videos;
            var selected = null;
            var selectedScore = -1;
            if (!isYouTubeHost || !youtubeRouteKey ||
                    youtubeNavigationPending)
                return null;
            if (active && active.routeKey === youtubeRouteKey &&
                    nodeConnected(active.video))
                return active.video;
            try { videos = documentRef.querySelectorAll('video'); }
            catch (ignore) { return null; }
            for (var i = 0; i < videos.length; i++) {
                var video = videos[i];
                var score = 0;
                var rect;
                var source = '';
                if (!nodeConnected(video))
                    continue;
                if (youtubePlayerContainer(video))
                    score += 1000000000;
                try {
                    source = String(video.currentSrc ||
                        video.getAttribute('data-bb10-native-src') ||
                        video.getAttribute('src') || '');
                } catch (ignore) {}
                if (/(^|\.)googlevideo\.com(?:[\/:]|$)/i.test(source))
                    score += 100000000;
                try {
                    rect = video.getBoundingClientRect();
                    if (rect && rect.width >= 64 && rect.height >= 64 &&
                            rect.bottom > 0 && rect.right > 0 &&
                            rect.top < window.innerHeight &&
                            rect.left < window.innerWidth)
                        score += Math.min(10000000,
                            Math.round(rect.width * rect.height));
                } catch (ignore) {}
                if (score > selectedScore) {
                    selected = video;
                    selectedScore = score;
                }
            }
            return selectedScore > 0 ? selected : null;
        }

        function rememberRejectedYouTubeUrls() {
            var videos;
            youtubeRejectedUrls = {};
            function remember(value) {
                var prepared;
                if (!value)
                    return;
                try {
                    var source = new URL(String(value), location.href);
                    if (!/(^|\.)googlevideo\.com$/i.test(source.hostname))
                        return;
                    prepared = prepareObservedGoogleVideoUrl(source);
                    if (prepared)
                        youtubeRejectedUrls[prepared] = true;
                } catch (ignore) {}
            }
            for (var i = 0; i < states.length; i++) {
                remember(states[i].url);
                try {
                    remember(states[i].video.currentSrc);
                    remember(states[i].video.getAttribute(
                        'data-bb10-native-src'));
                } catch (ignore) {}
            }
            try {
                videos = documentRef.querySelectorAll('video');
                for (var pass = 0; pass < videos.length; pass++) {
                    remember(videos[pass].currentSrc);
                    remember(videos[pass].getAttribute(
                        'data-bb10-native-src'));
                }
            } catch (ignore) {}
        }

        function restoreOwnProperty(target, name, descriptor) {
            try {
                if (descriptor)
                    Object.defineProperty(target, name, descriptor);
                else
                    delete target[name];
            } catch (ignore) {}
        }

        function restoreAttribute(target, name, value) {
            try {
                if (value === null)
                    target.removeAttribute(name);
                else
                    target.setAttribute(name, value);
            } catch (ignore) {}
        }

        function cleanupState(state) {
            if (!state)
                return;
            try {
                if (state.videoClickHandler)
                    state.video.removeEventListener('click',
                        state.videoClickHandler, false);
                if (state.playButton && state.playButtonHandler)
                    state.playButton.removeEventListener('click',
                        state.playButtonHandler, true);
                if (state.fullButton && state.fullButtonHandler)
                    state.fullButton.removeEventListener('click',
                        state.fullButtonHandler, true);
                if (state.controls && state.controls.parentNode)
                    state.controls.parentNode.removeChild(state.controls);
                restoreAttribute(state.video, 'data-bb10-media-ready',
                    state.previousReady);
                restoreAttribute(state.video, 'data-bb10-media-fullscreen',
                    state.previousFullscreen);
                restoreAttribute(state.video, 'data-bb10-native-src',
                    state.previousNativeSrc);
                state.video.style.backgroundImage =
                    state.previousBackgroundImage;
            } catch (ignore) {}
            restoreOwnProperty(state.video, 'canPlayType',
                state.canPlayTypeDescriptor);
            restoreOwnProperty(state.video, 'play', state.playDescriptor);
            restoreOwnProperty(state.video, 'pause', state.pauseDescriptor);
            var index = states.indexOf(state);
            if (index >= 0)
                states.splice(index, 1);
        }

        function resetMediaBridge(reason) {
            post(['v1', 'stop']);
            if (scrollSettleTimer) {
                clearTimeout(scrollSettleTimer);
                scrollSettleTimer = 0;
            }
            scrollHidden = false;
            for (var i = states.length - 1; i >= 0; i--)
                cleanupState(states[i]);
            active = null;
            bridge.playing = false;
            bridge.fullscreen = false;
            bridge.videoCount = 0;
            bridge.lastRect = null;
            bridge.scrollHidden = false;
            bridge.stopReason = String(reason || 'reset').slice(0, 80);
        }

        function syncYouTubeRoute(reason) {
            var nextRoute;
            if (!isYouTubeHost)
                return false;
            nextRoute = youtubeRouteIdentity();
            if (nextRoute === youtubeRouteKey)
                return false;
            rememberRejectedYouTubeUrls();
            resetMediaBridge('youtube-route-' + String(reason || 'change'));
            youtubeRouteKey = nextRoute;
            youtubeNavigationPending = false;
            youtubeDiscoveryPass = 0;
            try {
                youtubeResourceFloorMs = Math.max(0,
                    Number(window.performance &&
                        window.performance.now ?
                        window.performance.now() : 0) - 5);
            } catch (ignore) {
                youtubeResourceFloorMs = 0;
            }
            bridge.youtubeRoute = youtubeRouteKey || 'none';
            bridge.youtubeRouteEligible = !!youtubeRouteKey;
            bridge.youtubeDirectFormat = false;
            bridge.youtubeUrlSource = '';
            bridge.youtubeItag = '';
            return true;
        }

        function pruneStates() {
            for (var i = states.length - 1; i >= 0; i--) {
                if (nodeConnected(states[i].video))
                    continue;
                if (active === states[i]) {
                    post(['v1', 'stop']);
                    active = null;
                    bridge.playing = false;
                    bridge.fullscreen = false;
                    bridge.lastRect = null;
                }
                cleanupState(states[i]);
            }
            bridge.videoCount = states.length;
        }

        function beginYouTubeNavigation() {
            var nextRoute;
            if (!isYouTubeHost)
                return;
            nextRoute = youtubeRouteIdentity();
            if (nextRoute === youtubeRouteKey)
                return;
            youtubeNavigationPending = true;
            bridge.youtubeRouteEligible = false;
            post(['v1', 'stop']);
            if (active)
                publishRect(active, 'rect', false);
            if (youtubeNavigationTimer)
                clearTimeout(youtubeNavigationTimer);
            youtubeNavigationTimer = setTimeout(function () {
                youtubeNavigationTimer = 0;
                finishYouTubeNavigation('timeout');
            }, 2000);
        }

        function finishYouTubeNavigation(reason) {
            if (!isYouTubeHost)
                return;
            if (youtubeNavigationTimer) {
                clearTimeout(youtubeNavigationTimer);
                youtubeNavigationTimer = 0;
            }
            youtubeNavigationPending = false;
            syncYouTubeRoute(reason);
            bridge.youtubeRouteEligible = !!youtubeRouteKey;
            pruneStates();
            scan(documentRef);
            updateYouTubeSource();
        }

        function installYouTubeRouteHooks() {
            if (!isYouTubeHost)
                return;
            ['pushState', 'replaceState'].forEach(function (name) {
                try {
                    var original = window.history && window.history[name];
                    if (typeof original !== 'function')
                        return;
                    window.history[name] = function () {
                        var result = original.apply(this, arguments);
                        setTimeout(function () {
                            finishYouTubeNavigation('history-' + name);
                        }, 0);
                        return result;
                    };
                } catch (ignore) {}
            });
            documentRef.addEventListener('yt-navigate-start',
                beginYouTubeNavigation, true);
            documentRef.addEventListener('yt-navigate-finish', function () {
                finishYouTubeNavigation('yt-finish');
            }, true);
            window.addEventListener('popstate', function () {
                finishYouTubeNavigation('popstate');
            }, false);
            window.addEventListener('hashchange', function () {
                finishYouTubeNavigation('hashchange');
            }, false);
        }

        function mediaCanPlay(type) {
            var value = String(type || '').toLowerCase();
            if (/^(video|audio)\/mp4(?:;|$)/.test(value) &&
                    (!/codecs=/.test(value) ||
                     /avc1|avc3|mp4a/.test(value)) &&
                    !/vp0?9|av01|opus/.test(value))
                return 'probably';
            if (/application\/(?:vnd\.apple\.mpegurl|x-mpegurl)/.test(value) ||
                    /video\/mp2t/.test(value))
                return 'maybe';
            return '';
        }

        function resolveUrl(video) {
            var candidates = [];
            var source;
            var i;
            try { candidates.push(video.getAttribute('data-bb10-native-src')); } catch (ignore) {}
            try { candidates.push(video.currentSrc); } catch (ignore) {}
            try { candidates.push(video.getAttribute('src')); } catch (ignore) {}
            try { candidates.push(video.getAttribute('data-src')); } catch (ignore) {}
            try {
                source = video.querySelectorAll('source');
                for (i = 0; i < source.length; i++)
                    candidates.push(source[i].src || source[i].getAttribute('src'));
            } catch (ignore) {}
            for (i = 0; i < candidates.length; i++) {
                if (!candidates[i])
                    continue;
                try {
                    var resolved = new URL(String(candidates[i]), location.href).href;
                    if (/^https?:\/\//i.test(resolved))
                        return resolved;
                } catch (ignore) {}
            }
            return '';
        }

        function dispatch(video, name) {
            try {
                var event = documentRef.createEvent('Event');
                event.initEvent(name, false, false);
                video.dispatchEvent(event);
            } catch (ignore) {}
        }

        function stateFor(video) {
            for (var i = 0; i < states.length; i++) {
                if (states[i].video === video)
                    return states[i];
            }
            return null;
        }

        function setStatus(state, text) {
            state.status = text;
            if (state.label)
                state.label.textContent = text;
            if (state.playButton)
                state.playButton.textContent = state.playing ? '\u275a\u275a' : '\u25b6';
        }

        function stateEligible(state) {
            if (!state || !nodeConnected(state.video))
                return false;
            if (!isYouTubeHost)
                return true;
            return !youtubeNavigationPending && !!youtubeRouteKey &&
                state.routeKey === youtubeRouteKey;
        }

        function youtubePlayerRect(fallbackRect) {
            var selectors = ['#player-container-id', 'ytm-player',
                '.player-container', '#player'];
            var viewportWidth = Math.max(1, Math.round(window.innerWidth || 1));
            var viewportHeight = Math.max(1, Math.round(window.innerHeight || 1));
            var i;
            if (!youtubeRouteKey || youtubeNavigationPending) {
                bridge.youtubeGeometrySource = 'inactive-route';
                return { left: 0, top: 0, width: 0, height: 0 };
            }
            for (i = 0; i < selectors.length; i++) {
                try {
                    var candidate = documentRef.querySelector(selectors[i]);
                    var candidateRect = candidate &&
                        candidate.getBoundingClientRect();
                    if (candidateRect && candidateRect.width >= 64 &&
                            candidateRect.height >= 64 &&
                            candidateRect.bottom > 0 &&
                            candidateRect.top < viewportHeight) {
                        bridge.youtubeGeometrySource = selectors[i];
                        return candidateRect;
                    }
                } catch (ignore) {}
            }
            if (!fallbackRect || fallbackRect.width < 64 ||
                    fallbackRect.height < 64) {
                bridge.youtubeGeometrySource = 'viewport-16x9';
                return {
                    left: 0,
                    top: 0,
                    width: viewportWidth,
                    height: Math.min(viewportHeight,
                        Math.round(viewportWidth * 9 / 16))
                };
            }
            return fallbackRect;
        }

        function rectFor(state) {
            var rect;
            if (!stateEligible(state))
                rect = { left: 0, top: 0, width: 0, height: 0 };
            else
                rect = state.fullscreen ? {
                left: 0,
                top: 0,
                width: window.innerWidth,
                height: window.innerHeight
                } : state.video.getBoundingClientRect();
            if (!state.fullscreen &&
                    isYouTubeHost && stateEligible(state) &&
                    (!rect || rect.width < 64 || rect.height < 64))
                rect = youtubePlayerRect(rect);
            var viewportWidth = Math.max(1, Math.round(window.innerWidth || 1));
            var viewportHeight = Math.max(1, Math.round(window.innerHeight || 1));
            var left = Math.round(rect.left || 0);
            var top = Math.round(rect.top || 0);
            var width = Math.max(0, Math.round(rect.width || 0));
            var fullHeight = Math.max(0, Math.round(rect.height || 0));
            var controlHeight = Math.min(CONTROL_HEIGHT,
                Math.max(0, fullHeight - 24));
            return {
                left: left,
                top: top,
                width: width,
                height: Math.max(0, fullHeight - controlHeight),
                fullHeight: fullHeight,
                controlHeight: controlHeight,
                viewportWidth: viewportWidth,
                viewportHeight: viewportHeight,
                visible: width >= 64 && fullHeight >= 64 &&
                    left < viewportWidth && top < viewportHeight &&
                    left + width > 0 && top + fullHeight > 0
            };
        }

        function updateControls(state, rect) {
            if (!state.controls)
                return;
            if (!stateEligible(state) || !rect.visible ||
                    (scrollHidden && state === active &&
                    !state.fullscreen)) {
                state.controls.style.display = 'none';
                return;
            }
            state.controls.style.display = 'flex';
            state.controls.style.left = Math.max(0, rect.left) + 'px';
            state.controls.style.top = Math.max(0,
                Math.min(rect.viewportHeight - rect.controlHeight,
                    rect.top + rect.fullHeight - rect.controlHeight)) + 'px';
            state.controls.style.width = Math.max(96,
                Math.min(rect.width, rect.viewportWidth - Math.max(0, rect.left))) + 'px';
            state.controls.style.height = rect.controlHeight + 'px';
        }

        function publishRect(state, action, visibleOverride) {
            if (!state)
                return false;
            var rect = rectFor(state);
            var nativeVisible = stateEligible(state) && rect.visible &&
                visibleOverride !== false;
            bridge.lastRect = rect;
            bridge.scrollHidden = scrollHidden;
            updateControls(state, rect);
            return post([
                'v1', action || 'rect',
                Math.round(rect.left), Math.round(rect.top),
                Math.round(rect.width), Math.round(rect.height),
                rect.viewportWidth, rect.viewportHeight,
                nativeVisible ? 1 : 0,
                state.fullscreen ? 1 : 0
            ]);
        }

        function play(state) {
            if (!stateEligible(state)) {
                bridge.error = 'inactive-media-route';
                post(['v1', 'stop']);
                return window.Promise ? window.Promise.resolve() : undefined;
            }
            var url = resolveUrl(state.video);
            var rect;
            if (!url) {
                setStatus(state, '직접 MP4/HLS 주소 없음');
                bridge.error = 'no-direct-media-url';
                dispatch(state.video, 'error');
                return window.Promise ? window.Promise.reject(
                    new Error('No direct media URL')) : undefined;
            }
            if (active && active !== state) {
                active.playing = false;
                setStatus(active, '정지');
            }
            active = state;
            state.url = url;
            rect = rectFor(state);
            bridge.lastRect = rect;
            updateControls(state, rect);
            state.playing = true;
            bridge.playing = true;
            bridge.fullscreen = state.fullscreen;
            setStatus(state, '불러오는 중');
            if (!post([
                    'v1', 'play', encodeURIComponent(url),
                    Math.round(rect.left), Math.round(rect.top),
                    Math.round(rect.width), Math.round(rect.height),
                    rect.viewportWidth, rect.viewportHeight,
                    rect.visible ? 1 : 0,
                    state.fullscreen ? 1 : 0
                ])) {
                state.playing = false;
                bridge.playing = false;
                setStatus(state, '네이티브 재생기 없음');
            } else {
                dispatch(state.video, 'loadstart');
                dispatch(state.video, 'play');
            }
            return window.Promise ? window.Promise.resolve() : undefined;
        }

        function pause(state) {
            if (!state || active !== state)
                return;
            state.playing = false;
            bridge.playing = false;
            setStatus(state, '일시정지');
            post(['v1', 'pause']);
            publishRect(state, 'rect', false);
            dispatch(state.video, 'pause');
        }

        function toggleFullscreen(state) {
            if (!state)
                return;
            state.fullscreen = !state.fullscreen;
            if (state.fullscreen && scrollHidden) {
                scrollHidden = false;
                bridge.scrollHidden = false;
                if (scrollSettleTimer) {
                    clearTimeout(scrollSettleTimer);
                    scrollSettleTimer = 0;
                }
            }
            bridge.fullscreen = state.fullscreen;
            if (state.fullscreen) {
                state.video.setAttribute('data-bb10-media-fullscreen', '1');
                if (state.fullButton)
                    state.fullButton.textContent = '\u2715';
            } else {
                state.video.removeAttribute('data-bb10-media-fullscreen');
                if (state.fullButton)
                    state.fullButton.textContent = '\u26f6';
            }
            publishRect(state, state.fullscreen ? 'fullscreen' : 'inline');
        }

        function installStyle() {
            if (documentRef.getElementById('__bb10_native_media_style'))
                return;
            var style = originalCreateElement.call(documentRef, 'style');
            style.id = '__bb10_native_media_style';
            style.textContent =
                'video[data-bb10-media-ready="1"]{display:block!important;width:100%!important;max-width:100%!important;min-height:180px!important;background:#000 center/contain no-repeat!important;box-sizing:border-box!important;}' +
                'video[data-bb10-media-fullscreen="1"]{position:fixed!important;left:0!important;top:0!important;width:100vw!important;height:100vh!important;margin:0!important;z-index:2147483000!important;background:#000!important;}' +
                '.__bb10_media_controls{position:fixed!important;display:none;align-items:center;gap:6px;padding:4px 6px!important;box-sizing:border-box!important;background:rgba(8,12,18,.96)!important;color:#fff!important;z-index:2147483646!important;font:14px Arial,sans-serif!important;pointer-events:auto!important;}' +
                '.__bb10_media_controls button{height:34px!important;min-width:42px!important;margin:0!important;padding:0 8px!important;border:1px solid #61758c!important;border-radius:4px!important;background:#24364b!important;color:#fff!important;font:17px Arial,sans-serif!important;}' +
                '.__bb10_media_controls span{flex:1!important;overflow:hidden!important;white-space:nowrap!important;text-overflow:ellipsis!important;}';
            appendEarly(style);
        }

        function setup(video) {
            var state;
            var controls;
            var playButton;
            var label;
            var fullButton;
            if (!video || stateFor(video))
                return video;
            if (isYouTubeHost) {
                var selectedVideo = youtubeVideoCandidate();
                if (!youtubeRouteKey || youtubeNavigationPending ||
                        !nodeConnected(video) || selectedVideo !== video)
                    return video;
            }
            state = {
                video: video,
                controls: null,
                playButton: null,
                label: null,
                fullButton: null,
                playing: false,
                fullscreen: false,
                status: '재생',
                routeKey: isYouTubeHost ? youtubeRouteKey : '',
                previousReady: null,
                previousFullscreen: null,
                previousNativeSrc: null,
                previousBackgroundImage: '',
                canPlayTypeDescriptor: null,
                playDescriptor: null,
                pauseDescriptor: null,
                playButtonHandler: null,
                fullButtonHandler: null,
                videoClickHandler: null
            };
            try {
                state.previousReady = video.getAttribute(
                    'data-bb10-media-ready');
                state.previousFullscreen = video.getAttribute(
                    'data-bb10-media-fullscreen');
                state.previousNativeSrc = video.getAttribute(
                    'data-bb10-native-src');
                state.previousBackgroundImage =
                    String(video.style.backgroundImage || '');
                state.canPlayTypeDescriptor =
                    Object.getOwnPropertyDescriptor(video, 'canPlayType');
                state.playDescriptor =
                    Object.getOwnPropertyDescriptor(video, 'play');
                state.pauseDescriptor =
                    Object.getOwnPropertyDescriptor(video, 'pause');
            } catch (ignore) {}
            states.push(state);
            bridge.videoCount = states.length;
            try {
                video.setAttribute('data-bb10-media-ready', '1');
                var poster = video.getAttribute('poster');
                if (poster)
                    video.style.backgroundImage = 'url("' +
                        String(new URL(poster, location.href).href).replace(/"/g, '%22') + '")';
            } catch (ignore) {}
            controls = originalCreateElement.call(documentRef, 'div');
            controls.className = '__bb10_media_controls';
            playButton = originalCreateElement.call(documentRef, 'button');
            playButton.type = 'button';
            playButton.textContent = '\u25b6';
            label = originalCreateElement.call(documentRef, 'span');
            label.textContent = '재생';
            fullButton = originalCreateElement.call(documentRef, 'button');
            fullButton.type = 'button';
            fullButton.textContent = '\u26f6';
            controls.appendChild(playButton);
            controls.appendChild(label);
            controls.appendChild(fullButton);
            appendEarly(controls);
            state.controls = controls;
            state.playButton = playButton;
            state.label = label;
            state.fullButton = fullButton;
            state.playButtonHandler = function (event) {
                event.preventDefault();
                event.stopPropagation();
                if (state.playing)
                    pause(state);
                else
                    play(state);
            };
            playButton.addEventListener('click',
                state.playButtonHandler, true);
            state.fullButtonHandler = function (event) {
                event.preventDefault();
                event.stopPropagation();
                toggleFullscreen(state);
            };
            fullButton.addEventListener('click',
                state.fullButtonHandler, true);
            try {
                Object.defineProperty(video, 'canPlayType', {
                    configurable: true,
                    value: mediaCanPlay
                });
            } catch (ignore) {}
            try {
                Object.defineProperty(video, 'play', {
                    configurable: true,
                    value: function () { return play(state); }
                });
                Object.defineProperty(video, 'pause', {
                    configurable: true,
                    value: function () { pause(state); }
                });
            } catch (ignore) {}
            state.videoClickHandler = function () {
                if (!state.playing)
                    play(state);
            };
            video.addEventListener('click', state.videoClickHandler, false);
            publishRect(state, 'rect');
            return video;
        }

        function scan(root) {
            var videos;
            var i;
            try {
                if (isYouTubeHost) {
                    syncYouTubeRoute('scan');
                    pruneStates();
                    if (!youtubeRouteKey || youtubeNavigationPending)
                        return;
                    var selected = youtubeVideoCandidate();
                    if (selected)
                        setup(selected);
                    return;
                }
                if (root && String(root.tagName || '').toLowerCase() === 'video')
                    setup(root);
                videos = (root || documentRef).querySelectorAll('video');
                for (i = 0; i < videos.length; i++)
                    setup(videos[i]);
            } catch (ignore) {}
        }

        function flushGeometryUpdate() {
            updateTimer = 0;
            for (var i = 0; i < states.length; i++)
                updateControls(states[i], rectFor(states[i]));
            if (active)
                publishRect(active, 'rect',
                    scrollHidden && !active.fullscreen ? false : undefined);
        }

        function scheduleUpdate() {
            if (updateTimer)
                return;
            if (typeof window.requestAnimationFrame === 'function')
                updateTimer = window.requestAnimationFrame(flushGeometryUpdate);
            else
                updateTimer = setTimeout(flushGeometryUpdate, 16);
        }

        function scheduleScrollUpdate() {
            if (active && !active.fullscreen) {
                if (!scrollHidden) {
                    scrollHidden = true;
                    bridge.scrollHidden = true;
                    /* A QNX mm-renderer Screen window is not part of the WPE
                     * layer tree. Hide it before the compositor advances so
                     * a stale native frame never slides over the DOM poster. */
                    publishRect(active, 'rect', false);
                }
                if (scrollSettleTimer)
                    clearTimeout(scrollSettleTimer);
                scrollSettleTimer = setTimeout(function () {
                    scrollSettleTimer = 0;
                    scrollHidden = false;
                    bridge.scrollHidden = false;
                    scheduleUpdate();
                }, bridge.scrollSettleMs);
            }
            scheduleUpdate();
        }

        function installConstructorSurfaces() {
            var sampleVideo = originalCreateElement.call(documentRef, 'video');
            var sampleAudio = originalCreateElement.call(documentRef, 'audio');
            var plain = originalCreateElement.call(documentRef, 'div');
            var videoPrototype = Object.getPrototypeOf(sampleVideo);
            var mediaPrototype = videoPrototype && Object.getPrototypeOf(videoPrototype);
            var audioPrototype = Object.getPrototypeOf(sampleAudio);
            function validVideo(Constructor) {
                try {
                    return typeof Constructor === 'function' &&
                        sampleVideo instanceof Constructor &&
                        !(sampleAudio instanceof Constructor) &&
                        !(plain instanceof Constructor);
                } catch (ignore) { return false; }
            }
            function validMedia(Constructor) {
                try {
                    return typeof Constructor === 'function' &&
                        sampleVideo instanceof Constructor &&
                        sampleAudio instanceof Constructor &&
                        !(plain instanceof Constructor);
                } catch (ignore) { return false; }
            }
            if (!validVideo(window.HTMLVideoElement)) {
                var VideoConstructor = function HTMLVideoElement() {
                    throw new TypeError('Illegal constructor');
                };
                VideoConstructor.prototype = videoPrototype ||
                    (window.HTMLElement && window.HTMLElement.prototype) || {};
                try { Object.defineProperty(window, 'HTMLVideoElement', {
                    configurable: true, writable: true, value: VideoConstructor
                }); } catch (ignore) {}
            }
            if (!validMedia(window.HTMLMediaElement)) {
                var MediaConstructor = function HTMLMediaElement() {
                    throw new TypeError('Illegal constructor');
                };
                MediaConstructor.prototype = mediaPrototype ||
                    (window.HTMLElement && window.HTMLElement.prototype) || {};
                try { Object.defineProperty(window, 'HTMLMediaElement', {
                    configurable: true, writable: true, value: MediaConstructor
                }); } catch (ignore) {}
            }
            if (typeof window.Audio !== 'function') {
                var AudioConstructor = function Audio(source) {
                    var element = originalCreateElement.call(documentRef, 'audio');
                    if (source !== undefined && source !== null)
                        element.src = String(source);
                    return element;
                };
                AudioConstructor.prototype = audioPrototype ||
                    (window.HTMLElement && window.HTMLElement.prototype) || {};
                try { Object.defineProperty(window, 'Audio', {
                    configurable: true, writable: true, value: AudioConstructor
                }); } catch (ignore) {}
            }
            try {
                var codecPrototype = validMedia(window.HTMLMediaElement) ?
                    window.HTMLMediaElement.prototype :
                    (validVideo(window.HTMLVideoElement) ?
                        window.HTMLVideoElement.prototype : null);
                if (codecPrototype)
                    Object.defineProperty(codecPrototype, 'canPlayType', {
                        configurable: true, writable: true, value: mediaCanPlay
                    });
            } catch (ignore) {}
            documentRef.createElement = function (name, options) {
                var element = originalCreateElement.call(this, name, options);
                if (String(name || '').toLowerCase() === 'video') {
                    if (isYouTubeHost)
                        setTimeout(function () { scan(documentRef); }, 0);
                    else
                        setTimeout(function () { setup(element); }, 0);
                }
                return element;
            };
        }

        function youtubeInitialDirectUrl() {
            var response = window.ytInitialPlayerResponse;
            var formats;
            var i;
            try {
                formats = response && response.streamingData &&
                    response.streamingData.formats;
                if (!formats)
                    return '';
                for (i = 0; i < formats.length; i++) {
                    if (formats[i].url &&
                            /video\/mp4/i.test(String(formats[i].mimeType || '')) &&
                            /avc1/i.test(String(formats[i].mimeType || '')) &&
                            /mp4a/i.test(String(formats[i].mimeType || '')))
                        return compactGoogleVideoUrl(formats[i].url);
                }
            } catch (ignore) {}
            return '';
        }

        function youtubeObservedDirectUrl() {
            var candidates = [];
            var entries;
            var selected = '';
            var selectedItag = '';
            var i;

            if (!youtubeRouteKey || youtubeNavigationPending)
                return '';
            try {
                var candidateVideo = youtubeVideoCandidate();
                if (candidateVideo)
                    candidates.push(candidateVideo.currentSrc);
            } catch (ignore) {}
            try {
                entries = window.performance &&
                    window.performance.getEntriesByType ?
                    window.performance.getEntriesByType('resource') : [];
                for (i = entries.length - 1; i >= 0; i--) {
                    var entry = entries[i];
                    if (!entry || (youtubeResourceFloorMs > 0 &&
                            Number(entry.startTime || 0) <
                                youtubeResourceFloorMs))
                        continue;
                    candidates.push(entry.name);
                }
            } catch (ignore) {}
            bridge.youtubeObservedCandidates = candidates.length;
            for (i = 0; i < candidates.length; i++) {
                var source;
                var itag;
                var mime;
                var prepared;
                if (!candidates[i] || !/^https?:\/\//i.test(candidates[i]))
                    continue;
                try {
                    source = new URL(String(candidates[i]), location.href);
                    if (!/(^|\.)googlevideo\.com$/i.test(source.hostname))
                        continue;
                    itag = String(source.searchParams.get('itag') || '');
                    mime = String(source.searchParams.get('mime') || '');
                    if (itag !== '18' && itag !== '22' &&
                            !(/video\/mp4/i.test(mime) &&
                              /avc1/i.test(mime) && /mp4a/i.test(mime)))
                        continue;
                    prepared = prepareObservedGoogleVideoUrl(source);
                    if (!prepared || youtubeRejectedUrls[prepared])
                        continue;
                    if (itag === '18') {
                        selected = prepared;
                        selectedItag = itag;
                        break;
                    }
                    if (!selected) {
                        selected = prepared;
                        selectedItag = itag || 'combined-mp4';
                    }
                } catch (ignore) {}
            }
            if (selected) {
                bridge.youtubeUrlSource = 'observed-resource';
                bridge.youtubeItag = selectedItag;
            }
            return selected;
        }

        function prepareObservedGoogleVideoUrl(value) {
            var source;
            var signed = {};
            var signedLists = ['sparams', 'lsparams'];
            var transient = ['range', 'rn', 'rbuf'];
            var i;
            var j;
            try {
                source = value instanceof URL ? value :
                    new URL(String(value || ''), location.href);
                for (i = 0; i < signedLists.length; i++) {
                    var list = String(source.searchParams.get(
                        signedLists[i]) || '').split(',');
                    for (j = 0; j < list.length; j++)
                        signed[list[j]] = true;
                }
                for (i = 0; i < transient.length; i++) {
                    if (!signed[transient[i]])
                        source.searchParams.delete(transient[i]);
                }
                return source.href;
            } catch (ignore) {
                return '';
            }
        }

        function youtubeDirectUrl() {
            var observed = youtubeObservedDirectUrl();
            if (observed)
                return observed;
            /* Initial player-response URLs can contain an untransformed
             * throttling signature. They are useful as capability evidence,
             * but must not be sent to the native downloader before WebKit's
             * player has emitted a successfully requested resource URL. */
            bridge.youtubeInitialDirectFormat = !!youtubeInitialDirectUrl();
            return '';
        }

        function compactGoogleVideoUrl(value) {
            var source;
            var target;
            var required = {};
            var signedLists = ['sparams', 'lsparams'];
            var always = ['sparams', 'lsparams', 'sig', 'signature', 'lsig',
                'sp', 'n', 'range', 'cpn', 'pot'];
            var i;
            var j;
            try {
                source = new URL(String(value || ''), location.href);
                if (!/(^|\.)googlevideo\.com$/i.test(source.hostname) ||
                        !source.searchParams)
                    return String(value || '');
                for (i = 0; i < signedLists.length; i++) {
                    var list = String(source.searchParams.get(
                        signedLists[i]) || '').split(',');
                    for (j = 0; j < list.length; j++) {
                        if (/^[A-Za-z0-9_.-]{1,64}$/.test(list[j]))
                            required[list[j]] = true;
                    }
                }
                for (i = 0; i < always.length; i++)
                    required[always[i]] = true;
                target = new URL(source.origin + source.pathname);
                Object.keys(required).forEach(function (name) {
                    var values = source.searchParams.getAll(name);
                    for (var pass = 0; pass < values.length; pass++)
                        target.searchParams.append(name, values[pass]);
                });
                /* Preserve unknown future contracts unless compaction is
                 * material; signed and link-signature parameters stay intact. */
                return target.href.length + 32 < source.href.length ?
                    target.href : source.href;
            } catch (ignore) {
                return String(value || '');
            }
        }

        function updateYouTubeSource() {
            if (!isYouTubeHost || !youtubeRouteKey ||
                    youtubeNavigationPending)
                return;
            var url = youtubeDirectUrl();
            var video = youtubeVideoCandidate();
            if (!url)
                return;
            if (!video)
                return;
            video.setAttribute('data-bb10-native-src', url);
            setup(video);
            bridge.youtubeDirectFormat = true;
        }

        bridge.nativeEvent = function (name, detail) {
            if (!active)
                return;
            if (name === 'playing') {
                if (!stateEligible(active)) {
                    resetMediaBridge('native-playing-ineligible');
                    return;
                }
                active.playing = true;
                bridge.playing = true;
                setStatus(active, '재생 중');
                dispatch(active.video, 'playing');
                dispatch(active.video, 'canplay');
            } else if (name === 'paused') {
                active.playing = false;
                bridge.playing = false;
                setStatus(active, '일시정지');
                publishRect(active, 'rect', false);
                dispatch(active.video, 'pause');
            } else if (name === 'ended') {
                active.playing = false;
                bridge.playing = false;
                setStatus(active, '재생 완료');
                publishRect(active, 'rect', false);
                dispatch(active.video, 'ended');
            } else if (name === 'error') {
                active.playing = false;
                bridge.playing = false;
                bridge.error = String(detail || 'native-error').slice(0, 80);
                setStatus(active, '재생 오류');
                publishRect(active, 'rect', false);
                dispatch(active.video, 'error');
            }
        };

        installStyle();
        installConstructorSurfaces();
        installYouTubeRouteHooks();
        scan(documentRef);
        post(['v1', 'probe', states.length, autoplaySmoke ? 1 : 0,
            documentRef.readyState]);
        if (window.MutationObserver && documentRef.documentElement) {
            new MutationObserver(function (records) {
                if (isYouTubeHost) {
                    syncYouTubeRoute('mutation');
                    pruneStates();
                    if (youtubeRouteKey && !youtubeNavigationPending &&
                            (!active || !bridge.youtubeDirectFormat)) {
                        scan(documentRef);
                        updateYouTubeSource();
                    }
                    return;
                }
                for (var i = 0; i < records.length; i++) {
                    for (var j = 0; records[i].addedNodes &&
                            j < records[i].addedNodes.length; j++)
                        scan(records[i].addedNodes[j]);
                }
            }).observe(documentRef.documentElement,
                { childList: true, subtree: true });
        }
        window.addEventListener('scroll', scheduleScrollUpdate, true);
        window.addEventListener('resize', scheduleUpdate, false);
        documentRef.addEventListener('visibilitychange', function () {
            if (documentRef.hidden && active)
                pause(active);
        }, false);
        if (isYouTubeHost) {
            youtubeTimer = setInterval(function () {
                var routeChanged = syncYouTubeRoute('poll');
                pruneStates();
                if (!youtubeRouteKey || youtubeNavigationPending)
                    return;
                if (!routeChanged && bridge.youtubeDirectFormat && active)
                    return;
                if (!routeChanged && youtubeDiscoveryPass >= 120 && !active)
                    return;
                youtubeDiscoveryPass++;
                scan(documentRef);
                updateYouTubeSource();
            }, 1000);
        }
        if (autoplaySmoke) {
            var autoplayPass = 0;
            bridge.autoplaySmoke = true;
            autoplayTimer = setInterval(function () {
                autoplayPass++;
                if (documentRef.readyState !== 'complete' && autoplayPass < 160)
                    return;
                scan(documentRef);
                updateYouTubeSource();
                if (autoplayPass === 160 || autoplayPass === 200)
                    post(['v1', 'probe', states.length, 1,
                        documentRef.readyState]);
                for (var i = 0; i < states.length; i++) {
                    if (resolveUrl(states[i].video)) {
                        var selected = states[i];
                        clearInterval(autoplayTimer);
                        autoplayTimer = 0;
                        try { selected.video.scrollIntoView(true); } catch (ignore) {}
                        setTimeout(function () {
                            if (fullscreenSmoke)
                                toggleFullscreen(selected);
                            play(selected);
                        }, 350);
                        return;
                    }
                }
                if (autoplayPass >= 200) {
                    clearInterval(autoplayTimer);
                    autoplayTimer = 0;
                    bridge.error = 'autoplay-smoke-no-direct-url';
                }
            }, 250);
        }
        bridge.scan = function () { scan(documentRef); updateYouTubeSource(); };
        /* BB10_BROWSER_INTEGRATION_LEGACY_BB10MEDIA_END_B261_R1 */
    }

    installNativeMediaBridge();
}());
