/*
 * SPDX-License-Identifier: LGPL-2.1-or-later
 * Native QNX QSA audio sink for BB10Browser44's GStreamer runtime.
 */
#include <errno.h>
#include <gst/audio/gstaudiosink.h>
#include <gst/audio/audio.h>
#include <gst/gst.h>
#include <stdint.h>
#include <string.h>
#include <sys/asoundlib.h>

#ifndef PACKAGE
#define PACKAGE "bb10browser44-qnxaudio"
#endif

#define GST_TYPE_QNX_AUDIO_SINK (gst_qnx_audio_sink_get_type())
#define GST_QNX_AUDIO_SINK(obj) \
    (G_TYPE_CHECK_INSTANCE_CAST((obj), GST_TYPE_QNX_AUDIO_SINK, GstQnxAudioSink))

typedef struct _GstQnxAudioSink {
    GstAudioSink parent;
    GMutex pcm_lock;
    snd_pcm_t *pcm;
    guint bytes_per_frame;
    guint fragment_bytes;
} GstQnxAudioSink;

typedef struct _GstQnxAudioSinkClass {
    GstAudioSinkClass parent_class;
} GstQnxAudioSinkClass;

G_DEFINE_TYPE(GstQnxAudioSink, gst_qnx_audio_sink, GST_TYPE_AUDIO_SINK)

GST_DEBUG_CATEGORY_STATIC(gst_qnx_audio_sink_debug);
#define GST_CAT_DEFAULT gst_qnx_audio_sink_debug

/* QSA's plugin layer owns internal linked lists while a PCM handle is opened
 * and closed.  YouTube can replace the advertisement pipeline with the main
 * video pipeline on another GStreamer thread, so protect both a handle's I/O
 * lifetime and process-wide open/close operations. */
static GMutex qnx_audio_lifecycle_lock;
static const char qnx_audio_lifecycle_contract[] __attribute__((used)) =
    "BB10_QNX_AUDIO_PCM_SERIALIZATION_R2";

static GstStaticPadTemplate qnx_audio_sink_template =
GST_STATIC_PAD_TEMPLATE("sink", GST_PAD_SINK, GST_PAD_ALWAYS,
    GST_STATIC_CAPS("audio/x-raw, "
        "format = (string) S16LE, "
        "layout = (string) interleaved, "
        "rate = (int) [ 8000, 96000 ], "
        "channels = (int) [ 1, 2 ]"));

static gboolean gst_qnx_audio_sink_open(GstAudioSink *audio_sink)
{
    GstQnxAudioSink *sink = GST_QNX_AUDIO_SINK(audio_sink);
    snd_pcm_t *pcm = NULL;
    int card = 0;
    int device = 0;
    int open_errno = 0;
    gboolean already_open;

    g_mutex_lock(&qnx_audio_lifecycle_lock);
    g_mutex_lock(&sink->pcm_lock);
    already_open = sink->pcm != NULL;
    if (already_open) {
        g_mutex_unlock(&sink->pcm_lock);
        g_mutex_unlock(&qnx_audio_lifecycle_lock);
        return TRUE;
    }
    if (snd_pcm_open_preferred(&pcm, &card, &device,
            SND_PCM_OPEN_PLAYBACK) < 0) {
        open_errno = errno;
        g_mutex_unlock(&sink->pcm_lock);
        g_mutex_unlock(&qnx_audio_lifecycle_lock);
        GST_ELEMENT_ERROR(sink, RESOURCE, OPEN_WRITE,
            ("Could not open the preferred QNX playback device"),
            ("snd_pcm_open_preferred failed: errno=%d (%s)", open_errno,
                strerror(open_errno)));
        return FALSE;
    }
    snd_pcm_plugin_set_disable(pcm, PLUGIN_DISABLE_MMAP);
    sink->pcm = pcm;
    g_mutex_unlock(&sink->pcm_lock);
    g_mutex_unlock(&qnx_audio_lifecycle_lock);
    GST_INFO_OBJECT(sink, "opened QNX playback card=%d device=%d",
        card, device);
    return TRUE;
}

static gboolean gst_qnx_audio_sink_prepare(GstAudioSink *audio_sink,
    GstAudioRingBufferSpec *spec)
{
    GstQnxAudioSink *sink = GST_QNX_AUDIO_SINK(audio_sink);
    snd_pcm_channel_params_t params;
    snd_pcm_channel_setup_t setup;
    guint fragment_bytes;
    guint bytes_per_frame;
    guint prepared_fragment_bytes = 0;
    guint prepared_segment_total = 0;
    int prepare_errno = 0;
    const char *prepare_failure = NULL;
    gboolean prepared = FALSE;

    if (GST_AUDIO_INFO_FORMAT(&spec->info) != GST_AUDIO_FORMAT_S16LE)
        return FALSE;

    bytes_per_frame = GST_AUDIO_INFO_BPF(&spec->info);
    if (!bytes_per_frame)
        return FALSE;
    fragment_bytes = 4096 - (4096 % bytes_per_frame);
    if (!fragment_bytes)
        return FALSE;

    g_mutex_lock(&sink->pcm_lock);
    if (!sink->pcm)
        goto done;

    memset(&params, 0, sizeof(params));
    params.channel = SND_PCM_CHANNEL_PLAYBACK;
    params.mode = SND_PCM_MODE_BLOCK;
    params.start_mode = SND_PCM_START_FULL;
    params.stop_mode = SND_PCM_STOP_STOP;
    params.buf.block.frag_size = (int32_t)fragment_bytes;
    params.buf.block.frags_min = 1;
    params.buf.block.frags_max = 8;
    params.format.interleave = 1;
    params.format.format = SND_PCM_SFMT_S16_LE;
    params.format.rate = (int32_t)GST_AUDIO_INFO_RATE(&spec->info);
    params.format.voices = (int32_t)GST_AUDIO_INFO_CHANNELS(&spec->info);

    if (snd_pcm_plugin_params(sink->pcm, &params) < 0) {
        prepare_errno = errno;
        prepare_failure = "snd_pcm_plugin_params";
        goto done;
    }

    memset(&setup, 0, sizeof(setup));
    setup.channel = SND_PCM_CHANNEL_PLAYBACK;
    setup.mode = SND_PCM_MODE_BLOCK;
    if (snd_pcm_plugin_setup(sink->pcm, &setup) < 0 ||
            snd_pcm_plugin_prepare(sink->pcm,
                SND_PCM_CHANNEL_PLAYBACK) < 0) {
        prepare_errno = errno;
        prepare_failure = "snd_pcm_plugin_setup/prepare";
        goto done;
    }

    prepared_fragment_bytes = setup.buf.block.frag_size > 0 ?
        (guint)setup.buf.block.frag_size : fragment_bytes;
    prepared_fragment_bytes -= prepared_fragment_bytes % bytes_per_frame;
    if (!prepared_fragment_bytes)
        prepared_fragment_bytes = fragment_bytes;
    prepared_segment_total = setup.buf.block.frags > 1 ?
        (guint)setup.buf.block.frags : 8;
    sink->bytes_per_frame = bytes_per_frame;
    sink->fragment_bytes = prepared_fragment_bytes;
    spec->segsize = prepared_fragment_bytes;
    spec->segtotal = prepared_segment_total;
    prepared = TRUE;

done:
    if (!prepared) {
        sink->bytes_per_frame = 0;
        sink->fragment_bytes = 0;
    }
    g_mutex_unlock(&sink->pcm_lock);

    if (!prepared) {
        if (prepare_failure) {
            GST_ELEMENT_ERROR(sink, RESOURCE, SETTINGS,
                ("Could not prepare the QNX playback device"),
                ("%s failed: errno=%d (%s)", prepare_failure,
                    prepare_errno, strerror(prepare_errno)));
        }
        return FALSE;
    }
    GST_INFO_OBJECT(sink,
        "prepared QNX playback rate=%d channels=%d bpf=%u fragment=%u total=%u",
        GST_AUDIO_INFO_RATE(&spec->info),
        GST_AUDIO_INFO_CHANNELS(&spec->info), bytes_per_frame,
        prepared_fragment_bytes, prepared_segment_total);
    return TRUE;
}

/* The caller owns pcm_lock. */
static gboolean gst_qnx_audio_sink_recover_locked(GstQnxAudioSink *sink)
{
    snd_pcm_channel_status_t status;

    if (!sink->pcm)
        return FALSE;
    memset(&status, 0, sizeof(status));
    status.channel = SND_PCM_CHANNEL_PLAYBACK;
    if (snd_pcm_plugin_status(sink->pcm, &status) < 0)
        return FALSE;
    if (status.status == SND_PCM_STATUS_READY ||
            status.status == SND_PCM_STATUS_UNDERRUN)
        return snd_pcm_plugin_prepare(sink->pcm,
            SND_PCM_CHANNEL_PLAYBACK) >= 0;
    return status.status == SND_PCM_STATUS_RUNNING;
}

static gint gst_qnx_audio_sink_write(GstAudioSink *audio_sink,
    gpointer data, guint length)
{
    GstQnxAudioSink *sink = GST_QNX_AUDIO_SINK(audio_sink);
    const guint8 *bytes = (const guint8 *)data;
    guint remaining = length;
    guint retries = 0;
    int write_errno = 0;
    gboolean write_failed = FALSE;

    g_mutex_lock(&sink->pcm_lock);
    if (!sink->pcm) {
        g_mutex_unlock(&sink->pcm_lock);
        return -1;
    }
    while (remaining) {
        ssize_t written = snd_pcm_plugin_write(sink->pcm, bytes, remaining);
        if (written > 0) {
            bytes += written;
            remaining -= (guint)written;
            retries = 0;
            continue;
        }
        if (errno == EINTR)
            continue;
        write_errno = errno;
        if (++retries > 4 ||
                !gst_qnx_audio_sink_recover_locked(sink)) {
            write_failed = TRUE;
            break;
        }
    }
    g_mutex_unlock(&sink->pcm_lock);
    if (write_failed) {
        GST_ELEMENT_ERROR(sink, RESOURCE, WRITE,
            ("Could not write audio to the QNX playback device"),
            ("snd_pcm_plugin_write failed: errno=%d (%s)", write_errno,
                strerror(write_errno)));
        return -1;
    }
    return (gint)length;
}

static guint gst_qnx_audio_sink_delay(GstAudioSink *audio_sink)
{
    GstQnxAudioSink *sink = GST_QNX_AUDIO_SINK(audio_sink);
    snd_pcm_channel_status_t status;
    uint64_t queued;
    guint delay = 0;

    g_mutex_lock(&sink->pcm_lock);
    if (!sink->pcm || !sink->bytes_per_frame)
        goto done;
    memset(&status, 0, sizeof(status));
    status.channel = SND_PCM_CHANNEL_PLAYBACK;
    if (snd_pcm_plugin_status(sink->pcm, &status) < 0)
        goto done;
    queued = status.count > 0 ? (uint32_t)status.count : 0;
    queued += status.subbuffered;
    delay = (guint)(queued / sink->bytes_per_frame);

done:
    g_mutex_unlock(&sink->pcm_lock);
    return delay;
}

static void gst_qnx_audio_sink_reset(GstAudioSink *audio_sink)
{
    GstQnxAudioSink *sink = GST_QNX_AUDIO_SINK(audio_sink);

    g_mutex_lock(&sink->pcm_lock);
    if (sink->pcm) {
        snd_pcm_plugin_flush(sink->pcm, SND_PCM_CHANNEL_PLAYBACK);
        snd_pcm_plugin_prepare(sink->pcm, SND_PCM_CHANNEL_PLAYBACK);
    }
    g_mutex_unlock(&sink->pcm_lock);
}

static gboolean gst_qnx_audio_sink_unprepare(GstAudioSink *audio_sink)
{
    gst_qnx_audio_sink_reset(audio_sink);
    return TRUE;
}

static gboolean gst_qnx_audio_sink_close(GstAudioSink *audio_sink)
{
    GstQnxAudioSink *sink = GST_QNX_AUDIO_SINK(audio_sink);
    snd_pcm_t *pcm;

    g_mutex_lock(&qnx_audio_lifecycle_lock);
    g_mutex_lock(&sink->pcm_lock);
    pcm = sink->pcm;
    /* Detach first so a re-entrant or repeated close cannot observe the
     * handle while QSA tears down its plugin list. */
    sink->pcm = NULL;
    sink->bytes_per_frame = 0;
    sink->fragment_bytes = 0;
    if (pcm)
        snd_pcm_close(pcm);
    g_mutex_unlock(&sink->pcm_lock);
    g_mutex_unlock(&qnx_audio_lifecycle_lock);
    return TRUE;
}

static void gst_qnx_audio_sink_finalize(GObject *object)
{
    GstQnxAudioSink *sink = GST_QNX_AUDIO_SINK(object);

    /* Normal state teardown closes the device first. Keep finalization
     * idempotent for construction/state-change failure paths. */
    gst_qnx_audio_sink_close(GST_AUDIO_SINK(sink));
    g_mutex_clear(&sink->pcm_lock);
    G_OBJECT_CLASS(gst_qnx_audio_sink_parent_class)->finalize(object);
}

static void gst_qnx_audio_sink_class_init(GstQnxAudioSinkClass *klass)
{
    GObjectClass *object_class = G_OBJECT_CLASS(klass);
    GstElementClass *element_class = GST_ELEMENT_CLASS(klass);
    GstAudioSinkClass *audio_sink_class = GST_AUDIO_SINK_CLASS(klass);

    object_class->finalize = gst_qnx_audio_sink_finalize;

    gst_element_class_set_static_metadata(element_class,
        "QNX QSA audio sink", "Sink/Audio",
        "Renders interleaved PCM audio through the native QNX QSA device",
        "BB10Browser44");
    gst_element_class_add_static_pad_template(element_class,
        &qnx_audio_sink_template);

    audio_sink_class->open = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_open);
    audio_sink_class->prepare = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_prepare);
    audio_sink_class->unprepare =
        GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_unprepare);
    audio_sink_class->close = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_close);
    audio_sink_class->write = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_write);
    audio_sink_class->delay = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_delay);
    audio_sink_class->reset = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_reset);
    audio_sink_class->pause = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_reset);
    audio_sink_class->stop = GST_DEBUG_FUNCPTR(gst_qnx_audio_sink_reset);
}

static void gst_qnx_audio_sink_init(GstQnxAudioSink *sink)
{
    g_mutex_init(&sink->pcm_lock);
    sink->pcm = NULL;
    sink->bytes_per_frame = 0;
    sink->fragment_bytes = 0;
}

static gboolean plugin_init(GstPlugin *plugin)
{
    GST_DEBUG_CATEGORY_INIT(gst_qnx_audio_sink_debug, "qnxaudiosink", 0,
        "QNX QSA audio sink");
    GST_INFO("QNX audio lifecycle contract=%s",
        qnx_audio_lifecycle_contract);
    return gst_element_register(plugin, "qnxaudiosink",
        GST_RANK_PRIMARY + 20, GST_TYPE_QNX_AUDIO_SINK);
}

GST_PLUGIN_DEFINE(GST_VERSION_MAJOR, GST_VERSION_MINOR, qnxaudio,
    "Native QNX QSA audio output", plugin_init, "1.0.0", "LGPL",
    "BB10Browser44", "https://github.com/blackberry")
