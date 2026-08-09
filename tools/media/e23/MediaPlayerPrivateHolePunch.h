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

#pragma once

#if USE(EXTERNAL_HOLEPUNCH)

#include "MediaPlayerPrivate.h"
#include "PlatformLayer.h"
#include <atomic>
#include <wtf/Lock.h>
#include <wtf/RefCounted.h>
#include <wtf/RunLoop.h>
#include <wtf/WeakPtr.h>

#if USE(QNX_OPENMAX_VIDEO)
#include "MediaDownloadQNX.h"
#include <chrono>
#include <wtf/text/CString.h>
#endif

#if USE(NICOSIA)
#include "NicosiaContentLayer.h"
#else
#include "TextureMapperPlatformLayerProxyProvider.h"
#endif

namespace WebCore {

class TextureMapperPlatformLayerProxy;
#if USE(QNX_OPENMAX_VIDEO)
class QNXOpenMAXFrame;
class QNXOpenMAXSession;
#endif

class MediaPlayerPrivateHolePunch final
    : public MediaPlayerPrivateInterface
    , public CanMakeWeakPtr<MediaPlayerPrivateHolePunch>
    , public RefCounted<MediaPlayerPrivateHolePunch>
#if USE(NICOSIA)
    , public Nicosia::ContentLayer::Client
#else
    , public PlatformLayer
#endif
{
    WTF_MAKE_FAST_ALLOCATED;
public:
    explicit MediaPlayerPrivateHolePunch(MediaPlayer*);
    ~MediaPlayerPrivateHolePunch();

    void ref() final { RefCounted::ref(); }
    void deref() final { RefCounted::deref(); }

    static void registerMediaEngine(MediaEngineRegistrar);
    static void getSupportedTypes(HashSet<String>&);
    static MediaPlayer::SupportsType supportsType(
        const MediaEngineSupportParameters&);

    void load(const String&) final;
#if ENABLE(MEDIA_SOURCE)
    void load(const URL&, const ContentType&, MediaSourcePrivateClient&) final { }
#endif
#if ENABLE(MEDIA_STREAM)
    void load(MediaStreamPrivate&) final { }
#endif
    void cancelLoad() final;

    void prepareToPlay() final;
    void play() final;
    void pause() final;
    bool paused() const final { return m_paused; }

    PlatformLayer* platformLayer() const final;
    FloatSize naturalSize() const final { return m_naturalSize; }
    bool hasVideo() const final { return m_hasVideo; }
    bool hasAudio() const final { return m_hasAudio; }

    float duration() const final { return static_cast<float>(m_duration); }
    float currentTime() const final { return static_cast<float>(m_currentTime); }
    bool seeking() const final { return m_seeking; }
    void seekToTarget(const SeekTarget&) final;

    void setVolume(float) final;
    void setMuted(bool) final;
    void setPreload(MediaPlayer::Preload) final;
    void setPageIsVisible(bool, String&&) final;

    MediaPlayer::NetworkState networkState() const final { return m_networkState; }
    MediaPlayer::ReadyState readyState() const final { return m_readyState; }
    const PlatformTimeRanges& buffered() const final { return PlatformTimeRanges::emptyRanges(); }
    bool didLoadingProgress() const final { return false; }

    void setPresentationSize(const IntSize&) final;
    void paint(GraphicsContext&, const FloatRect&) final { }
    DestinationColorSpace colorSpace() final { return DestinationColorSpace::SRGB(); }
    bool supportsFullscreen() const final { return true; }
    bool supportsAcceleratedRendering() const final { return true; }
    bool shouldIgnoreIntrinsicSize() final { return false; }
    unsigned decodedFrameCount() const final;
    unsigned droppedFrameCount() const final;

    void swapBuffersIfNeeded() final;
#if !USE(NICOSIA)
    RefPtr<TextureMapperPlatformLayerProxy> proxy() const final;
#endif

private:
    friend class MediaPlayerFactoryHolePunch;

    void notifyReadyState();
    void setNetworkState(MediaPlayer::NetworkState);
    void setReadyState(MediaPlayer::ReadyState);
    void pushBlankBuffer();

#if USE(QNX_OPENMAX_VIDEO)
    bool ensureMediaReady();
    bool startDownload();
    bool finishDownloadIfNeeded();
    bool createSession(const CString&);
    void destroyPlayback();
    void startOpenMAXPollTimer();
    void pollPlayer();
    void updateClock();
    void updateClockIfDue(bool force = false);
    bool scheduleFrameForCompositor(Ref<QNXOpenMAXFrame>&&);
    bool scheduleCompositorUpload(unsigned delayMilliseconds = 0);
    void completeCompositorUpload();
    void pushTextureToCompositor();
#endif

    ThreadSafeWeakPtr<MediaPlayer> m_player;
    IntSize m_presentationSize;
    FloatSize m_naturalSize { 720, 720 };
    RunLoop::Timer m_readyTimer;
#if USE(QNX_OPENMAX_VIDEO)
    RunLoop::Timer m_pollTimer;
#endif
    MediaPlayer::NetworkState m_networkState { MediaPlayer::NetworkState::Empty };
    MediaPlayer::ReadyState m_readyState { MediaPlayer::ReadyState::HaveNothing };
    bool m_paused { true };
    bool m_hasVideo { true };
    bool m_hasAudio { true };
    std::atomic<bool> m_pageVisible { true };
    bool m_seeking { false };
    double m_duration { 0 };
    double m_currentTime { 0 };
    float m_volume { 1 };
    bool m_muted { false };
    MediaPlayer::Preload m_preload { MediaPlayer::Preload::Auto };

#if USE(QNX_OPENMAX_VIDEO)
    String m_url;
    RefPtr<QNXOpenMAXSession> m_session;
    RefPtr<QNXOpenMAXFrame> m_pendingFrame;
    Lock m_frameLock;
    RefPtr<QNXOpenMAXFrame> m_frameForUpload WTF_GUARDED_BY_LOCK(m_frameLock);
    bool m_compositorUploadPending WTF_GUARDED_BY_LOCK(m_frameLock) { false };
    BB10QNXMediaDownload* m_download { nullptr };
    bool m_downloadPending { false };
    bool m_playWhenReady { false };
    bool m_seenFirstFrame { false };
    uint64_t m_decodedFrames { 0 };
    uint64_t m_presentedFrames { 0 };
    std::atomic<uint64_t> m_uploadedFrames { 0 };
    std::atomic<uint64_t> m_compositorPosts { 0 };
    std::atomic<uint64_t> m_compositorCallbacks { 0 };
    std::atomic<uint64_t> m_compositorCallbackUS { 0 };
    std::atomic<uint64_t> m_compositorPostedAtUS { 0 };
    std::atomic<uint64_t> m_compositorQueueWaitUS { 0 };
    std::atomic<uint64_t> m_compositorQueueWaitMaxUS { 0 };
    std::atomic<uint64_t> m_compositorQueueWaitSamples { 0 };
    std::atomic<uint64_t> m_compositorHeartbeatPosts { 0 };
    std::atomic<uint64_t> m_compositorEmptyCallbacks { 0 };
    std::atomic<bool> m_compositorHeartbeatActive { false };
    uint64_t m_lateDroppedFrames { 0 };
    uint64_t m_coalescedFrames { 0 };
    uint64_t m_pollCalls { 0 };
    uint64_t m_noFrameReports { 0 };
    bool m_playStarted { false };
    bool m_ptsClockStarted { false };
    bool m_sawEndOfStream { false };
    bool m_durationProbeAttempted { false };
    int64_t m_ptsClockAnchorUS { 0 };
    std::chrono::steady_clock::time_point m_playStartedAt;
    std::chrono::steady_clock::time_point m_ptsClockStartedAt;
    std::chrono::steady_clock::time_point m_lastClockUpdatedAt;
    double m_lastNotifiedTime { -1 };
    char m_localMediaPath[256] { };
#endif

#if USE(TEXTURE_MAPPER)
#if USE(NICOSIA)
    Ref<Nicosia::ContentLayer> m_nicosiaLayer;
#else
    RefPtr<TextureMapperPlatformLayerProxy> m_platformLayerProxy;
#endif
#endif
};

} // namespace WebCore

#endif // USE(EXTERNAL_HOLEPUNCH)
