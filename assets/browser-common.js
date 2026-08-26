(function () {
    'use strict';

    var documentRef = document;

    function appendEarly(node) {
        var parent = documentRef.documentElement || documentRef.head ||
            documentRef.body;
        if (parent) {
            parent.appendChild(node);
            return true;
        }
        return false;
    }

    /* BB10_BROWSER_COMMON_PROGRESSIVE_WHITE_B262_R1
     * BB10_BROWSER_COMMON_READY_PAINT_B272_R6 */
    (function installProgressiveWhiteBootstrap() {
        if (documentRef.getElementById('__bb10_progressive_white'))
            return;
        var style = documentRef.createElement('style');
        style.id = '__bb10_progressive_white';
        style.textContent =
            'html{background-color:#fff!important;}' +
            'body{background-color:#fff!important;}';
        if (!appendEarly(style))
            setTimeout(function () { appendEarly(style); }, 0);
        var state = {
            version: 3,
            ready: false,
            reason: 'waiting',
            readyAtMs: 0
        };
        var observer = null;
        var started = Date.now();
        var loadingReadyBinding = null;
        var sentLoadingReadyTokens = Object.create(null);
        window.__bb10ProgressiveWhite = state;

        function installPaintProbe() {
            var probe = documentRef.createElement('div'), root =
                documentRef.body || documentRef.documentElement;
            if (!root) return; probe.id = '__bb10_p';
            probe.style.cssText =
                'position:fixed;right:0;bottom:0;width:1px;height:1px;' +
                'background:#fff;opacity:.01;pointer-events:none;' +
                'transform:translateZ(0)';
            root.appendChild(probe);
            void probe.offsetWidth; probe.style.opacity = '.02';
            setTimeout(function () {
                if (probe.parentNode) probe.parentNode.removeChild(probe);
            }, 2000);
        }

        function postLoadingReady() {
            if (!state.ready || !loadingReadyBinding)
                return;
            var binding = loadingReadyBinding;
            var token = String(binding.token);
            if (sentLoadingReadyTokens[token])
                return;
            try {
                var webkit = window.webkit;
                var handlers = webkit && webkit.messageHandlers;
                var handler = handlers && handlers.bb10LoadingReady;
                if (!handler || typeof handler.postMessage !== 'function')
                    return;
                handler.postMessage(JSON.stringify({
                    schema: 'bb10-loading-ready-v1',
                    navigationGeneration: binding.navigationGeneration,
                    coverGeneration: binding.coverGeneration,
                    token: String(token)
                }));
                sentLoadingReadyTokens[token] = true;
            } catch (ignorePost) {}
        }

        window.__bb10BindLoadingReady = function (
                navigationGeneration, coverGeneration, token) {
            loadingReadyBinding = {
                navigationGeneration: Number(navigationGeneration) >>> 0,
                coverGeneration: Number(coverGeneration) >>> 0,
                token: String(token)
            };
            postLoadingReady();
            if (state.ready) installPaintProbe();
            return true;
        };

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
            style.textContent = 'html{background-color:#fff!important;}';
            if (observer) {
                try { observer.disconnect(); } catch (ignore) {}
                observer = null;
            }
            postLoadingReady();
            installPaintProbe();
        }

        function markReady(reason) {
            if (state.ready || state.reason === 'paint-pending')
                return;
            state.reason = 'paint-pending';
            if (window.requestAnimationFrame) {
                requestAnimationFrame(function () {
                    requestAnimationFrame(function () { finishReady(reason); });
                });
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
            for (var index = 0; index < records.length && budget.left > 0;
                    index++) {
                var added = records[index].addedNodes;
                for (var addedIndex = 0; added && addedIndex < added.length &&
                        budget.left > 0; addedIndex++) {
                    if (pageOwnedNode(added[addedIndex], budget)) {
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
        window.addEventListener('load', function () {
            markReady('load');
        }, false);
        if (documentRef.body &&
                pageOwnedNode(documentRef.body, { left: 32 }))
            markReady('visual-existing');
        setTimeout(function () { markReady('20s-white-fallback'); }, 20000);
    }());

    /* BB10_BROWSER_COMMON_NATIVE_STATE_B262_R1: publish the no-JavaScript-
     * bridge WebCore ownership marker on every ordinary top document. The
     * YouTube-only bundle replaces this object with its detailed policy after
     * applying the document-start MSE gate and fullscreen state observer. */
    if (window.top === window &&
            window.__bb10GStreamerDOMMedia !== true &&
            !window.__bb10WebCoreNativeMedia) {
        var nativeState = {
            version: 2,
            backend: 'webcore-qnx-mmrenderer',
            codecPolicy: 'h264-aac-mp4-hls',
            javascriptPlaybackBridge: false,
            geometryOwner: 'texturemapper-holepunch',
            youtubeMsePolicy: 'webkit-setting-youtube-progressive-auto',
            youtubeMseCapabilityGate:
                'youtube-progressive-document-start-before-gstreamer-gate-r2',
            youtubeMseDisabled: 0
        };
        window.__bb10WebCoreNativeMedia = nativeState;
        window.__bb10NativeMediaBridge = nativeState;
    }
}());
