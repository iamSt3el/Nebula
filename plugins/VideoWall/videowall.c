#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <malloc.h>
#include <math.h>
#include <poll.h>
#include <signal.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/timerfd.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>

#include <libavcodec/avcodec.h>
#include <libavformat/avformat.h>
#include <libavutil/hwcontext.h>
#include <libavutil/hwcontext_vaapi.h>
#include <va/va.h>
#include <va/va_drmcommon.h>
#include <wayland-client.h>

#include "alpha-modifier-v1-client-protocol.h"
#include "linux-dmabuf-v1-client-protocol.h"
#include "viewporter-client-protocol.h"
#include "wlr-layer-shell-unstable-v1-client-protocol.h"

#define MAX_CLIENTS 8

struct vpp {
    VAConfigID cfg;
    VAContextID ctx;
    VASurfaceID surf[3];
    struct wl_buffer *buf[3];
    bool busy[3];
    int nsurf, w, h, shown;
};

struct output {
    struct wl_list link;
    uint32_t global;
    struct wl_output *wl;
    struct wl_surface *surface;
    struct zwlr_layer_surface_v1 *layer;
    struct wp_viewport *viewport;
    struct wp_alpha_modifier_surface_v1 *alpha;
    struct wl_callback *cb;
    int w, h;
    bool configured, opaque, view_set;
    double vu, vv, vw, vh;
    char name[64];
};

struct dec {
    AVFormatContext *fmt;
    AVCodecContext *ctx;
    AVBufferRef *hw;
    AVPacket *pkt;
    VADisplay va;
    int stream;
    AVRational tb;
    int64_t start_ts;
    double start, fps, frame_dur;
    double loop_off, max_t, last_t;
    bool eof;
    AVFrame *ahead;
    double ahead_t, ahead_ft;
};

struct still {
    struct wl_buffer *buffer;
    uint8_t *map;
    size_t size;
    int w, h;
};

struct client {
    int fd;
    char buf[2048];
    size_t len;
};

static struct {
    struct wl_display *dpy;
    struct wl_registry *reg;
    struct wl_compositor *comp;
    struct wl_shm *shm;
    struct zwlr_layer_shell_v1 *layers;
    struct zwp_linux_dmabuf_v1 *dmabuf;
    struct wp_viewporter *viewporter;
    struct wp_alpha_modifier_v1 *alpha_mgr;
    struct wl_list outputs;

    struct dec dec;
    bool dec_open;
    struct vpp vpp;
    struct still still;

    struct wl_buffer *cur;
    int cur_w, cur_h;
    double media, file_t;

    char path[PATH_MAX];
    char next_path[PATH_MAX];
    char device[256];
    char sock_path[sizeof(((struct sockaddr_un *)0)->sun_path)];
    double speed, sleep_after;
    int fps_cap;
    bool playing, asleep, ready_sent;

    int tick_fd, sleep_fd, listen_fd, fade_fd;
    double fade_from, fade_to, fade_t0, fade_dur, fade_in_ms;
    bool fade_notify;
    struct client clients[MAX_CLIENTS];
    double last_tick;
    volatile sig_atomic_t quit;
} E;

static double now_s(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec + ts.tv_nsec / 1e9;
}

static void broadcast(const char *fmt, ...)
{
    char line[PATH_MAX + 64];
    va_list ap;
    va_start(ap, fmt);
    int n = vsnprintf(line, sizeof line - 1, fmt, ap);
    va_end(ap);
    if (n < 0)
        return;
    if (n > (int)sizeof line - 2)
        n = sizeof line - 2;
    line[n++] = '\n';
    for (int i = 0; i < MAX_CLIENTS; i++)
        if (E.clients[i].fd > 0 && send(E.clients[i].fd, line, n, MSG_NOSIGNAL | MSG_DONTWAIT) < 0 && errno != EAGAIN) {
            close(E.clients[i].fd);
            E.clients[i].fd = 0;
        }
    if (strncmp(line, "error", 5) == 0)
        fputs(line, stderr);
}

static const char *state_name(void)
{
    return E.asleep ? "asleep" : E.playing ? "playing" : "paused";
}

static void arm(int fd, double secs, bool repeat)
{
    struct itimerspec it = {0};
    if (secs > 0) {
        it.it_value.tv_sec = (time_t)secs;
        it.it_value.tv_nsec = (long)((secs - (time_t)secs) * 1e9);
        if (it.it_value.tv_sec == 0 && it.it_value.tv_nsec == 0)
            it.it_value.tv_nsec = 1;
        if (repeat)
            it.it_interval = it.it_value;
    }
    timerfd_settime(fd, 0, &it, NULL);
}

static void frame_done(void *data, struct wl_callback *cb, uint32_t t)
{
    (void)t;
    struct output *o = data;
    wl_callback_destroy(cb);
    if (o->cb == cb)
        o->cb = NULL;
}

static const struct wl_callback_listener frame_listener = {.done = frame_done};

static double ease(double x)
{
    return x <= 0 ? 0 : x >= 1 ? 1 : x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2;
}

static double alpha_now(void)
{
    if (E.fade_dur <= 0)
        return E.fade_to;
    return E.fade_from + (E.fade_to - E.fade_from) * ease((now_s() - E.fade_t0) / E.fade_dur);
}

static void apply_alpha(struct output *o)
{
    double a = alpha_now();
    if (E.alpha_mgr && !o->alpha && o->surface)
        o->alpha = wp_alpha_modifier_v1_get_surface(E.alpha_mgr, o->surface);
    if (o->alpha)
        wp_alpha_modifier_surface_v1_set_multiplier(o->alpha, (uint32_t)(fmin(1, fmax(0, a)) * UINT32_MAX));
    bool opaque = !o->alpha || a >= 0.999;
    if (opaque != o->opaque && o->w > 0 && o->h > 0) {
        o->opaque = opaque;
        if (opaque) {
            struct wl_region *r = wl_compositor_create_region(E.comp);
            wl_region_add(r, 0, 0, o->w, o->h);
            wl_surface_set_opaque_region(o->surface, r);
            wl_region_destroy(r);
        } else
            wl_surface_set_opaque_region(o->surface, NULL);
    }
}

static void apply_view(struct output *o)
{
    int32_t bw = wl_fixed_from_int(E.cur_w), bh = wl_fixed_from_int(E.cur_h);
    int32_t fx, fy, fw, fh;
    if (o->view_set) {
        double vw = fmin(1, fmax(0.01, o->vw)), vh = fmin(1, fmax(0.01, o->vh));
        double vu = fmin(1 - vw, fmax(0, o->vu)), vv = fmin(1 - vh, fmax(0, o->vv));
        fx = wl_fixed_from_double(vu * E.cur_w);
        fy = wl_fixed_from_double(vv * E.cur_h);
        fw = wl_fixed_from_double(vw * E.cur_w);
        fh = wl_fixed_from_double(vh * E.cur_h);
    } else {
        double s = fmax((double)o->w / E.cur_w, (double)o->h / E.cur_h);
        fw = wl_fixed_from_double(o->w / s);
        fh = wl_fixed_from_double(o->h / s);
        if (fw > bw)
            fw = bw;
        if (fh > bh)
            fh = bh;
        fx = (bw - fw) / 2;
        fy = (bh - fh) / 2;
    }
    wp_viewport_set_source(o->viewport, fx, fy, fw, fh);
    wp_viewport_set_destination(o->viewport, o->w, o->h);
}

static void attach_output(struct output *o)
{
    if (!o->configured || !E.cur || o->w <= 0 || o->h <= 0)
        return;
    apply_view(o);
    apply_alpha(o);
    wl_surface_attach(o->surface, E.cur, 0, 0);
    wl_surface_damage_buffer(o->surface, 0, 0, INT32_MAX, INT32_MAX);
    if (!o->cb) {
        o->cb = wl_surface_frame(o->surface);
        wl_callback_add_listener(o->cb, &frame_listener, o);
    }
    wl_surface_commit(o->surface);
}

static void recommit(struct output *o, bool view)
{
    if (!o->configured || !E.cur || o->w <= 0 || o->h <= 0)
        return;
    if (view)
        apply_view(o);
    apply_alpha(o);
    wl_surface_commit(o->surface);
}

static void fade(double to, double ms, bool notify)
{
    E.fade_from = alpha_now();
    E.fade_to = to;
    E.fade_t0 = now_s();
    E.fade_dur = E.alpha_mgr ? ms / 1000.0 : 0;
    E.fade_notify = notify;
    if (E.fade_dur > 0) {
        struct itimerspec it = {.it_interval = {0, 16000000}, .it_value = {0, 1000000}};
        timerfd_settime(E.fade_fd, 0, &it, NULL);
    } else {
        struct output *o;
        wl_list_for_each(o, &E.outputs, link) recommit(o, false);
        if (notify)
            broadcast("faded");
    }
}

static void on_fade(void)
{
    struct output *o;
    wl_list_for_each(o, &E.outputs, link) recommit(o, false);
    if (now_s() - E.fade_t0 < E.fade_dur)
        return;
    E.fade_dur = 0;
    struct itimerspec off = {0};
    timerfd_settime(E.fade_fd, 0, &off, NULL);
    wl_list_for_each(o, &E.outputs, link) recommit(o, false);
    if (E.fade_notify) {
        E.fade_notify = false;
        broadcast("faded");
    }
}

static void show(struct wl_buffer *b, int w, int h)
{
    E.cur = b;
    E.cur_w = w;
    E.cur_h = h;
    bool first = !E.ready_sent;
    if (first) {
        E.ready_sent = true;
        if (E.fade_in_ms > 0 && E.alpha_mgr) {
            E.fade_from = E.fade_to = 0;
            E.fade_dur = 0;
            fade(1, E.fade_in_ms, false);
        }
    }
    struct output *o;
    wl_list_for_each(o, &E.outputs, link) attach_output(o);
    if (first)
        broadcast("ready");
}

#define RGB_SURFACES 3

static void rgb_release(void *data, struct wl_buffer *b)
{
    (void)b;
    bool *busy = data;
    *busy = false;
}

static const struct wl_buffer_listener rgb_listener = {.release = rgb_release};

struct create_wait {
    struct wl_buffer *buffer;
    bool done;
};

static void params_created(void *data, struct zwp_linux_buffer_params_v1 *p, struct wl_buffer *b)
{
    (void)p;
    struct create_wait *w = data;
    w->buffer = b;
    w->done = true;
}

static void params_failed(void *data, struct zwp_linux_buffer_params_v1 *p)
{
    (void)p;
    struct create_wait *w = data;
    w->done = true;
}

static const struct zwp_linux_buffer_params_v1_listener params_listener = {
    .created = params_created,
    .failed = params_failed,
};

static struct wl_buffer *export_buffer(VASurfaceID sid, int w, int h)
{
    VADRMPRIMESurfaceDescriptor d;
    if (vaExportSurfaceHandle(E.dec.va, sid, VA_SURFACE_ATTRIB_MEM_TYPE_DRM_PRIME_2,
                              VA_EXPORT_SURFACE_READ_ONLY | VA_EXPORT_SURFACE_COMPOSED_LAYERS, &d) != VA_STATUS_SUCCESS) {
        broadcast("error export");
        return NULL;
    }
    struct zwp_linux_buffer_params_v1 *p = zwp_linux_dmabuf_v1_create_params(E.dmabuf);
    for (uint32_t i = 0; i < d.layers[0].num_planes; i++) {
        uint32_t obj = d.layers[0].object_index[i];
        uint64_t mod = d.objects[obj].drm_format_modifier;
        zwp_linux_buffer_params_v1_add(p, d.objects[obj].fd, i, d.layers[0].offset[i], d.layers[0].pitch[i],
                                       mod >> 32, mod & 0xffffffff);
    }
    struct create_wait cw = {0};
    zwp_linux_buffer_params_v1_add_listener(p, &params_listener, &cw);
    zwp_linux_buffer_params_v1_create(p, w, h, d.layers[0].drm_format, 0);
    for (uint32_t i = 0; i < d.num_objects; i++)
        close(d.objects[i].fd);
    while (!cw.done && wl_display_roundtrip(E.dpy) >= 0)
        ;
    zwp_linux_buffer_params_v1_destroy(p);
    if (!cw.buffer)
        broadcast("error dmabuf %08x", d.layers[0].drm_format);
    return cw.buffer;
}

static void vpp_close(void)
{
    struct vpp *v = &E.vpp;
    for (int i = 0; i < RGB_SURFACES; i++) {
        if (v->buf[i]) {
            if (E.cur == v->buf[i])
                E.cur = NULL;
            wl_buffer_destroy(v->buf[i]);
        }
    }
    if (v->nsurf)
        vaDestroySurfaces(E.dec.va, v->surf, v->nsurf);
    if (v->ctx != VA_INVALID_ID)
        vaDestroyContext(E.dec.va, v->ctx);
    if (v->cfg != VA_INVALID_ID)
        vaDestroyConfig(E.dec.va, v->cfg);
    memset(v, 0, sizeof *v);
    v->ctx = v->cfg = VA_INVALID_ID;
    v->shown = -1;
}

static bool vpp_open(int w, int h)
{
    struct vpp *v = &E.vpp;
    if (v->w == w && v->h == h && v->nsurf)
        return true;
    vpp_close();
    if (vaCreateConfig(E.dec.va, VAProfileNone, VAEntrypointVideoProc, NULL, 0, &v->cfg) != VA_STATUS_SUCCESS) {
        v->cfg = VA_INVALID_ID;
        broadcast("error vpp config");
        return false;
    }
    VASurfaceAttrib attr = {.type = VASurfaceAttribPixelFormat, .flags = VA_SURFACE_ATTRIB_SETTABLE};
    attr.value.type = VAGenericValueTypeInteger;
    attr.value.value.i = VA_FOURCC_BGRX;
    if (vaCreateSurfaces(E.dec.va, VA_RT_FORMAT_RGB32, w, h, v->surf, RGB_SURFACES, &attr, 1) != VA_STATUS_SUCCESS) {
        broadcast("error vpp surfaces");
        vpp_close();
        return false;
    }
    v->nsurf = RGB_SURFACES;
    if (vaCreateContext(E.dec.va, v->cfg, w, h, VA_PROGRESSIVE, v->surf, RGB_SURFACES, &v->ctx) != VA_STATUS_SUCCESS) {
        v->ctx = VA_INVALID_ID;
        broadcast("error vpp context");
        vpp_close();
        return false;
    }
    v->w = w;
    v->h = h;
    for (int i = 0; i < RGB_SURFACES; i++) {
        v->buf[i] = export_buffer(v->surf[i], w, h);
        if (!v->buf[i]) {
            vpp_close();
            return false;
        }
        wl_buffer_add_listener(v->buf[i], &rgb_listener, &v->busy[i]);
    }
    return true;
}

static VAProcColorStandardType color_standard(const AVFrame *f)
{
    switch (f->colorspace) {
    case AVCOL_SPC_BT709:
        return VAProcColorStandardBT709;
    case AVCOL_SPC_BT470BG:
    case AVCOL_SPC_SMPTE170M:
        return VAProcColorStandardBT601;
    case AVCOL_SPC_BT2020_NCL:
    case AVCOL_SPC_BT2020_CL:
        return VAProcColorStandardBT2020;
    default:
        return f->height >= 720 ? VAProcColorStandardBT709 : VAProcColorStandardBT601;
    }
}

static bool convert_frame(AVFrame *f, int slot)
{
    struct vpp *v = &E.vpp;
    VAProcPipelineParameterBuffer p = {0};
    VARectangle region = {.x = 0, .y = 0, .width = f->width, .height = f->height};
    p.surface = (VASurfaceID)(uintptr_t)f->data[3];
    p.surface_region = &region;
    p.output_region = &region;
    p.filter_flags = VA_FILTER_SCALING_HQ;
    p.surface_color_standard = color_standard(f);
    p.output_color_standard = VAProcColorStandardBT709;
    p.output_background_color = 0xff000000;
    p.input_color_properties.color_range = f->color_range == AVCOL_RANGE_JPEG ? VA_SOURCE_RANGE_FULL
                                                                              : VA_SOURCE_RANGE_REDUCED;
    p.output_color_properties.color_range = VA_SOURCE_RANGE_FULL;
    VABufferID pb;
    if (vaCreateBuffer(E.dec.va, v->ctx, VAProcPipelineParameterBufferType, sizeof p, 1, &p, &pb) != VA_STATUS_SUCCESS)
        return false;
    bool ok = vaBeginPicture(E.dec.va, v->ctx, v->surf[slot]) == VA_STATUS_SUCCESS &&
              vaRenderPicture(E.dec.va, v->ctx, &pb, 1) == VA_STATUS_SUCCESS &&
              vaEndPicture(E.dec.va, v->ctx) == VA_STATUS_SUCCESS;
    vaDestroyBuffer(E.dec.va, pb);
    return ok && vaSyncSurface(E.dec.va, v->surf[slot]) == VA_STATUS_SUCCESS;
}

static void present(AVFrame *f, double t, double ft)
{
    struct vpp *v = &E.vpp;
    E.media = t;
    E.file_t = ft;
    if (!vpp_open(f->width, f->height)) {
        av_frame_free(&f);
        return;
    }
    int slot = -1;
    for (int i = 0; i < RGB_SURFACES && slot < 0; i++)
        if (!v->busy[i] && i != v->shown)
            slot = i;
    if (slot < 0 || !convert_frame(f, slot)) {
        av_frame_free(&f);
        return;
    }
    av_frame_free(&f);
    v->busy[slot] = true;
    v->shown = slot;
    show(v->buf[slot], v->w, v->h);
}


static enum AVPixelFormat pick_format(AVCodecContext *c, const enum AVPixelFormat *f)
{
    (void)c;
    for (; *f != AV_PIX_FMT_NONE; f++)
        if (*f == AV_PIX_FMT_VAAPI)
            return *f;
    return AV_PIX_FMT_NONE;
}

static void dec_close(void)
{
    struct dec *d = &E.dec;
    av_frame_free(&d->ahead);
    if (d->va)
        vpp_close();
    avcodec_free_context(&d->ctx);
    avformat_close_input(&d->fmt);
    av_packet_free(&d->pkt);
    av_buffer_unref(&d->hw);
    memset(d, 0, sizeof *d);
    E.dec_open = false;
}

static int dec_next(AVFrame **out, double *t, double *ft)
{
    struct dec *d = &E.dec;
    AVFrame *f = av_frame_alloc();
    int empty = 0;
    for (;;) {
        int r = avcodec_receive_frame(d->ctx, f);
        if (r == 0) {
            if (f->format != AV_PIX_FMT_VAAPI) {
                av_frame_unref(f);
                continue;
            }
            int64_t pts = f->best_effort_timestamp != AV_NOPTS_VALUE ? f->best_effort_timestamp : f->pts;
            double x = pts == AV_NOPTS_VALUE ? d->last_t + d->frame_dur : pts * av_q2d(d->tb) - d->start;
            d->last_t = x;
            if (x > d->max_t)
                d->max_t = x;
            *out = f;
            *t = d->loop_off + x;
            *ft = x;
            return 0;
        }
        if (r == AVERROR_EOF) {
            if (E.next_path[0]) {
                av_frame_free(&f);
                return 1;
            }
            if (++empty > 2)
                break;
            d->loop_off += d->max_t + d->frame_dur;
            d->max_t = 0;
            d->last_t = -d->frame_dur;
            d->eof = false;
            av_seek_frame(d->fmt, d->stream, d->start_ts, AVSEEK_FLAG_BACKWARD);
            avcodec_flush_buffers(d->ctx);
            continue;
        }
        if (r != AVERROR(EAGAIN))
            break;
        if (d->eof)
            break;
        r = av_read_frame(d->fmt, d->pkt);
        if (r == AVERROR_EOF) {
            avcodec_send_packet(d->ctx, NULL);
            d->eof = true;
            continue;
        }
        if (r < 0)
            break;
        if (d->pkt->stream_index == d->stream)
            avcodec_send_packet(d->ctx, d->pkt);
        av_packet_unref(d->pkt);
    }
    av_frame_free(&f);
    return -1;
}

static bool dec_open_file(const char *path, double pos)
{
    struct dec *d = &E.dec;
    memset(d, 0, sizeof *d);
    const AVCodec *codec = NULL;
    if (avformat_open_input(&d->fmt, path, NULL, NULL) < 0) {
        broadcast("error open %s", path);
        return false;
    }
    E.dec_open = true;
    if (avformat_find_stream_info(d->fmt, NULL) < 0)
        goto fail;
    d->stream = av_find_best_stream(d->fmt, AVMEDIA_TYPE_VIDEO, -1, -1, &codec, 0);
    if (d->stream < 0 || !codec)
        goto fail;
    for (unsigned i = 0; i < d->fmt->nb_streams; i++)
        if ((int)i != d->stream)
            d->fmt->streams[i]->discard = AVDISCARD_ALL;
    AVStream *st = d->fmt->streams[d->stream];
    if (av_hwdevice_ctx_create(&d->hw, AV_HWDEVICE_TYPE_VAAPI, E.device, NULL, 0) < 0) {
        broadcast("error vaapi %s", E.device);
        dec_close();
        return false;
    }
    d->va = ((AVVAAPIDeviceContext *)((AVHWDeviceContext *)d->hw->data)->hwctx)->display;
    d->ctx = avcodec_alloc_context3(codec);
    avcodec_parameters_to_context(d->ctx, st->codecpar);
    d->ctx->hw_device_ctx = av_buffer_ref(d->hw);
    d->ctx->get_format = pick_format;
    d->ctx->extra_hw_frames = 1;
    d->ctx->thread_count = 1;
    if (avcodec_open2(d->ctx, codec, NULL) < 0)
        goto fail;
    d->pkt = av_packet_alloc();
    d->tb = st->time_base;
    AVRational fr = st->avg_frame_rate.num ? st->avg_frame_rate : st->r_frame_rate;
    d->fps = fr.num && fr.den ? av_q2d(fr) : 30;
    if (d->fps < 1 || d->fps > 240)
        d->fps = 30;
    d->frame_dur = 1.0 / d->fps;
    d->start_ts = st->start_time != AV_NOPTS_VALUE ? st->start_time : 0;
    d->start = d->start_ts * av_q2d(d->tb);
    d->last_t = -d->frame_dur;

    if (pos > 0) {
        int64_t ts = d->start_ts + (int64_t)(pos / av_q2d(d->tb));
        av_seek_frame(d->fmt, d->stream, ts, AVSEEK_FLAG_BACKWARD);
    }
    AVFrame *f = NULL;
    double t = 0, ft = 0;
    for (int n = 0; n < 2000; n++) {
        if (dec_next(&f, &t, &ft) != 0)
            break;
        if (ft >= pos - d->frame_dur * 0.5)
            break;
        av_frame_free(&f);
    }
    if (!f) {
        broadcast("error decode %s", path);
        dec_close();
        return false;
    }
    d->loop_off = 0;
    present(f, ft, ft);
    return E.vpp.shown >= 0;
fail:
    broadcast("error codec %s", path);
    dec_close();
    return false;
}

static void tick_interval(void)
{
    double fps = E.dec_open ? E.dec.fps * E.speed : 30;
    if (E.fps_cap > 0 && fps > E.fps_cap)
        fps = E.fps_cap;
    if (fps < 1)
        fps = 1;
    arm(E.tick_fd, E.playing && !E.asleep ? 1.0 / fps : 0, true);
}

static void destroy_still(void)
{
    if (E.still.map) {
        munmap(E.still.map, E.still.size);
        E.still.map = NULL;
    }
    if (!E.still.buffer)
        return;
    if (E.cur == E.still.buffer)
        E.cur = NULL;
    wl_buffer_destroy(E.still.buffer);
    E.still.buffer = NULL;
}

static bool read_rgb(VASurfaceID sid, int w, int h, uint8_t *dst, int stride)
{
    VAImageFormat fmt = {.fourcc = VA_FOURCC_BGRX, .byte_order = VA_LSB_FIRST, .bits_per_pixel = 32,
                         .depth = 24, .red_mask = 0x00ff0000, .green_mask = 0x0000ff00, .blue_mask = 0x000000ff};
    VAImage img;
    bool have = vaCreateImage(E.dec.va, &fmt, w, h, &img) == VA_STATUS_SUCCESS;
    if (have && vaGetImage(E.dec.va, sid, 0, 0, w, h, img.image_id) != VA_STATUS_SUCCESS) {
        vaDestroyImage(E.dec.va, img.image_id);
        have = false;
    }
    if (!have && vaDeriveImage(E.dec.va, sid, &img) != VA_STATUS_SUCCESS)
        return false;
    void *src = NULL;
    bool ok = vaMapBuffer(E.dec.va, img.buf, &src) == VA_STATUS_SUCCESS;
    if (ok) {
        for (int y = 0; y < h; y++)
            memcpy(dst + (size_t)y * stride, (uint8_t *)src + img.offsets[0] + (size_t)y * img.pitches[0], stride);
        vaUnmapBuffer(E.dec.va, img.buf);
    }
    vaDestroyImage(E.dec.va, img.image_id);
    return ok;
}

static bool make_still(void)
{
    struct vpp *v = &E.vpp;
    if (v->shown < 0 || !E.shm)
        return false;
    int w = v->w, h = v->h, stride = w * 4;
    size_t size = (size_t)stride * h;
    int fd = memfd_create("nebula-videowall", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, size) < 0) {
        if (fd >= 0)
            close(fd);
        return false;
    }
    uint8_t *map = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    bool ok = map != MAP_FAILED && read_rgb(v->surf[v->shown], w, h, map, stride);
    if (!ok) {
        if (map != MAP_FAILED)
            munmap(map, size);
        close(fd);
        return false;
    }
    destroy_still();
    E.still.map = map;
    E.still.size = size;
    E.still.w = w;
    E.still.h = h;
    struct wl_shm_pool *pool = wl_shm_create_pool(E.shm, fd, size);
    E.still.buffer = wl_shm_pool_create_buffer(pool, 0, w, h, stride, WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    close(fd);
    show(E.still.buffer, w, h);
    return true;
}

static void go_sleep(void)
{
    if (E.asleep || !E.dec_open)
        return;
    if (!make_still())
        return;
    wl_display_flush(E.dpy);
    dec_close();
    malloc_trim(0);
    E.asleep = true;
    arm(E.sleep_fd, 0, false);
    tick_interval();
    broadcast("state asleep");
}

static bool load(double pos)
{
    if (E.next_path[0]) {
        snprintf(E.path, sizeof E.path, "%s", E.next_path);
        E.next_path[0] = 0;
        pos = 0;
    }
    bool ok = dec_open_file(E.path, pos);
    if (ok) {
        destroy_still();
        E.asleep = false;
    }
    return ok;
}

static void set_playing(bool on)
{
    if (on && E.asleep && !load(E.file_t))
        return;
    if (on && !E.dec_open && !E.asleep && !load(0))
        return;
    E.playing = on;
    E.last_tick = now_s();
    tick_interval();
    arm(E.sleep_fd, !on && !E.asleep && E.sleep_after > 0 ? E.sleep_after : 0, false);
    broadcast("state %s", state_name());
}

static void open_path(const char *path)
{
    snprintf(E.path, sizeof E.path, "%s", path);
    if (E.dec_open)
        dec_close();
    E.ready_sent = false;
    if (!load(0))
        return;
    broadcast("file %s", E.path);
    set_playing(E.playing);
}

static void on_tick(void)
{
    double t = now_s(), dt = t - E.last_tick;
    E.last_tick = t;
    if (!E.playing || E.asleep || !E.dec_open)
        return;
    bool any = false, free_out = false;
    struct output *o;
    wl_list_for_each(o, &E.outputs, link) if (o->configured)
    {
        any = true;
        if (!o->cb)
            free_out = true;
    }
    if (!any || !free_out)
        return;
    if (dt > 0.25)
        dt = 0.25;
    E.media += dt * E.speed;
    AVFrame *best = NULL;
    double bt = 0, bft = 0;
    for (int n = 0; n < 16; n++) {
        int r = E.dec.ahead ? 0 : dec_next(&E.dec.ahead, &E.dec.ahead_t, &E.dec.ahead_ft);
        if (r == 1) {
            av_frame_free(&best);
            dec_close();
            if (load(0))
                broadcast("file %s", E.path);
            return;
        }
        if (r < 0) {
            broadcast("error decode %s", E.path);
            break;
        }
        if (E.dec.ahead_t > E.media + 0.002)
            break;
        av_frame_free(&best);
        best = E.dec.ahead;
        bt = E.dec.ahead_t;
        bft = E.dec.ahead_ft;
        E.dec.ahead = NULL;
    }
    if (best)
        present(best, bt, bft);
}

static bool snap(const char *path)
{
    int w, h;
    uint8_t *px = NULL;
    bool own = false;
    if (E.asleep && E.still.map) {
        w = E.still.w;
        h = E.still.h;
        px = E.still.map;
    } else if (E.dec_open && E.vpp.shown >= 0) {
        w = E.vpp.w;
        h = E.vpp.h;
        px = malloc((size_t)w * h * 4);
        own = true;
        if (!px || !read_rgb(E.vpp.surf[E.vpp.shown], w, h, px, w * 4)) {
            free(px);
            return false;
        }
    } else
        return false;
    char tmp[PATH_MAX + 8];
    snprintf(tmp, sizeof tmp, "%s.part", path);
    FILE *f = fopen(tmp, "wb");
    uint8_t *row = malloc((size_t)w * 3);
    bool ok = f && row && fprintf(f, "P6\n%d %d\n255\n", w, h) > 0;
    for (int y = 0; ok && y < h; y++) {
        const uint8_t *src = px + (size_t)y * w * 4;
        for (int x = 0; x < w; x++) {
            row[x * 3] = src[x * 4 + 2];
            row[x * 3 + 1] = src[x * 4 + 1];
            row[x * 3 + 2] = src[x * 4];
        }
        ok = fwrite(row, 3, w, f) == (size_t)w;
    }
    if (f && fclose(f) != 0)
        ok = false;
    free(row);
    if (own)
        free(px);
    if (ok && rename(tmp, path) == 0)
        return true;
    unlink(tmp);
    return false;
}

static void set_view(const char *arg)
{
    char name[64];
    double u, v, w, h;
    if (sscanf(arg, "%63s %lf %lf %lf %lf", name, &u, &v, &w, &h) != 5)
        return;
    struct output *o;
    wl_list_for_each(o, &E.outputs, link) if (!strcmp(name, "*") || !strcmp(name, o->name))
    {
        o->view_set = true;
        o->vu = u;
        o->vv = v;
        o->vw = w;
        o->vh = h;
        recommit(o, true);
    }
}

static void handle(int ci, char *line)
{
    char *arg = strchr(line, ' ');
    if (arg)
        *arg++ = 0;
    if (!strcmp(line, "play"))
        set_playing(true);
    else if (!strcmp(line, "pause"))
        set_playing(false);
    else if (!strcmp(line, "toggle"))
        set_playing(!E.playing || E.asleep);
    else if (!strcmp(line, "sleep")) {
        E.playing = false;
        tick_interval();
        go_sleep();
    } else if (!strcmp(line, "file") && arg)
        open_path(arg);
    else if (!strcmp(line, "next") && arg) {
        if (strcmp(arg, E.path))
            snprintf(E.next_path, sizeof E.next_path, "%s", arg);
    }
    else if (!strcmp(line, "speed") && arg) {
        double v = atof(arg);
        E.speed = v > 0.05 && v <= 4 ? v : 1;
        tick_interval();
    } else if (!strcmp(line, "fps") && arg) {
        E.fps_cap = atoi(arg);
        tick_interval();
    } else if (!strcmp(line, "sleepafter") && arg) {
        E.sleep_after = atof(arg);
        if (!E.playing && !E.asleep)
            arm(E.sleep_fd, E.sleep_after > 0 ? E.sleep_after : 0, false);
    } else if (!strcmp(line, "view") && arg)
        set_view(arg);
    else if (!strcmp(line, "fadeout"))
        fade(0, arg ? atof(arg) : 300, true);
    else if (!strcmp(line, "fadein"))
        fade(1, arg ? atof(arg) : 300, false);
    else if (!strcmp(line, "snap") && arg) {
        if (snap(arg))
            broadcast("snapped %s", arg);
        else
            broadcast("snapfail");
    } else if (!strcmp(line, "quit"))
        E.quit = 1;
    else if (!strcmp(line, "status") && ci >= 0) {
        char out[PATH_MAX + 128];
        int n = snprintf(out, sizeof out, "state %s\nfile %s\nfps %.3f\n", state_name(), E.path,
                         E.dec_open ? E.dec.fps : 0.0);
        if (n > 0)
            send(E.clients[ci].fd, out, n, MSG_NOSIGNAL | MSG_DONTWAIT);
    }
}

static void read_client(int ci)
{
    struct client *c = &E.clients[ci];
    ssize_t n = recv(c->fd, c->buf + c->len, sizeof c->buf - 1 - c->len, MSG_DONTWAIT);
    if (n <= 0) {
        if (n == 0 || (errno != EAGAIN && errno != EINTR)) {
            close(c->fd);
            c->fd = 0;
            c->len = 0;
        }
        return;
    }
    c->len += n;
    char *start = c->buf, *nl;
    while ((nl = memchr(start, '\n', c->buf + c->len - start))) {
        *nl = 0;
        if (nl > start && nl[-1] == '\r')
            nl[-1] = 0;
        handle(ci, start);
        if (!c->fd)
            return;
        start = nl + 1;
    }
    c->len -= start - c->buf;
    memmove(c->buf, start, c->len);
    if (c->len == sizeof c->buf - 1)
        c->len = 0;
}

static void layer_configure(void *data, struct zwlr_layer_surface_v1 *l, uint32_t serial, uint32_t w, uint32_t h)
{
    struct output *o = data;
    zwlr_layer_surface_v1_ack_configure(l, serial);
    bool resized = o->w != (int)w || o->h != (int)h;
    o->w = w;
    o->h = h;
    o->configured = true;
    if (resized)
        o->opaque = false;
    if (E.cur)
        attach_output(o);
    else
        wl_surface_commit(o->surface);
}

static void output_destroy(struct output *o)
{
    if (o->cb)
        wl_callback_destroy(o->cb);
    if (o->alpha)
        wp_alpha_modifier_surface_v1_destroy(o->alpha);
    if (o->viewport)
        wp_viewport_destroy(o->viewport);
    if (o->layer)
        zwlr_layer_surface_v1_destroy(o->layer);
    if (o->surface)
        wl_surface_destroy(o->surface);
    if (o->wl)
        wl_output_release(o->wl);
    wl_list_remove(&o->link);
    free(o);
}

static void layer_closed(void *data, struct zwlr_layer_surface_v1 *l)
{
    (void)l;
    struct output *o = data;
    zwlr_layer_surface_v1_destroy(o->layer);
    o->layer = NULL;
    o->configured = false;
}

static const struct zwlr_layer_surface_v1_listener layer_listener = {
    .configure = layer_configure,
    .closed = layer_closed,
};

static void output_surface(struct output *o)
{
    if (o->surface || !E.comp || !E.layers || !E.viewporter)
        return;
    o->surface = wl_compositor_create_surface(E.comp);
    struct wl_region *empty = wl_compositor_create_region(E.comp);
    wl_surface_set_input_region(o->surface, empty);
    wl_region_destroy(empty);
    o->viewport = wp_viewporter_get_viewport(E.viewporter, o->surface);
    o->layer = zwlr_layer_shell_v1_get_layer_surface(E.layers, o->surface, o->wl,
                                                     ZWLR_LAYER_SHELL_V1_LAYER_BACKGROUND, "quickshell:video");
    zwlr_layer_surface_v1_set_anchor(o->layer, ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP | ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM |
                                                   ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT |
                                                   ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT);
    zwlr_layer_surface_v1_set_size(o->layer, 0, 0);
    zwlr_layer_surface_v1_set_exclusive_zone(o->layer, -1);
    zwlr_layer_surface_v1_set_keyboard_interactivity(o->layer, ZWLR_LAYER_SURFACE_V1_KEYBOARD_INTERACTIVITY_NONE);
    zwlr_layer_surface_v1_add_listener(o->layer, &layer_listener, o);
    wl_surface_commit(o->surface);
}

static void out_geometry(void *d, struct wl_output *w, int32_t x, int32_t y, int32_t pw, int32_t ph, int32_t sub,
                         const char *make, const char *model, int32_t tr)
{
    (void)d, (void)w, (void)x, (void)y, (void)pw, (void)ph, (void)sub, (void)make, (void)model, (void)tr;
}

static void out_mode(void *d, struct wl_output *w, uint32_t f, int32_t mw, int32_t mh, int32_t r)
{
    (void)d, (void)w, (void)f, (void)mw, (void)mh, (void)r;
}

static void out_done(void *d, struct wl_output *w)
{
    (void)d, (void)w;
}

static void out_scale(void *d, struct wl_output *w, int32_t f)
{
    (void)d, (void)w, (void)f;
}

static void out_name(void *d, struct wl_output *w, const char *name)
{
    (void)w;
    struct output *o = d;
    snprintf(o->name, sizeof o->name, "%s", name);
}

static void out_desc(void *d, struct wl_output *w, const char *desc)
{
    (void)d, (void)w, (void)desc;
}

static const struct wl_output_listener out_listener = {
    .geometry = out_geometry, .mode = out_mode, .done = out_done, .scale = out_scale, .name = out_name,
    .description = out_desc};

static void reg_global(void *data, struct wl_registry *r, uint32_t name, const char *iface, uint32_t ver)
{
    (void)data;
    if (!strcmp(iface, wl_compositor_interface.name))
        E.comp = wl_registry_bind(r, name, &wl_compositor_interface, ver < 4 ? ver : 4);
    else if (!strcmp(iface, wl_shm_interface.name))
        E.shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
    else if (!strcmp(iface, zwlr_layer_shell_v1_interface.name))
        E.layers = wl_registry_bind(r, name, &zwlr_layer_shell_v1_interface, ver < 4 ? ver : 4);
    else if (!strcmp(iface, zwp_linux_dmabuf_v1_interface.name) && ver >= 3)
        E.dmabuf = wl_registry_bind(r, name, &zwp_linux_dmabuf_v1_interface, 3);
    else if (!strcmp(iface, wp_viewporter_interface.name))
        E.viewporter = wl_registry_bind(r, name, &wp_viewporter_interface, 1);
    else if (!strcmp(iface, wp_alpha_modifier_v1_interface.name))
        E.alpha_mgr = wl_registry_bind(r, name, &wp_alpha_modifier_v1_interface, 1);
    else if (!strcmp(iface, wl_output_interface.name) && ver >= 3) {
        struct output *o = calloc(1, sizeof *o);
        o->global = name;
        o->wl = wl_registry_bind(r, name, &wl_output_interface, ver < 4 ? ver : 4);
        wl_output_add_listener(o->wl, &out_listener, o);
        wl_list_insert(E.outputs.prev, &o->link);
        output_surface(o);
    }
}

static void reg_remove(void *data, struct wl_registry *r, uint32_t name)
{
    (void)data;
    (void)r;
    struct output *o, *tmp;
    wl_list_for_each_safe(o, tmp, &E.outputs, link) if (o->global == name) output_destroy(o);
}

static const struct wl_registry_listener reg_listener = {.global = reg_global, .global_remove = reg_remove};

static void on_signal(int s)
{
    (void)s;
    E.quit = 1;
}

static int open_socket(void)
{
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | SOCK_NONBLOCK, 0);
    struct sockaddr_un a = {.sun_family = AF_UNIX};
    snprintf(a.sun_path, sizeof a.sun_path, "%s", E.sock_path);
    unlink(E.sock_path);
    if (fd < 0 || bind(fd, (struct sockaddr *)&a, sizeof a) < 0 || listen(fd, 4) < 0) {
        perror("nebula-videowall: socket");
        if (fd >= 0)
            close(fd);
        return -1;
    }
    return fd;
}

static void usage(void)
{
    fputs("usage: nebula-videowall [--socket PATH] [--device NODE] [--speed X] [--fps N] [--sleep-after S] [--fade-in MS] [--view \"OUTPUT U V W H\"]... [--paused] FILE\n",
          stderr);
}

int main(int argc, char **argv)
{
    E.speed = 1;
    E.sleep_after = 20;
    E.playing = true;
    E.fade_to = 1;
    E.fade_in_ms = 350;
    snprintf(E.device, sizeof E.device, "/dev/dri/renderD128");
    const char *rt = getenv("XDG_RUNTIME_DIR");
    snprintf(E.sock_path, sizeof E.sock_path, "%s/nebula-videowall.sock", rt ? rt : "/tmp");
    const char *file = NULL;
    const char *views[8];
    int nviews = 0;
    for (int i = 1; i < argc; i++) {
        const char *a = argv[i];
        bool more = i + 1 < argc;
        if (!strcmp(a, "--socket") && more)
            snprintf(E.sock_path, sizeof E.sock_path, "%s", argv[++i]);
        else if (!strcmp(a, "--device") && more)
            snprintf(E.device, sizeof E.device, "%s", argv[++i]);
        else if (!strcmp(a, "--speed") && more)
            E.speed = atof(argv[++i]);
        else if (!strcmp(a, "--fps") && more)
            E.fps_cap = atoi(argv[++i]);
        else if (!strcmp(a, "--sleep-after") && more)
            E.sleep_after = atof(argv[++i]);
        else if (!strcmp(a, "--view") && more) {
            if (nviews < 8)
                views[nviews++] = argv[i + 1];
            i++;
        } else if (!strcmp(a, "--fade-in") && more)
            E.fade_in_ms = atof(argv[++i]);
        else if (!strcmp(a, "--paused"))
            E.playing = false;
        else if (a[0] == '-') {
            usage();
            return 2;
        } else
            file = a;
    }
    if (!file) {
        usage();
        return 2;
    }
    if (E.speed <= 0.05 || E.speed > 4)
        E.speed = 1;
    snprintf(E.path, sizeof E.path, "%s", file);
    av_log_set_level(AV_LOG_ERROR);

    struct sigaction sa = {.sa_handler = on_signal};
    sigaction(SIGTERM, &sa, NULL);
    sigaction(SIGINT, &sa, NULL);
    signal(SIGPIPE, SIG_IGN);

    wl_list_init(&E.outputs);
    E.vpp.ctx = E.vpp.cfg = VA_INVALID_ID;
    E.vpp.shown = -1;
    E.dpy = wl_display_connect(NULL);
    if (!E.dpy) {
        fputs("nebula-videowall: no wayland display\n", stderr);
        return 1;
    }
    E.reg = wl_display_get_registry(E.dpy);
    wl_registry_add_listener(E.reg, &reg_listener, NULL);
    wl_display_roundtrip(E.dpy);
    if (!E.comp || !E.layers || !E.dmabuf || !E.viewporter) {
        fprintf(stderr, "nebula-videowall: compositor lacks%s%s%s%s\n", E.comp ? "" : " wl_compositor",
                E.layers ? "" : " layer-shell", E.dmabuf ? "" : " linux-dmabuf v3", E.viewporter ? "" : " viewporter");
        return 1;
    }
    struct output *o;
    wl_list_for_each(o, &E.outputs, link) output_surface(o);
    wl_display_roundtrip(E.dpy);
    for (int i = 0; i < nviews; i++)
        set_view(views[i]);

    E.tick_fd = timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC | TFD_NONBLOCK);
    E.sleep_fd = timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC | TFD_NONBLOCK);
    E.fade_fd = timerfd_create(CLOCK_MONOTONIC, TFD_CLOEXEC | TFD_NONBLOCK);
    E.listen_fd = open_socket();

    if (!load(0))
        return 3;
    set_playing(E.playing);

    while (!E.quit) {
        wl_display_dispatch_pending(E.dpy);
        if (wl_display_flush(E.dpy) < 0 && errno != EAGAIN)
            break;
        struct pollfd p[5 + MAX_CLIENTS];
        int n = 0;
        p[n++] = (struct pollfd){.fd = wl_display_get_fd(E.dpy), .events = POLLIN};
        p[n++] = (struct pollfd){.fd = E.tick_fd, .events = POLLIN};
        p[n++] = (struct pollfd){.fd = E.sleep_fd, .events = POLLIN};
        p[n++] = (struct pollfd){.fd = E.listen_fd, .events = E.listen_fd >= 0 ? POLLIN : 0};
        p[n++] = (struct pollfd){.fd = E.fade_fd, .events = POLLIN};
        int ci[MAX_CLIENTS];
        for (int i = 0; i < MAX_CLIENTS; i++)
            if (E.clients[i].fd > 0) {
                ci[n - 5] = i;
                p[n++] = (struct pollfd){.fd = E.clients[i].fd, .events = POLLIN};
            }
        if (poll(p, n, -1) < 0) {
            if (errno == EINTR)
                continue;
            break;
        }
        if (p[0].revents & (POLLERR | POLLHUP))
            break;
        if ((p[0].revents & POLLIN) && wl_display_dispatch(E.dpy) < 0)
            break;
        uint64_t x;
        if ((p[1].revents & POLLIN) && read(E.tick_fd, &x, sizeof x) > 0)
            on_tick();
        if ((p[2].revents & POLLIN) && read(E.sleep_fd, &x, sizeof x) > 0 && !E.playing)
            go_sleep();
        if ((p[4].revents & POLLIN) && read(E.fade_fd, &x, sizeof x) > 0)
            on_fade();
        if (p[3].revents & POLLIN) {
            int fd = accept4(E.listen_fd, NULL, NULL, SOCK_CLOEXEC | SOCK_NONBLOCK);
            for (int i = 0; fd >= 0 && i < MAX_CLIENTS; i++)
                if (!E.clients[i].fd) {
                    E.clients[i].fd = fd;
                    E.clients[i].len = 0;
                    fd = -1;
                }
            if (fd >= 0)
                close(fd);
        }
        for (int i = 5; i < n; i++)
            if (p[i].revents & (POLLIN | POLLHUP | POLLERR))
                read_client(ci[i - 5]);
    }

    for (int i = 0; i < MAX_CLIENTS; i++)
        if (E.clients[i].fd > 0)
            close(E.clients[i].fd);
    if (E.listen_fd >= 0) {
        close(E.listen_fd);
        unlink(E.sock_path);
    }
    if (E.dec_open)
        dec_close();
    destroy_still();
    struct output *tmp;
    wl_list_for_each_safe(o, tmp, &E.outputs, link) output_destroy(o);
    wl_display_flush(E.dpy);
    wl_display_disconnect(E.dpy);
    return 0;
}
