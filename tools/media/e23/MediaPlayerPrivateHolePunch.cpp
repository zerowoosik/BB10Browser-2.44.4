/*
 * Copyright (C) 2019 Igalia S.L
 * Copyright (C) 2019 Metrological Group B.V.
 * Copyright (C) 2026 BB10Browser44 contributors
 *
 * This library is free software; you can redistribute it and/or
 * modify it under the terms of the GNU Library General Public
 * License as published by the Free Software Foundation; either
 * version 2 of the License, or (at your option) any later version.
 */

#include "config.h"
#include "MediaPlayerPrivateHolePunch.h"

#if USE(EXTERNAL_HOLEPUNCH)

#include "MediaPlayer.h"
#include "TextureMapperPlatformLayerBuffer.h"
#include "TextureMapperPlatformLayerProxyGL.h"
#include <wtf/NeverDestroyed.h>

#if USE(QNX_OPENMAX_VIDEO)
#include <epoxy/egl.h>
#include <epoxy/gl.h>
#include <OMXAL/OpenMAXAL.h>
#include <OMXAL/OpenMAXAL_Android.h>
#include <OMXAL/OpenMAXAL_QNX.h>
#include <algorithm>
#include <atomic>
#include <cerrno>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fcntl.h>
#include <limits>
#include <screen/screen.h>
#include <unistd.h>
#include <wtf/ThreadSafeRefCounted.h>
#endif

namespace WebCore {

static const FloatSize defaultVideoSize(720, 720);

#if USE(QNX_OPENMAX_VIDEO)

static const char qnxOpenMAXVideoContract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23|contract=v1|"
    "html-media-element=webcore|decoder=openmaxal-h264|audio=openmaxal-aac|"
    "render=screen-nv12-eglimage-external-oes-texturemapper|"
    "clock=openmax-position|pts=microseconds|target-max=720x720|"
    "target-fps=60|javascript-playback-bridge=off|screen-overlay=off";

static const char qnxOpenMAXRoutingR2Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_ROUTING_E23_R2|contract=v1|"
    "empty-mime=direct-file-http-mp4|typed=h264-aac-mp4|"
    "mse-stream-non-mp4=gstreamer-fallback";

static const char qnxOpenMAXReadyR3Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_READY_E23_R3|contract=v1|"
    "empty-player=no-engine-poison|new-load=clear-attempted-engines|"
    "preload=auto-start|prepare-to-play=download-start|"
    "ready=session-created|play=html-media-element-owned";

static const char qnxOpenMAXFrameSyncR5Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5|contract=v1|"
    "frame-sync=finish-flush-none-runtime|default=finish|"
    "player-repaint=on-off-runtime|default-repaint=on|"
    "metrics=decoded-scheduled-uploaded-late-coalesced";

static const char qnxOpenMAXCompositorPumpR6Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6|contract=v1|"
    "pending=single-post|again=latest-frame|timer=no-restart|"
    "runtime=guarded-legacy|default=guarded|"
    "metrics=posts-callbacks-callback-us";

static const char qnxOpenMAXPTSClockR7Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7|contract=v1|"
    "clock=pts-openmax-queue-runtime|default=pts|"
    "position-period=0-250-runtime|default=0|"
    "poll-ms=1-2-4-8-16-runtime|default=4|"
    "window=grouped-standalone-runtime|default=grouped|"
    "eos=null-buffer-item|metrics=queue-position-first-frame-poll";

static const char qnxOpenMAXCompositorPriorityR8Contract[]
    __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8|contract=v1|"
    "timer-priority=-10|scope=platform-layer-update|pump=guarded|"
    "metrics=compositor-queue-wait-total-max-samples";

static const char qnxOpenMAXHeartbeatR9Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9|contract=v1|"
    "compositor-heartbeat=poll-ms|empty-callback=delayed-rearm|"
    "main-poll-priority=-10|stop=pause-hidden-eos-teardown|"
    "metrics=heartbeat-posts-empty-callbacks";

using CreateImageProc = EGLImageKHR (*)(
    EGLDisplay, EGLContext, EGLenum, EGLClientBuffer, const EGLint*);
using DestroyImageProc = EGLBoolean (*)(EGLDisplay, EGLImageKHR);
using ImageTargetTextureProc = void (*)(GLenum, GLeglImageOES);

enum class QNXOpenMAXFrameSyncMode : uint8_t {
    Finish,
    Flush,
    None,
};

static QNXOpenMAXFrameSyncMode qnxOpenMAXFrameSyncMode()
{
    static QNXOpenMAXFrameSyncMode mode = [] {
        const char* value = std::getenv("BB10_WPE_E23_FRAME_SYNC");
        if (value && !std::strcmp(value, "flush"))
            return QNXOpenMAXFrameSyncMode::Flush;
        if (value && !std::strcmp(value, "none"))
            return QNXOpenMAXFrameSyncMode::None;
        return QNXOpenMAXFrameSyncMode::Finish;
    }();
    return mode;
}

static const char* qnxOpenMAXFrameSyncName()
{
    switch (qnxOpenMAXFrameSyncMode()) {
    case QNXOpenMAXFrameSyncMode::Finish:
        return "finish";
    case QNXOpenMAXFrameSyncMode::Flush:
        return "flush";
    case QNXOpenMAXFrameSyncMode::None:
        return "none";
    }
    return "finish";
}

static bool qnxOpenMAXPlayerRepaintEnabled()
{
    static bool enabled = [] {
        const char* value = std::getenv("BB10_WPE_E23_PLAYER_REPAINT");
        return !value || std::strcmp(value, "0");
    }();
    return enabled;
}

static bool qnxOpenMAXCompositorPumpEnabled()
{
    static bool enabled = [] {
        const char* value = std::getenv("BB10_WPE_E23_COMPOSITOR_PUMP");
        return !value || (std::strcmp(value, "legacy")
            && std::strcmp(value, "0"));
    }();
    return enabled;
}

static const char* qnxOpenMAXCompositorPumpName()
{
    return qnxOpenMAXCompositorPumpEnabled() ? "guarded" : "legacy";
}

enum class QNXOpenMAXClockMode : uint8_t {
    PTS,
    OpenMAX,
    Queue,
};

static QNXOpenMAXClockMode qnxOpenMAXClockMode()
{
    static QNXOpenMAXClockMode mode = [] {
        const char* value = std::getenv("BB10_WPE_E23_CLOCK_MODE");
        if (value && !std::strcmp(value, "openmax"))
            return QNXOpenMAXClockMode::OpenMAX;
        if (value && !std::strcmp(value, "queue"))
            return QNXOpenMAXClockMode::Queue;
        return QNXOpenMAXClockMode::PTS;
    }();
    return mode;
}

static const char* qnxOpenMAXClockModeName()
{
    switch (qnxOpenMAXClockMode()) {
    case QNXOpenMAXClockMode::PTS:
        return "pts";
    case QNXOpenMAXClockMode::OpenMAX:
        return "openmax";
    case QNXOpenMAXClockMode::Queue:
        return "queue";
    }
    return "pts";
}

static unsigned qnxOpenMAXUnsignedEnvironment(const char* name,
    unsigned fallback, unsigned minimum, unsigned maximum)
{
    const char* value = std::getenv(name);
    if (!value || !value[0])
        return fallback;
    char* end = nullptr;
    unsigned long parsed = std::strtoul(value, &end, 10);
    if (end == value || *end || parsed < minimum || parsed > maximum)
        return fallback;
    return static_cast<unsigned>(parsed);
}

static unsigned qnxOpenMAXPositionPeriodMS()
{
    static unsigned value = qnxOpenMAXUnsignedEnvironment(
        "BB10_WPE_E23_POSITION_PERIOD_MS", 0, 0, 250);
    return value;
}

static unsigned qnxOpenMAXPollIntervalMS()
{
    static unsigned value = [] {
        unsigned parsed = qnxOpenMAXUnsignedEnvironment(
            "BB10_WPE_E23_POLL_MS", 4, 1, 16);
        switch (parsed) {
        case 1:
        case 2:
        case 4:
        case 8:
        case 16:
            return parsed;
        default:
            return 4U;
        }
    }();
    return value;
}

static unsigned qnxOpenMAXMaximumLatenessMS()
{
    static unsigned value = qnxOpenMAXUnsignedEnvironment(
        "BB10_WPE_E23_MAX_LATENESS_MS", 50, 16, 250);
    return value;
}

static bool qnxOpenMAXStandaloneWindowEnabled()
{
    static bool enabled = [] {
        const char* value = std::getenv("BB10_WPE_E23_WINDOW_MODE");
        return value && !std::strcmp(value, "standalone");
    }();
    return enabled;
}

static const char* qnxOpenMAXWindowModeName()
{
    return qnxOpenMAXStandaloneWindowEnabled() ? "standalone" : "grouped";
}

static uint64_t qnxOpenMAXElapsedUS(
    std::chrono::steady_clock::time_point started)
{
    return static_cast<uint64_t>(std::chrono::duration_cast<
        std::chrono::microseconds>(
        std::chrono::steady_clock::now() - started).count());
}

static uint64_t qnxOpenMAXSteadyUS()
{
    return static_cast<uint64_t>(std::chrono::duration_cast<
        std::chrono::microseconds>(
        std::chrono::steady_clock::now().time_since_epoch()).count());
}

static bool xaSucceeded(XAresult result, const char* operation)
{
    if (result == XA_RESULT_SUCCESS)
        return true;
    std::fprintf(stderr,
        "BB10_QNX_OPENMAX_E23 stage=%s status=fail result=0x%08x\n",
        operation, static_cast<unsigned>(result));
    std::fflush(stderr);
    return false;
}

class QNXOpenMAXSession final
    : public ThreadSafeRefCounted<QNXOpenMAXSession> {
public:
    static RefPtr<QNXOpenMAXSession> create(const CString& inputURI)
    {
        auto session = adoptRef(*new QNXOpenMAXSession);
        if (!session->initialize(inputURI))
            return nullptr;
        return session;
    }

    ~QNXOpenMAXSession()
    {
        detachCallback();
        if (m_play)
            (void)(*m_play)->SetPlayState(m_play, XA_PLAYSTATE_STOPPED);
        if (m_playerObject)
            (*m_playerObject)->Destroy(m_playerObject);
        if (m_outputMixObject)
            (*m_outputMixObject)->Destroy(m_outputMixObject);
        if (m_engineObject)
            (*m_engineObject)->Destroy(m_engineObject);
        if (m_decoderWindow)
            (void)screen_destroy_window(m_decoderWindow);
        if (m_screenContext)
            (void)screen_destroy_context(m_screenContext);
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23_R7 stage=session-destroy status=pass returned=%llu queue_gets=%llu queue_null=%llu queue_us=%llu position_calls=%llu position_us=%llu duration_calls=%llu duration_us=%llu\n",
            static_cast<unsigned long long>(m_returnedFrames.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_queueGetCalls.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_queueNullGets.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_queueGetUS.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_positionCalls.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_positionUS.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_durationCalls.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_durationUS.load(
                std::memory_order_relaxed)));
        std::fflush(stderr);
    }

    screen_context_t screenContext() const { return m_screenContext; }

    XAQNXBufferItem* takeFrame()
    {
        auto started = std::chrono::steady_clock::now();
        Locker locker { m_interfaceLock };
        if (!m_videoQueue)
            return nullptr;
        auto* item = (*m_videoQueue)->Get(m_videoQueue);
        m_queueGetCalls.fetch_add(1, std::memory_order_relaxed);
        m_queueGetUS.fetch_add(qnxOpenMAXElapsedUS(started),
            std::memory_order_relaxed);
        if (!item)
            m_queueNullGets.fetch_add(1, std::memory_order_relaxed);
        return item;
    }

    void returnFrame(XAQNXBufferItem* item)
    {
        if (!item)
            return;
        Locker locker { m_interfaceLock };
        if (m_videoQueue
            && (*m_videoQueue)->Done(m_videoQueue, item) == XA_RESULT_SUCCESS)
            m_returnedFrames.fetch_add(1, std::memory_order_relaxed);
    }

    bool play()
    {
        Locker locker { m_interfaceLock };
        if (!m_play)
            return false;
        m_ended.store(false, std::memory_order_release);
        return xaSucceeded((*m_play)->SetPlayState(m_play,
            XA_PLAYSTATE_PLAYING), "set-playing");
    }

    bool pause()
    {
        Locker locker { m_interfaceLock };
        return m_play && xaSucceeded((*m_play)->SetPlayState(m_play,
            XA_PLAYSTATE_PAUSED), "set-paused");
    }

    bool seek(double seconds)
    {
        Locker locker { m_interfaceLock };
        if (!m_seek)
            return false;
        auto milliseconds = static_cast<XAmillisecond>(
            std::max(0.0, seconds) * 1000.0);
        m_ended.store(false, std::memory_order_release);
        return xaSucceeded((*m_seek)->SetPosition(m_seek, milliseconds,
            XA_SEEKMODE_ACCURATE), "seek");
    }

    double positionSeconds()
    {
        auto started = std::chrono::steady_clock::now();
        Locker locker { m_interfaceLock };
        XAmillisecond value = XA_TIME_UNKNOWN;
        XAresult result = m_play
            ? (*m_play)->GetPosition(m_play, &value)
            : XA_RESULT_PRECONDITIONS_VIOLATED;
        m_positionCalls.fetch_add(1, std::memory_order_relaxed);
        m_positionUS.fetch_add(qnxOpenMAXElapsedUS(started),
            std::memory_order_relaxed);
        if (result != XA_RESULT_SUCCESS || value == XA_TIME_UNKNOWN)
            return -1;
        return static_cast<double>(value) / 1000.0;
    }

    double durationSeconds()
    {
        auto started = std::chrono::steady_clock::now();
        Locker locker { m_interfaceLock };
        XAmillisecond value = XA_TIME_UNKNOWN;
        XAresult result = m_play
            ? (*m_play)->GetDuration(m_play, &value)
            : XA_RESULT_PRECONDITIONS_VIOLATED;
        m_durationCalls.fetch_add(1, std::memory_order_relaxed);
        m_durationUS.fetch_add(qnxOpenMAXElapsedUS(started),
            std::memory_order_relaxed);
        if (result != XA_RESULT_SUCCESS || value == XA_TIME_UNKNOWN)
            return 0;
        return static_cast<double>(value) / 1000.0;
    }

    bool setVolume(float volume, bool muted)
    {
        Locker locker { m_interfaceLock };
        if (!m_volume)
            return false;
        float clamped = std::clamp(volume, 0.0f, 1.0f);
        XAmillibel level = clamped <= 0.00001f ? -9600
            : static_cast<XAmillibel>(std::max(-9600.0,
                2000.0 * std::log10(static_cast<double>(clamped))));
        bool volumeSet = (*m_volume)->SetVolumeLevel(m_volume, level)
            == XA_RESULT_SUCCESS;
        bool muteSet = (*m_volume)->SetMute(m_volume,
            muted ? XA_BOOLEAN_TRUE : XA_BOOLEAN_FALSE) == XA_RESULT_SUCCESS;
        return volumeSet && muteSet;
    }

    bool ended() const { return m_ended.load(std::memory_order_acquire); }
    bool takeStalled()
    {
        return m_stalled.exchange(false, std::memory_order_acq_rel);
    }

    void detachCallback()
    {
        m_acceptCallbacks.store(false, std::memory_order_release);
        {
            Locker locker { m_interfaceLock };
            if (m_play) {
                (void)(*m_play)->SetCallbackEventsMask(m_play, 0);
                (void)(*m_play)->RegisterCallback(m_play, nullptr, nullptr);
            }
        }
        // RegisterCallback(nullptr) prevents new callbacks. Taking this lock
        // also waits for a callback that had already entered before teardown.
        Locker callbackLocker { m_callbackLock };
    }

private:
    QNXOpenMAXSession() = default;

    static void XAAPIENTRY playCallback(XAPlayItf, void* context,
        XAuint32 event)
    {
        auto* session = static_cast<QNXOpenMAXSession*>(context);
        if (!session)
            return;
        Locker locker { session->m_callbackLock };
        if (!session->m_acceptCallbacks.load(
                std::memory_order_acquire))
            return;
        if (event & XA_PLAYEVENT_HEADATEND)
            session->m_ended.store(true, std::memory_order_release);
        if (event & XA_PLAYEVENT_HEADSTALLED)
            session->m_stalled.store(true, std::memory_order_release);
    }

    bool initialize(const CString& inputURI)
    {
        const char* windowGroup = std::getenv("BB10_WPE_WINDOW_GROUP");
        bool standaloneWindow = qnxOpenMAXStandaloneWindowEnabled();
        int usage = SCREEN_USAGE_VIDEO | SCREEN_USAGE_NATIVE
            | SCREEN_USAGE_OPENGL_ES2;
        int format = SCREEN_FORMAT_NV12;
        int bufferSize[2] = { 720, 720 };
        int visible = 0;
        int zOrder = -10;
        XADataLocator_URI uriLocator { };
        XADataFormat_MIME mimeFormat { };
        XADataSource dataSource { };
        XADataLocator_OutputMix audioLocator { };
        XADataSink audioSink { };
        XADataLocator_QNXScreenBufferQueue videoLocator { };
        XADataSink videoSink { };
        XAInterfaceID interfaces[4] = {
            XA_IID_PLAY, XA_IID_QNXVIDEOBUFFERQUEUESINK,
            XA_IID_SEEK, XA_IID_VOLUME
        };
        XAboolean required[4] = {
            XA_BOOLEAN_TRUE, XA_BOOLEAN_TRUE,
            XA_BOOLEAN_FALSE, XA_BOOLEAN_FALSE
        };
        XAEngineItf engine = nullptr;

        if (inputURI.isNull() || !inputURI.length()
            || (!standaloneWindow && (!windowGroup || !windowGroup[0])))
            return false;
        m_inputURI = inputURI;
        int windowResult = screen_create_context(&m_screenContext,
            SCREEN_APPLICATION_CONTEXT);
        if (!windowResult) {
            windowResult = standaloneWindow
                ? screen_create_window(&m_decoderWindow, m_screenContext)
                : screen_create_window_type(&m_decoderWindow,
                    m_screenContext, SCREEN_CHILD_WINDOW);
        }
        if (windowResult
            || (!standaloneWindow
                && screen_join_window_group(m_decoderWindow, windowGroup))
            || screen_set_window_property_iv(m_decoderWindow,
                SCREEN_PROPERTY_USAGE, &usage)
            || screen_set_window_property_iv(m_decoderWindow,
                SCREEN_PROPERTY_FORMAT, &format)
            || screen_set_window_property_iv(m_decoderWindow,
                SCREEN_PROPERTY_BUFFER_SIZE, bufferSize)
            || screen_set_window_property_iv(m_decoderWindow,
                SCREEN_PROPERTY_VISIBLE, &visible)
            || screen_set_window_property_iv(m_decoderWindow,
                SCREEN_PROPERTY_ZORDER, &zOrder)) {
            std::fprintf(stderr,
                "BB10_QNX_OPENMAX_E23 stage=screen-setup status=fail errno=%d\n",
                errno);
            return false;
        }

        if (!xaSucceeded(xaCreateEngine(&m_engineObject, 0, nullptr, 0,
                nullptr, nullptr), "create-engine")
            || !xaSucceeded((*m_engineObject)->Realize(m_engineObject,
                XA_BOOLEAN_FALSE), "realize-engine")
            || !xaSucceeded((*m_engineObject)->GetInterface(m_engineObject,
                XA_IID_ENGINE, &engine), "get-engine")
            || !xaSucceeded((*engine)->CreateOutputMix(engine,
                &m_outputMixObject, 0, nullptr, nullptr),
                "create-output-mix")
            || !xaSucceeded((*m_outputMixObject)->Realize(m_outputMixObject,
                XA_BOOLEAN_FALSE), "realize-output-mix"))
            return false;

        uriLocator.locatorType = XA_DATALOCATOR_URI;
        uriLocator.pURI = reinterpret_cast<const XAchar*>(m_inputURI.data());
        mimeFormat.formatType = XA_DATAFORMAT_MIME;
        mimeFormat.pMimeType = reinterpret_cast<const XAchar*>("video/mp4");
        mimeFormat.containerType = XA_CONTAINERTYPE_MP4;
        dataSource.pLocator = &uriLocator;
        dataSource.pFormat = &mimeFormat;

        audioLocator.locatorType = XA_DATALOCATOR_OUTPUTMIX;
        audioLocator.outputMix = m_outputMixObject;
        audioSink.pLocator = &audioLocator;
        videoLocator.locatorType = XAQ_DATALOCATOR_SCREENBUFFERQUEUE;
        videoLocator.hWindowContext =
            reinterpret_cast<XANativeHandle>(m_screenContext);
        videoLocator.hWindow = reinterpret_cast<XANativeHandle>(
            m_decoderWindow);
        videoSink.pLocator = &videoLocator;

        if (!xaSucceeded((*engine)->CreateMediaPlayer(engine,
                &m_playerObject, &dataSource, nullptr, &audioSink, &videoSink,
                nullptr, nullptr, 4, interfaces, required),
                "create-media-player")
            || !xaSucceeded((*m_playerObject)->Realize(m_playerObject,
                XA_BOOLEAN_FALSE), "realize-media-player")
            || !xaSucceeded((*m_playerObject)->GetInterface(m_playerObject,
                XA_IID_PLAY, &m_play), "get-play")
            || !xaSucceeded((*m_playerObject)->GetInterface(m_playerObject,
                XA_IID_QNXVIDEOBUFFERQUEUESINK, &m_videoQueue),
                "get-video-queue"))
            return false;

        (void)(*m_playerObject)->GetInterface(m_playerObject, XA_IID_SEEK,
            &m_seek);
        (void)(*m_playerObject)->GetInterface(m_playerObject, XA_IID_VOLUME,
            &m_volume);
        m_acceptCallbacks.store(true, std::memory_order_release);
        if (!xaSucceeded((*m_play)->RegisterCallback(m_play, playCallback,
                this), "register-play-callback")
            || !xaSucceeded((*m_play)->SetCallbackEventsMask(m_play,
                XA_PLAYEVENT_HEADATEND | XA_PLAYEVENT_HEADSTALLED
                    | XA_PLAYEVENT_DURATIONUPDATED),
                "set-play-callback-mask"))
            return false;
        unsigned positionPeriodMS = qnxOpenMAXPositionPeriodMS();
        XAresult positionPeriodResult = XA_RESULT_SUCCESS;
        if (positionPeriodMS) {
            positionPeriodResult = (*m_play)->SetPositionUpdatePeriod(m_play,
                positionPeriodMS);
        }
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23_R7 stage=session-create status=pass seek=%d volume=%d clock=%s poll_ms=%u position_period_ms=%u position_period_result=0x%08x max_lateness_ms=%u window=%s uri=%s\n",
            m_seek ? 1 : 0, m_volume ? 1 : 0,
            qnxOpenMAXClockModeName(), qnxOpenMAXPollIntervalMS(),
            positionPeriodMS, static_cast<unsigned>(positionPeriodResult),
            qnxOpenMAXMaximumLatenessMS(), qnxOpenMAXWindowModeName(),
            m_inputURI.data());
        std::fflush(stderr);
        return true;
    }

    CString m_inputURI;
    screen_context_t m_screenContext { nullptr };
    screen_window_t m_decoderWindow { nullptr };
    XAObjectItf m_engineObject { nullptr };
    XAObjectItf m_outputMixObject { nullptr };
    XAObjectItf m_playerObject { nullptr };
    XAPlayItf m_play { nullptr };
    XASeekItf m_seek { nullptr };
    XAVolumeItf m_volume { nullptr };
    XAQNXBufferQueueSinkItf m_videoQueue { nullptr };
    Lock m_interfaceLock;
    Lock m_callbackLock;
    std::atomic<bool> m_acceptCallbacks { false };
    std::atomic<bool> m_ended { false };
    std::atomic<bool> m_stalled { false };
    std::atomic<uint64_t> m_returnedFrames { 0 };
    std::atomic<uint64_t> m_queueGetCalls { 0 };
    std::atomic<uint64_t> m_queueNullGets { 0 };
    std::atomic<uint64_t> m_queueGetUS { 0 };
    std::atomic<uint64_t> m_positionCalls { 0 };
    std::atomic<uint64_t> m_positionUS { 0 };
    std::atomic<uint64_t> m_durationCalls { 0 };
    std::atomic<uint64_t> m_durationUS { 0 };
};

class QNXOpenMAXFrame final
    : public ThreadSafeRefCounted<QNXOpenMAXFrame> {
public:
    static RefPtr<QNXOpenMAXFrame> create(Ref<QNXOpenMAXSession>&& session,
        XAQNXBufferItem* item)
    {
        if (!item || !item->pBufferData)
            return nullptr;
        auto frame = adoptRef(*new QNXOpenMAXFrame(WTFMove(session), item));
        if (frame->m_size.isEmpty())
            return nullptr;
        return frame;
    }

    ~QNXOpenMAXFrame()
    {
        if (m_item)
            m_session->returnFrame(m_item);
    }

    screen_buffer_t buffer() const
    {
        return reinterpret_cast<screen_buffer_t>(m_item->pBufferData);
    }
    screen_context_t screenContext() const { return m_session->screenContext(); }
    const IntSize& size() const { return m_size; }
    int64_t presentationTimeUS() const { return m_presentationTimeUS; }

private:
    QNXOpenMAXFrame(Ref<QNXOpenMAXSession>&& session,
        XAQNXBufferItem* item)
        : m_session(WTFMove(session))
        , m_item(item)
    {
        int bufferSize[2] = { 0, 0 };
        auto* cursor = reinterpret_cast<const unsigned char*>(item->pItems);
        if (screen_get_buffer_property_iv(buffer(), SCREEN_PROPERTY_BUFFER_SIZE,
                bufferSize) == 0)
            m_size = IntSize(bufferSize[0], bufferSize[1]);
        for (XAuint32 index = 0; cursor && index < item->itemsLength
                && index < 32; ++index) {
            auto* metadata = reinterpret_cast<const XAAndroidBufferItem*>(
                cursor);
            if (metadata->itemSize > 1024)
                break;
            if (metadata->itemKey == XAQ_ITEMKEY_TIMESTAMP
                && metadata->itemSize >= sizeof(int64_t))
                std::memcpy(&m_presentationTimeUS, metadata->itemData,
                    sizeof(m_presentationTimeUS));
            if (metadata->itemKey == XAQ_ITEMKEY_DIRTY_RECTS
                && metadata->itemSize >= sizeof(int) * 4) {
                int dirtyRect[4] = { 0, 0, 0, 0 };
                std::memcpy(dirtyRect, metadata->itemData,
                    sizeof(dirtyRect));
                if (dirtyRect[2] > 0 && dirtyRect[3] > 0)
                    m_size = IntSize(dirtyRect[2], dirtyRect[3]);
            }
            size_t itemBytes = sizeof(XAAndroidBufferItem)
                + metadata->itemSize;
            cursor += (itemBytes + 3U) & ~3U;
        }
    }

    Ref<QNXOpenMAXSession> m_session;
    XAQNXBufferItem* m_item { nullptr };
    IntSize m_size;
    int64_t m_presentationTimeUS { -1 };
};

class QNXOpenMAXFrameHolder final
    : public TextureMapperPlatformLayerBuffer::UnmanagedBufferDataHolder {
public:
    QNXOpenMAXFrameHolder(Ref<QNXOpenMAXFrame>&& frame,
        screen_pixmap_t pixmap, EGLDisplay display, EGLImageKHR image,
        GLuint texture, DestroyImageProc destroyImage)
        : m_frame(WTFMove(frame))
        , m_pixmap(pixmap)
        , m_display(display)
        , m_image(image)
        , m_texture(texture)
        , m_destroyImage(destroyImage)
    {
    }

    ~QNXOpenMAXFrameHolder() final
    {
        switch (qnxOpenMAXFrameSyncMode()) {
        case QNXOpenMAXFrameSyncMode::Finish:
            glFinish();
            break;
        case QNXOpenMAXFrameSyncMode::Flush:
            glFlush();
            break;
        case QNXOpenMAXFrameSyncMode::None:
            break;
        }
        if (m_texture)
            glDeleteTextures(1, &m_texture);
        if (m_image != EGL_NO_IMAGE_KHR && m_destroyImage)
            (void)m_destroyImage(m_display, m_image);
        if (m_pixmap)
            (void)screen_destroy_pixmap(m_pixmap);
    }

#if USE(GSTREAMER_GL)
    void waitForCPUSync() final { }
#endif

private:
    Ref<QNXOpenMAXFrame> m_frame;
    screen_pixmap_t m_pixmap { nullptr };
    EGLDisplay m_display { EGL_NO_DISPLAY };
    EGLImageKHR m_image { EGL_NO_IMAGE_KHR };
    GLuint m_texture { 0 };
    DestroyImageProc m_destroyImage { nullptr };
};

#endif // USE(QNX_OPENMAX_VIDEO)

MediaPlayerPrivateHolePunch::MediaPlayerPrivateHolePunch(MediaPlayer* player)
    : m_player(player)
    , m_naturalSize(defaultVideoSize)
    , m_readyTimer(RunLoop::main(), this,
        &MediaPlayerPrivateHolePunch::notifyReadyState)
#if USE(QNX_OPENMAX_VIDEO)
    , m_pollTimer(RunLoop::main(), this,
        &MediaPlayerPrivateHolePunch::pollPlayer)
#endif
#if USE(NICOSIA)
    , m_nicosiaLayer(Nicosia::ContentLayer::create(*this,
        adoptRef(*new WebCore::TextureMapperPlatformLayerProxyGL(false))))
#else
    , m_platformLayerProxy(adoptRef(new TextureMapperPlatformLayerProxyGL))
#endif
{
#if USE(QNX_OPENMAX_VIDEO)
    m_download = bb10QNXMediaDownloadCreate();
    (void)qnxOpenMAXVideoContract[0];
    (void)qnxOpenMAXRoutingR2Contract[0];
    (void)qnxOpenMAXReadyR3Contract[0];
#if USE(GLIB_EVENT_LOOP) && OS(QNX)
    // Keep frame admission ahead of ordinary page timers while media is
    // playing. The timer is stopped outside active playback, so this does not
    // raise background-page CPU use.
    m_pollTimer.setPriority(-10);
#endif
    std::fprintf(stderr,
        "BB10_QNX_OPENMAX_E23_R2 stage=engine-create status=pass\n");
    std::fflush(stderr);
#endif
    pushBlankBuffer();
    m_readyTimer.startOneShot(0_s);
}

MediaPlayerPrivateHolePunch::~MediaPlayerPrivateHolePunch()
{
#if USE(QNX_OPENMAX_VIDEO)
    destroyPlayback();
    bb10QNXMediaDownloadDestroy(m_download);
    m_download = nullptr;
#endif
#if USE(NICOSIA)
    m_nicosiaLayer->invalidateClient();
#endif
}

PlatformLayer* MediaPlayerPrivateHolePunch::platformLayer() const
{
#if USE(NICOSIA)
    return m_nicosiaLayer.ptr();
#else
    return const_cast<MediaPlayerPrivateHolePunch*>(this);
#endif
}

void MediaPlayerPrivateHolePunch::setPresentationSize(const IntSize& size)
{
    m_presentationSize = size;
}

void MediaPlayerPrivateHolePunch::pushBlankBuffer()
{
    IntSize size = m_presentationSize;
    if (size.isEmpty())
        size = IntSize(static_cast<int>(m_naturalSize.width()),
            static_cast<int>(m_naturalSize.height()));
    auto operation = [size](TextureMapperPlatformLayerProxyGL& proxy) {
        Locker locker { proxy.lock() };
        proxy.pushNextBuffer(makeUnique<TextureMapperPlatformLayerBuffer>(0,
            size, TextureMapperFlags::ShouldNotBlend, GL_DONT_CARE));
    };
#if USE(NICOSIA)
    auto& proxy = m_nicosiaLayer->proxy();
    ASSERT(is<TextureMapperPlatformLayerProxyGL>(proxy));
    operation(downcast<TextureMapperPlatformLayerProxyGL>(proxy));
#else
    operation(*m_platformLayerProxy);
#endif
}

void MediaPlayerPrivateHolePunch::swapBuffersIfNeeded()
{
#if !USE(NICOSIA)
    if (!m_seenFirstFrame)
        pushBlankBuffer();
#endif
}

#if !USE(NICOSIA)
RefPtr<TextureMapperPlatformLayerProxy>
MediaPlayerPrivateHolePunch::proxy() const
{
    return m_platformLayerProxy.copyRef();
}
#endif

static HashSet<String>& mimeTypeCache()
{
    static NeverDestroyed<HashSet<String>> cache;
    static bool initialized = false;
    if (!initialized) {
        cache.get().add("video/mp4"_s);
        initialized = true;
    }
    return cache;
}

void MediaPlayerPrivateHolePunch::getSupportedTypes(HashSet<String>& types)
{
    types = mimeTypeCache();
}

MediaPlayer::SupportsType MediaPlayerPrivateHolePunch::supportsType(
    const MediaEngineSupportParameters& parameters)
{
#if ENABLE(MEDIA_SOURCE)
    if (parameters.isMediaSource)
        return MediaPlayer::SupportsType::IsNotSupported;
#endif
#if ENABLE(MEDIA_STREAM)
    if (parameters.isMediaStream)
        return MediaPlayer::SupportsType::IsNotSupported;
#endif
    if (!parameters.url.isEmpty() && !parameters.url.protocolIsFile()
        && !parameters.url.protocolIsInHTTPFamily())
        return MediaPlayer::SupportsType::IsNotSupported;
    auto container = parameters.type.containerType();
    if (container.isEmpty()) {
        if (parameters.url.isEmpty())
            return MediaPlayer::SupportsType::IsNotSupported;
        auto lastPathComponent = parameters.url.lastPathComponent()
            .convertToASCIILowercase();
        return lastPathComponent.endsWith(".mp4"_s)
            ? MediaPlayer::SupportsType::MayBeSupported
            : MediaPlayer::SupportsType::IsNotSupported;
    }
    if (container != "video/mp4"_s)
        return MediaPlayer::SupportsType::IsNotSupported;
    const auto& codecs = parameters.type.codecs();
    if (codecs.isEmpty())
        return MediaPlayer::SupportsType::MayBeSupported;
    for (const auto& codec : codecs) {
        auto normalized = codec.convertToASCIILowercase();
        if (!normalized.startsWith("avc1"_s)
            && !normalized.startsWith("avc3"_s)
            && !normalized.startsWith("mp4a"_s))
            return MediaPlayer::SupportsType::IsNotSupported;
    }
    return MediaPlayer::SupportsType::IsSupported;
}

class MediaPlayerFactoryHolePunch final : public MediaPlayerFactory {
private:
    MediaPlayerEnums::MediaEngineIdentifier identifier() const final
    {
        return MediaPlayerEnums::MediaEngineIdentifier::HolePunch;
    }
    Ref<MediaPlayerPrivateInterface> createMediaEnginePlayer(
        MediaPlayer* player) const final
    {
        return adoptRef(*new MediaPlayerPrivateHolePunch(player));
    }
    void getSupportedTypes(HashSet<String>& types) const final
    {
        MediaPlayerPrivateHolePunch::getSupportedTypes(types);
    }
    MediaPlayer::SupportsType supportsTypeAndCodecs(
        const MediaEngineSupportParameters& parameters) const final
    {
        return MediaPlayerPrivateHolePunch::supportsType(parameters);
    }
};

void MediaPlayerPrivateHolePunch::registerMediaEngine(
    MediaEngineRegistrar registrar)
{
    registrar(makeUnique<MediaPlayerFactoryHolePunch>());
}

void MediaPlayerPrivateHolePunch::notifyReadyState()
{
    if (auto player = m_player.get())
        player->readyStateChanged();
}

void MediaPlayerPrivateHolePunch::setNetworkState(
    MediaPlayer::NetworkState state)
{
    if (m_networkState == state)
        return;
    m_networkState = state;
    if (auto player = m_player.get())
        player->networkStateChanged();
}

void MediaPlayerPrivateHolePunch::setReadyState(MediaPlayer::ReadyState state)
{
    if (m_readyState == state)
        return;
    m_readyState = state;
    if (auto player = m_player.get())
        player->readyStateChanged();
}

void MediaPlayerPrivateHolePunch::load(const String& url)
{
#if USE(QNX_OPENMAX_VIDEO)
    destroyPlayback();
    m_url = url;
    auto loggedURL = url.utf8();
    std::fprintf(stderr,
        "BB10_QNX_OPENMAX_E23_R2 stage=load status=begin uri=%s\n",
        loggedURL.data());
    std::fflush(stderr);
#else
    UNUSED_PARAM(url);
#endif
    auto player = m_player.get();
    if (!player)
        return;
    auto mimeType = player->contentMIMEType();
    if (!mimeType.isEmpty() && mimeType != "video/mp4"_s) {
        setNetworkState(MediaPlayer::NetworkState::FormatError);
        return;
    }
    m_hasVideo = true;
    m_hasAudio = true;
    m_naturalSize = defaultVideoSize;
    m_currentTime = 0;
    m_duration = 0;
    m_paused = true;
    m_seeking = false;
    setReadyState(MediaPlayer::ReadyState::HaveNothing);
    setNetworkState(MediaPlayer::NetworkState::Loading);
#if USE(QNX_OPENMAX_VIDEO)
    if (m_preload == MediaPlayer::Preload::Auto && !ensureMediaReady()) {
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23_R3 stage=preload status=fail uri=%s\n",
            loggedURL.data());
        std::fflush(stderr);
        setNetworkState(MediaPlayer::NetworkState::DecodeError);
    }
#endif
}

void MediaPlayerPrivateHolePunch::cancelLoad()
{
#if USE(QNX_OPENMAX_VIDEO)
    destroyPlayback();
    m_url = { };
#endif
    setReadyState(MediaPlayer::ReadyState::HaveNothing);
    setNetworkState(MediaPlayer::NetworkState::Empty);
}

#if USE(QNX_OPENMAX_VIDEO)

bool MediaPlayerPrivateHolePunch::ensureMediaReady()
{
    if (m_session || m_downloadPending)
        return true;
    if (m_url.startsWith("file://"_s))
        return createSession(m_url.utf8());
    return startDownload();
}

bool MediaPlayerPrivateHolePunch::startDownload()
{
    auto url = m_url.utf8();
    char error[192] = { };
    if (!m_download || (!m_url.startsWith("http://"_s)
            && !m_url.startsWith("https://"_s))
        || !bb10QNXMediaDownloadStart(m_download, url.data(), error,
            sizeof(error))) {
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23 stage=download-start status=fail detail=%s\n",
            error[0] ? error : "unsupported-url");
        std::fflush(stderr);
        return false;
    }
    m_downloadPending = true;
    m_pollTimer.startRepeating(50_ms);
    std::fprintf(stderr,
        "BB10_QNX_OPENMAX_E23 stage=download-start status=pending uri=%s\n",
        url.data());
    std::fflush(stderr);
    return true;
}

bool MediaPlayerPrivateHolePunch::finishDownloadIfNeeded()
{
    if (!m_downloadPending || !m_download)
        return true;
    auto state = bb10QNXMediaDownloadState(m_download);
    if (state == BB10_QNX_MEDIA_DOWNLOAD_ACTIVE)
        return true;
    char path[sizeof(m_localMediaPath)] = { };
    char error[192] = { };
    uint64_t bytes = 0;
    m_downloadPending = false;
    if (!bb10QNXMediaDownloadTake(m_download, path, sizeof(path), &bytes,
            error, sizeof(error))) {
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23 stage=download status=fail detail=%s\n",
            error[0] ? error : "unknown");
        std::fflush(stderr);
        return false;
    }
    std::snprintf(m_localMediaPath, sizeof(m_localMediaPath), "%s", path);
    char inputURI[sizeof(m_localMediaPath) + 16];
    if (std::snprintf(inputURI, sizeof(inputURI), "file://%s", path)
            >= static_cast<int>(sizeof(inputURI))
        || !createSession(CString(inputURI)))
        return false;
    std::fprintf(stderr,
        "BB10_QNX_OPENMAX_E23 stage=download status=pass bytes=%llu\n",
        static_cast<unsigned long long>(bytes));
    std::fflush(stderr);
    return true;
}

bool MediaPlayerPrivateHolePunch::createSession(const CString& inputURI)
{
    auto session = QNXOpenMAXSession::create(inputURI);
    if (!session)
        return false;
    m_session = WTFMove(session);
    m_session->setVolume(m_volume, m_muted);
    if (qnxOpenMAXClockMode() == QNXOpenMAXClockMode::OpenMAX)
        m_duration = m_session->durationSeconds();
    else
        m_duration = 0;
    setNetworkState(MediaPlayer::NetworkState::Loaded);
    setReadyState(MediaPlayer::ReadyState::HaveEnoughData);
    if (auto player = m_player.get()) {
        if (m_duration > 0)
            player->durationChanged();
        player->sizeChanged();
    }
    if (m_playWhenReady) {
        if (!m_session->play()) {
            m_session = nullptr;
            return false;
        }
        m_paused = false;
        m_playStarted = true;
        m_playStartedAt = std::chrono::steady_clock::now();
        m_compositorHeartbeatActive.store(true, std::memory_order_release);
        startOpenMAXPollTimer();
        if (auto player = m_player.get())
            player->playbackStateChanged();
    } else
        m_pollTimer.stop();
    return true;
}

void MediaPlayerPrivateHolePunch::startOpenMAXPollTimer()
{
    switch (qnxOpenMAXPollIntervalMS()) {
    case 1:
        m_pollTimer.startRepeating(1_ms);
        break;
    case 2:
        m_pollTimer.startRepeating(2_ms);
        break;
    case 8:
        m_pollTimer.startRepeating(8_ms);
        break;
    case 16:
        m_pollTimer.startRepeating(16_ms);
        break;
    case 4:
    default:
        m_pollTimer.startRepeating(4_ms);
        break;
    }
}

void MediaPlayerPrivateHolePunch::destroyPlayback()
{
    m_compositorHeartbeatActive.store(false, std::memory_order_release);
    m_pollTimer.stop();
    m_downloadPending = false;
    m_playWhenReady = false;
    if (m_download)
        bb10QNXMediaDownloadCancel(m_download);
    m_pendingFrame = nullptr;
    {
        Locker locker { m_frameLock };
        m_frameForUpload = nullptr;
        m_compositorUploadPending = false;
    }
    if (m_session)
        m_session->detachCallback();
    m_session = nullptr;
    pushBlankBuffer();
    if (m_localMediaPath[0]) {
        (void)unlink(m_localMediaPath);
        m_localMediaPath[0] = '\0';
    }
    if (m_pollCalls || m_decodedFrames || m_presentedFrames
        || m_uploadedFrames.load(std::memory_order_relaxed)
        || m_lateDroppedFrames || m_coalescedFrames) {
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E24_R9 stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu late_dropped=%llu coalesced=%llu frame_sync=%s repaint=%d pump=%s posts=%llu callbacks=%llu callback_us=%llu queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu heartbeat_ms=%u heartbeat_posts=%llu empty_callbacks=%llu clock=%s poll_ms=%u position_period_ms=%u max_lateness_ms=%u window=%s polls=%llu no_frame_reports=%llu eos=%d\n",
            static_cast<unsigned long long>(m_decodedFrames),
            static_cast<unsigned long long>(m_presentedFrames),
            static_cast<unsigned long long>(m_uploadedFrames.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_lateDroppedFrames),
            static_cast<unsigned long long>(m_coalescedFrames),
            qnxOpenMAXFrameSyncName(),
            qnxOpenMAXPlayerRepaintEnabled() ? 1 : 0,
            qnxOpenMAXCompositorPumpName(),
            static_cast<unsigned long long>(m_compositorPosts.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_compositorCallbacks.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_compositorCallbackUS.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_compositorQueueWaitUS.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_compositorQueueWaitMaxUS.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_compositorQueueWaitSamples.load(
                std::memory_order_relaxed)), qnxOpenMAXPollIntervalMS(),
            static_cast<unsigned long long>(m_compositorHeartbeatPosts.load(
                std::memory_order_relaxed)),
            static_cast<unsigned long long>(m_compositorEmptyCallbacks.load(
                std::memory_order_relaxed)), qnxOpenMAXClockModeName(),
            qnxOpenMAXPollIntervalMS(), qnxOpenMAXPositionPeriodMS(),
            qnxOpenMAXMaximumLatenessMS(), qnxOpenMAXWindowModeName(),
            static_cast<unsigned long long>(m_pollCalls),
            static_cast<unsigned long long>(m_noFrameReports),
            m_sawEndOfStream ? 1 : 0);
        std::fflush(stderr);
    }
    m_seenFirstFrame = false;
    m_decodedFrames = 0;
    m_presentedFrames = 0;
    m_uploadedFrames.store(0, std::memory_order_relaxed);
    m_lateDroppedFrames = 0;
    m_coalescedFrames = 0;
    m_compositorPosts.store(0, std::memory_order_relaxed);
    m_compositorCallbacks.store(0, std::memory_order_relaxed);
    m_compositorCallbackUS.store(0, std::memory_order_relaxed);
    m_compositorPostedAtUS.store(0, std::memory_order_relaxed);
    m_compositorQueueWaitUS.store(0, std::memory_order_relaxed);
    m_compositorQueueWaitMaxUS.store(0, std::memory_order_relaxed);
    m_compositorQueueWaitSamples.store(0, std::memory_order_relaxed);
    m_compositorHeartbeatPosts.store(0, std::memory_order_relaxed);
    m_compositorEmptyCallbacks.store(0, std::memory_order_relaxed);
    m_pollCalls = 0;
    m_noFrameReports = 0;
    m_playStarted = false;
    m_ptsClockStarted = false;
    m_sawEndOfStream = false;
    m_durationProbeAttempted = false;
    m_ptsClockAnchorUS = 0;
    m_playStartedAt = { };
    m_ptsClockStartedAt = { };
    m_lastClockUpdatedAt = { };
    m_lastNotifiedTime = -1;
}

void MediaPlayerPrivateHolePunch::updateClock()
{
    if (!m_session)
        return;
    double duration = m_session->durationSeconds();
    if (duration > 0 && std::fabs(duration - m_duration) > 0.001) {
        m_duration = duration;
        if (auto player = m_player.get())
            player->durationChanged();
    }
    double position = m_session->positionSeconds();
    if (position >= 0)
        m_currentTime = position;
    if (m_lastNotifiedTime < 0
        || std::fabs(m_currentTime - m_lastNotifiedTime) >= 0.05) {
        m_lastNotifiedTime = m_currentTime;
        if (auto player = m_player.get())
            player->timeChanged();
    }
}

void MediaPlayerPrivateHolePunch::updateClockIfDue(bool force)
{
    auto now = std::chrono::steady_clock::now();
    if (!force && m_lastClockUpdatedAt.time_since_epoch().count()
        && now - m_lastClockUpdatedAt < std::chrono::milliseconds(50))
        return;
    m_lastClockUpdatedAt = now;
    updateClock();
}

bool MediaPlayerPrivateHolePunch::scheduleCompositorUpload(
    unsigned delayMilliseconds)
{
    m_compositorPostedAtUS.store(qnxOpenMAXSteadyUS(),
        std::memory_order_release);
    auto operation = [this, delayMilliseconds](
                         TextureMapperPlatformLayerProxyGL& proxy) {
        return proxy.scheduleUpdateOnCompositorThread(
            [weakThis = WeakPtr { *this }] {
                RefPtr player = weakThis.get();
                if (player)
                    player->pushTextureToCompositor();
            }, Seconds { static_cast<double>(delayMilliseconds) / 1000.0 });
    };
    bool scheduled = false;
#if USE(NICOSIA)
    auto& proxy = m_nicosiaLayer->proxy();
    ASSERT(is<TextureMapperPlatformLayerProxyGL>(proxy));
    scheduled = operation(downcast<TextureMapperPlatformLayerProxyGL>(proxy));
#else
    scheduled = operation(*m_platformLayerProxy);
#endif
    if (scheduled) {
        m_compositorPosts.fetch_add(1, std::memory_order_relaxed);
        if (delayMilliseconds)
            m_compositorHeartbeatPosts.fetch_add(1,
                std::memory_order_relaxed);
    } else
        m_compositorPostedAtUS.store(0, std::memory_order_release);
    return scheduled;
}

bool MediaPlayerPrivateHolePunch::scheduleFrameForCompositor(
    Ref<QNXOpenMAXFrame>&& frame)
{
    {
        Locker locker { m_frameLock };
        if (m_frameForUpload)
            ++m_coalescedFrames;
        m_frameForUpload = WTFMove(frame);
        if (qnxOpenMAXCompositorPumpEnabled()) {
            if (m_compositorUploadPending)
                return true;
            m_compositorUploadPending = true;
        }
    }
    if (scheduleCompositorUpload())
        return true;
    {
        Locker locker { m_frameLock };
        m_compositorUploadPending = false;
        m_frameForUpload = nullptr;
    }
    return false;
}

void MediaPlayerPrivateHolePunch::completeCompositorUpload()
{
    if (!qnxOpenMAXCompositorPumpEnabled())
        return;
    unsigned delayMilliseconds = 0;
    {
        Locker locker { m_frameLock };
        if (!m_compositorHeartbeatActive.load(std::memory_order_acquire)
            || !m_pageVisible.load(std::memory_order_acquire)) {
            m_frameForUpload = nullptr;
            m_compositorUploadPending = false;
            return;
        }
        if (!m_frameForUpload)
            delayMilliseconds = qnxOpenMAXPollIntervalMS();
    }
    if (scheduleCompositorUpload(delayMilliseconds))
        return;
    Locker locker { m_frameLock };
    m_compositorUploadPending = false;
    m_frameForUpload = nullptr;
}

void MediaPlayerPrivateHolePunch::pushTextureToCompositor()
{
    auto callbackStarted = std::chrono::steady_clock::now();
    uint64_t postedAtUS = m_compositorPostedAtUS.exchange(0,
        std::memory_order_acq_rel);
    if (postedAtUS) {
        uint64_t callbackStartedUS = static_cast<uint64_t>(
            std::chrono::duration_cast<std::chrono::microseconds>(
                callbackStarted.time_since_epoch()).count());
        uint64_t queueWaitUS = callbackStartedUS >= postedAtUS
            ? callbackStartedUS - postedAtUS : 0;
        m_compositorQueueWaitUS.fetch_add(queueWaitUS,
            std::memory_order_relaxed);
        m_compositorQueueWaitSamples.fetch_add(1,
            std::memory_order_relaxed);
        uint64_t previousMax = m_compositorQueueWaitMaxUS.load(
            std::memory_order_relaxed);
        while (queueWaitUS > previousMax
            && !m_compositorQueueWaitMaxUS.compare_exchange_weak(previousMax,
                queueWaitUS, std::memory_order_relaxed,
                std::memory_order_relaxed)) { }
    }
    m_compositorCallbacks.fetch_add(1, std::memory_order_relaxed);
    RefPtr<QNXOpenMAXFrame> frame;
    {
        Locker locker { m_frameLock };
        frame = WTFMove(m_frameForUpload);
    }
    if (!frame)
        m_compositorEmptyCallbacks.fetch_add(1, std::memory_order_relaxed);
    if (!frame
        || !m_compositorHeartbeatActive.load(std::memory_order_acquire)
        || !m_pageVisible.load(std::memory_order_acquire)) {
        m_compositorCallbackUS.fetch_add(
            qnxOpenMAXElapsedUS(callbackStarted), std::memory_order_relaxed);
        completeCompositorUpload();
        return;
    }

    EGLDisplay display = eglGetCurrentDisplay();
    auto createImage = reinterpret_cast<CreateImageProc>(
        eglGetProcAddress("eglCreateImageKHR"));
    auto destroyImage = reinterpret_cast<DestroyImageProc>(
        eglGetProcAddress("eglDestroyImageKHR"));
    auto imageTargetTexture = reinterpret_cast<ImageTargetTextureProc>(
        eglGetProcAddress("glEGLImageTargetTexture2DOES"));
    EGLint attributes[] = { EGL_IMAGE_PRESERVED_KHR, EGL_TRUE, EGL_NONE };
    screen_pixmap_t pixmap = nullptr;
    EGLImageKHR image = EGL_NO_IMAGE_KHR;
    GLuint texture = 0;
    int usage = SCREEN_USAGE_OPENGL_ES2 | SCREEN_USAGE_NATIVE;
    bool imported = false;

    if (display == EGL_NO_DISPLAY || !createImage || !destroyImage
        || !imageTargetTexture)
        goto failed;
    if (screen_create_pixmap(&pixmap, frame->screenContext())
        || screen_set_pixmap_property_iv(pixmap, SCREEN_PROPERTY_USAGE,
            &usage)
        || screen_attach_pixmap_buffer(pixmap, frame->buffer()))
        goto failed;
    image = createImage(display, EGL_NO_CONTEXT, EGL_NATIVE_PIXMAP_KHR,
        reinterpret_cast<EGLClientBuffer>(pixmap), attributes);
    if (image == EGL_NO_IMAGE_KHR)
        goto failed;
    glGenTextures(1, &texture);
    glBindTexture(GL_TEXTURE_EXTERNAL_OES, texture);
    glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_WRAP_S,
        GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_WRAP_T,
        GL_CLAMP_TO_EDGE);
    imageTargetTexture(GL_TEXTURE_EXTERNAL_OES,
        reinterpret_cast<GLeglImageOES>(image));
    if (glGetError() != GL_NO_ERROR)
        goto failed;
    {
        using Buffer = TextureMapperPlatformLayerBuffer;
        auto layerBuffer = makeUnique<Buffer>(Buffer::TextureVariant {
            Buffer::ExternalOESTexture { texture } }, frame->size(),
            TextureMapperFlags::ShouldFlipTexture, GL_RGBA);
        layerBuffer->setUnmanagedBufferDataHolder(
            makeUnique<QNXOpenMAXFrameHolder>(frame.releaseNonNull(), pixmap,
                display, image, texture, destroyImage));
        auto operation = [&layerBuffer](TextureMapperPlatformLayerProxyGL& proxy) {
            Locker locker { proxy.lock() };
            proxy.pushNextBuffer(WTFMove(layerBuffer));
        };
#if USE(NICOSIA)
        auto& proxy = m_nicosiaLayer->proxy();
        ASSERT(is<TextureMapperPlatformLayerProxyGL>(proxy));
        operation(downcast<TextureMapperPlatformLayerProxyGL>(proxy));
#else
        operation(*m_platformLayerProxy);
#endif
        pixmap = nullptr;
        image = EGL_NO_IMAGE_KHR;
        texture = 0;
        imported = true;
        m_uploadedFrames.fetch_add(1, std::memory_order_relaxed);
    }

failed:
    glBindTexture(GL_TEXTURE_EXTERNAL_OES, 0);
    if (!imported) {
        if (texture)
            glDeleteTextures(1, &texture);
        if (image != EGL_NO_IMAGE_KHR && destroyImage)
            (void)destroyImage(display, image);
        if (pixmap)
            (void)screen_destroy_pixmap(pixmap);
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23 stage=egl-import status=fail egl=0x%04x gl=0x%04x\n",
            static_cast<unsigned>(eglGetError()),
            static_cast<unsigned>(glGetError()));
        std::fflush(stderr);
    }
    m_compositorCallbackUS.fetch_add(
        qnxOpenMAXElapsedUS(callbackStarted), std::memory_order_relaxed);
    completeCompositorUpload();
}

void MediaPlayerPrivateHolePunch::pollPlayer()
{
    if (m_downloadPending) {
        if (!finishDownloadIfNeeded()) {
            m_paused = true;
            setNetworkState(MediaPlayer::NetworkState::DecodeError);
            m_pollTimer.stop();
            if (auto player = m_player.get())
                player->playbackStateChanged();
            return;
        }
        if (m_downloadPending)
            return;
    }
    if (!m_session)
        return;

    ++m_pollCalls;
    auto clockMode = qnxOpenMAXClockMode();
    if (clockMode == QNXOpenMAXClockMode::OpenMAX)
        updateClock();
    int64_t clockUS = static_cast<int64_t>(m_currentTime * 1000000.0);
    constexpr int64_t earlyAllowanceUS = 8000;
    int64_t lateDropUS = static_cast<int64_t>(
        qnxOpenMAXMaximumLatenessMS()) * 1000;

    for (unsigned pass = 0; pass < 6; ++pass) {
        RefPtr<QNXOpenMAXFrame> frame = WTFMove(m_pendingFrame);
        if (!frame) {
            XAQNXBufferItem* item = m_session->takeFrame();
            if (!item)
                break;
            if (!item->pBufferData) {
                m_session->returnFrame(item);
                m_sawEndOfStream = true;
                std::fprintf(stderr,
                    "BB10_QNX_OPENMAX_E23_R7 stage=queue-eos status=pass decoded=%llu polls=%llu\n",
                    static_cast<unsigned long long>(m_decodedFrames),
                    static_cast<unsigned long long>(m_pollCalls));
                std::fflush(stderr);
                break;
            }
            frame = QNXOpenMAXFrame::create(Ref { *m_session }, item);
            if (!frame)
                continue;
            ++m_decodedFrames;
        }

        if (frame->size().width() > 720 || frame->size().height() > 720) {
            std::fprintf(stderr,
                "BB10_QNX_OPENMAX_E23 stage=dimension-guard status=reject size=%dx%d\n",
                frame->size().width(), frame->size().height());
            std::fflush(stderr);
            setNetworkState(MediaPlayer::NetworkState::DecodeError);
            m_pollTimer.stop();
            return;
        }
        if (!m_seenFirstFrame) {
            auto firstFrameAt = std::chrono::steady_clock::now();
            m_seenFirstFrame = true;
            m_naturalSize = FloatSize(frame->size());
            int64_t firstPTSUS = frame->presentationTimeUS();
            if (clockMode == QNXOpenMAXClockMode::PTS) {
                m_ptsClockAnchorUS = firstPTSUS >= 0 ? firstPTSUS
                    : static_cast<int64_t>(m_currentTime * 1000000.0);
                m_ptsClockStartedAt = firstFrameAt;
                m_ptsClockStarted = true;
                clockUS = m_ptsClockAnchorUS;
            }
            if (auto player = m_player.get())
                player->sizeChanged();
            setReadyState(MediaPlayer::ReadyState::HaveEnoughData);
            uint64_t firstFrameUS = m_playStarted
                ? static_cast<uint64_t>(std::chrono::duration_cast<
                    std::chrono::microseconds>(firstFrameAt
                        - m_playStartedAt).count())
                : 0;
            std::fprintf(stderr,
                "BB10_QNX_OPENMAX_E23_R7 stage=first-frame status=pass elapsed_us=%llu pts_us=%lld size=%dx%d clock=%s poll_ms=%u window=%s\n",
                static_cast<unsigned long long>(firstFrameUS),
                static_cast<long long>(firstPTSUS), frame->size().width(),
                frame->size().height(), qnxOpenMAXClockModeName(),
                qnxOpenMAXPollIntervalMS(), qnxOpenMAXWindowModeName());
            std::fflush(stderr);
        }

        int64_t ptsUS = frame->presentationTimeUS();
        if (clockMode == QNXOpenMAXClockMode::PTS && m_ptsClockStarted) {
            clockUS = m_ptsClockAnchorUS + static_cast<int64_t>(
                std::chrono::duration_cast<std::chrono::microseconds>(
                    std::chrono::steady_clock::now()
                        - m_ptsClockStartedAt).count());
        }
        if (clockMode != QNXOpenMAXClockMode::Queue) {
            if (ptsUS >= 0 && ptsUS > clockUS + earlyAllowanceUS) {
                m_pendingFrame = WTFMove(frame);
                break;
            }
            if (ptsUS >= 0 && ptsUS + lateDropUS < clockUS) {
                ++m_lateDroppedFrames;
                continue;
            }
        }
        if (m_pageVisible.load(std::memory_order_acquire)
            && scheduleFrameForCompositor(frame.releaseNonNull())) {
            ++m_presentedFrames;
            if (qnxOpenMAXPlayerRepaintEnabled()) {
                if (auto player = m_player.get())
                    player->repaint();
            }
        }
        break;
    }

    if (clockMode == QNXOpenMAXClockMode::PTS && m_seenFirstFrame
        && !m_durationProbeAttempted) {
        m_durationProbeAttempted = true;
        double duration = m_session->durationSeconds();
        if (duration > 0) {
            m_duration = duration;
            if (auto player = m_player.get())
                player->durationChanged();
        }
    }

    if (clockMode == QNXOpenMAXClockMode::PTS && m_ptsClockStarted) {
        int64_t ptsClockUS = m_ptsClockAnchorUS + static_cast<int64_t>(
            std::chrono::duration_cast<std::chrono::microseconds>(
                std::chrono::steady_clock::now()
                    - m_ptsClockStartedAt).count());
        m_currentTime = std::max(0.0,
            static_cast<double>(ptsClockUS) / 1000000.0);
        if (m_duration > 0)
            m_currentTime = std::min(m_currentTime, m_duration);
        if (m_lastNotifiedTime < 0
            || std::fabs(m_currentTime - m_lastNotifiedTime) >= 0.05) {
            m_lastNotifiedTime = m_currentTime;
            if (auto player = m_player.get())
                player->timeChanged();
        }
    } else if (clockMode == QNXOpenMAXClockMode::Queue && m_seenFirstFrame)
        updateClockIfDue();

    if (!m_seenFirstFrame && m_playStarted) {
        uint64_t elapsedUS = static_cast<uint64_t>(
            std::chrono::duration_cast<std::chrono::microseconds>(
                std::chrono::steady_clock::now()
                    - m_playStartedAt).count());
        uint64_t report = elapsedUS / 2000000ULL;
        if (report > m_noFrameReports) {
            m_noFrameReports = report;
            std::fprintf(stderr,
                "BB10_QNX_OPENMAX_E23_R7 stage=no-frame status=pending elapsed_us=%llu polls=%llu clock=%s poll_ms=%u position_period_ms=%u window=%s\n",
                static_cast<unsigned long long>(elapsedUS),
                static_cast<unsigned long long>(m_pollCalls),
                qnxOpenMAXClockModeName(), qnxOpenMAXPollIntervalMS(),
                qnxOpenMAXPositionPeriodMS(), qnxOpenMAXWindowModeName());
            std::fflush(stderr);
        }
    }

    if (m_sawEndOfStream || m_session->ended()) {
        m_compositorHeartbeatActive.store(false, std::memory_order_release);
        if (clockMode != QNXOpenMAXClockMode::PTS)
            updateClockIfDue(true);
        if (m_duration > 0)
            m_currentTime = m_duration;
        m_paused = true;
        m_playWhenReady = false;
        if (auto player = m_player.get()) {
            player->playbackStateChanged();
            player->timeChanged();
        }
        m_pollTimer.stop();
    } else if (m_session->takeStalled()) {
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23 stage=playback status=stalled time=%.3f\n",
            m_currentTime);
        std::fflush(stderr);
    }
}

#endif // USE(QNX_OPENMAX_VIDEO)

unsigned MediaPlayerPrivateHolePunch::decodedFrameCount() const
{
#if USE(QNX_OPENMAX_VIDEO)
    return static_cast<unsigned>(std::min<uint64_t>(m_decodedFrames,
        std::numeric_limits<unsigned>::max()));
#else
    return 0;
#endif
}

unsigned MediaPlayerPrivateHolePunch::droppedFrameCount() const
{
#if USE(QNX_OPENMAX_VIDEO)
    auto dropped = m_lateDroppedFrames + m_coalescedFrames;
    return static_cast<unsigned>(std::min<uint64_t>(dropped,
        std::numeric_limits<unsigned>::max()));
#else
    return 0;
#endif
}

void MediaPlayerPrivateHolePunch::prepareToPlay()
{
#if USE(QNX_OPENMAX_VIDEO)
    m_playWhenReady = true;
    if (!ensureMediaReady()) {
        std::fprintf(stderr,
            "BB10_QNX_OPENMAX_E23_R3 stage=prepare-to-play status=fail\n");
        std::fflush(stderr);
        setNetworkState(MediaPlayer::NetworkState::DecodeError);
    }
#endif
}

void MediaPlayerPrivateHolePunch::play()
{
#if USE(QNX_OPENMAX_VIDEO)
    std::fprintf(stderr,
        "BB10_QNX_OPENMAX_E23_R7 stage=play status=begin session=%d download=%d frame_sync=%s repaint=%d pump=%s clock=%s poll_ms=%u position_period_ms=%u max_lateness_ms=%u window=%s\n",
        m_session ? 1 : 0, m_downloadPending ? 1 : 0,
        qnxOpenMAXFrameSyncName(),
        qnxOpenMAXPlayerRepaintEnabled() ? 1 : 0,
        qnxOpenMAXCompositorPumpName(), qnxOpenMAXClockModeName(),
        qnxOpenMAXPollIntervalMS(), qnxOpenMAXPositionPeriodMS(),
        qnxOpenMAXMaximumLatenessMS(), qnxOpenMAXWindowModeName());
    std::fflush(stderr);
    m_playWhenReady = true;
    m_sawEndOfStream = false;
    m_ptsClockStarted = false;
    m_playStarted = true;
    m_playStartedAt = std::chrono::steady_clock::now();
    m_lastClockUpdatedAt = { };
    bool started = false;
    if (m_session) {
        started = m_session->play();
        if (started) {
            m_compositorHeartbeatActive.store(true,
                std::memory_order_release);
            startOpenMAXPollTimer();
        }
    } else if (m_downloadPending) {
        m_pollTimer.startRepeating(50_ms);
        started = true;
    } else
        started = ensureMediaReady();
    if (!started) {
        m_compositorHeartbeatActive.store(false, std::memory_order_release);
        m_paused = true;
        setNetworkState(MediaPlayer::NetworkState::DecodeError);
        return;
    }
#endif
    m_paused = false;
    if (auto player = m_player.get())
        player->playbackStateChanged();
}

void MediaPlayerPrivateHolePunch::pause()
{
    if (m_paused)
        return;
#if USE(QNX_OPENMAX_VIDEO)
    m_compositorHeartbeatActive.store(false, std::memory_order_release);
    m_playWhenReady = false;
    if (m_session) {
        (void)m_session->pause();
        m_pollTimer.stop();
        m_ptsClockStarted = false;
    }
#endif
    m_paused = true;
    if (auto player = m_player.get())
        player->playbackStateChanged();
}

void MediaPlayerPrivateHolePunch::seekToTarget(const SeekTarget& target)
{
#if USE(QNX_OPENMAX_VIDEO)
    if (!m_session)
        return;
    double seconds = std::max(0.0, target.time.toDouble());
    m_pendingFrame = nullptr;
    {
        Locker locker { m_frameLock };
        m_frameForUpload = nullptr;
    }
    m_seeking = true;
    if (!m_session->seek(seconds)) {
        m_seeking = false;
        return;
    }
    m_currentTime = seconds;
    m_lastNotifiedTime = -1;
    m_ptsClockStarted = false;
    m_sawEndOfStream = false;
    m_lastClockUpdatedAt = { };
    m_seeking = false;
    if (auto player = m_player.get())
        player->seeked(MediaTime::createWithDouble(seconds));
#else
    UNUSED_PARAM(target);
#endif
}

void MediaPlayerPrivateHolePunch::setVolume(float volume)
{
    m_volume = std::clamp(volume, 0.0f, 1.0f);
#if USE(QNX_OPENMAX_VIDEO)
    if (m_session)
        (void)m_session->setVolume(m_volume, m_muted);
#endif
}

void MediaPlayerPrivateHolePunch::setMuted(bool muted)
{
    m_muted = muted;
#if USE(QNX_OPENMAX_VIDEO)
    if (m_session)
        (void)m_session->setVolume(m_volume, m_muted);
#endif
}

void MediaPlayerPrivateHolePunch::setPreload(MediaPlayer::Preload preload)
{
    m_preload = preload;
#if USE(QNX_OPENMAX_VIDEO)
    if (m_preload == MediaPlayer::Preload::Auto && !m_url.isEmpty()
        && !ensureMediaReady())
        setNetworkState(MediaPlayer::NetworkState::DecodeError);
#endif
}

void MediaPlayerPrivateHolePunch::setPageIsVisible(bool visible, String&&)
{
    m_pageVisible.store(visible, std::memory_order_release);
    if (!visible)
        pushBlankBuffer();
}

} // namespace WebCore

#endif // USE(EXTERNAL_HOLEPUNCH)
