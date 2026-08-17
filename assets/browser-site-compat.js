(function () {
    'use strict';

    var documentRef = document;
    var hostName = String(location.hostname || '').toLowerCase();

    function appendEarly(node) {
        var parent = documentRef.documentElement || documentRef.head ||
            documentRef.body;
        if (parent) {
            parent.appendChild(node);
            return true;
        }
        return false;
    }

    /* BB10_BROWSER_SITE_COMPAT_B262_R1: the native URL allowlist avoids even
     * parsing this file elsewhere; retain runtime hostname guards as the
     * second boundary against redirects and future pattern changes. */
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
    }());

    function isSlackHost(value) {
        return value === 'slack.com' || /(^|\.)slack\.com$/.test(value);
    }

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
}());
