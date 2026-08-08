(function () {
    'use strict';

    if (window.top !== window ||
            !/(^|\.)(youtube\.com|youtu\.be)$/i.test(location.hostname))
        return;

    var bypass = /(?:^|[?&])bb10_e23_mse=1(?:&|$)/.test(
        String(location.search || '').replace(/^\?/, ''));
    var names = ['MediaSource', 'WebKitMediaSource', 'ManagedMediaSource'];
    var disabled = 0;

    if (!bypass) {
        names.forEach(function (name) {
            try {
                if (typeof window[name] === 'undefined')
                    return;
                Object.defineProperty(window, name, {
                    configurable: true,
                    writable: true,
                    value: undefined
                });
                if (typeof window[name] === 'undefined')
                    disabled++;
            } catch (error) {
                try {
                    window[name] = undefined;
                    if (typeof window[name] === 'undefined')
                        disabled++;
                } catch (ignored) { }
            }
        });
    }

    try {
        Object.defineProperty(window, '__bb10E23YouTubeMediaPolicy', {
            configurable: false,
            enumerable: false,
            writable: false,
            value: {
                version: 1,
                mode: bypass ? 'mse-control' : 'progressive-h264-aac',
                mediaSourceDisabled: disabled,
                htmlMediaElementMethods: 'unchanged',
                controls: 'site-owned',
                geometry: 'site-owned'
            }
        });
    } catch (ignoredPolicyMarker) { }
    try {
        console.log('BB10_E23_YOUTUBE_POLICY mode=' +
            (bypass ? 'mse-control' : 'progressive-h264-aac') +
            ' mediasource_disabled=' + disabled +
            ' html_media_element=unchanged controls=site-owned');
    } catch (ignoredConsole) { }
}());
