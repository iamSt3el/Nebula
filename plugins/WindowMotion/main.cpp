#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/workspace/HLWorkspace.hpp>
#include <hyprland/src/desktop/rule/windowRule/WindowRuleApplicator.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/output/MonitorResources.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/render/OpenGL.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/pointer/PointerManager.hpp>
#include <hyprland/src/helpers/math/Math.hpp>
#include <hyprland/src/render/Texture.hpp>
#include <hyprland/src/render/Framebuffer.hpp>
#include <hyprland/src/render/transformer/Transformer.hpp>
#include <hyprland/src/render/pass/PassElement.hpp>
#include <hyprland/src/render/pass/TexPassElement.hpp>
#include <hyprland/src/render/pass/ClearPassElement.hpp>
#include <hyprland/src/render/pass/RectPassElement.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <hyprland/src/render/Context.hpp>
#include <hyprland/src/render/WindowRenderPresentation.hpp>
#include <hyprland/src/render/transformer/TransformerList.hpp>
#include <hyprland/src/desktop/view/window/WindowEffectsController.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/view/window/WindowMetadata.hpp>
#include <hyprland/src/desktop/view/window/WindowBackend.hpp>
#include <hyprland/src/workspace/presentation/WorkspacePresentable.hpp>
#include <hyprland/src/ipc/s1/S1.hpp>

#include <algorithm>
#include <array>
#include <unordered_map>
#include <chrono>
#include <cmath>
#include <functional>
#include <sstream>
#include <string>
#include <vector>

using Clock = std::chrono::steady_clock;

static HANDLE PHANDLE = nullptr;

namespace {

    struct SConfig {
        bool  open    = true;
        bool  close    = true;
        bool  minimize = true;
        bool  tiled    = true;
        bool  ws       = true;
        bool  move     = true;
        float wsMs     = 500.F;
        float moveMs   = 450.F;
        float openMs   = 520.F;
        float closeMs  = 360.F;
        int   strips   = 0;
        int   style    = 0;
        int   moveStyle = 0;
        int   dragStyle = 0;
        CHyprColor container{0.16, 0.16, 0.15, 1.0};
        CHyprColor accent{0.8, 0.75, 0.9, 1.0};
        CHyprColor beam{0.91, 0.78, 0.67, 1.0};
    } g_cfg;

    struct SIcon {
        std::vector<std::string> keys;
        CBox                     rect;
    };

    struct SArm {
        std::vector<std::string> keys;
        CBox                     rect;
        Clock::time_point        at;
        bool                     fromDock = true;
    };

    struct SOrigin {
        PHLWINDOWREF             window;
        std::vector<std::string> keys;
        CBox                     rect;
        bool                     fromDock = true;
    };

    enum eSide : uint8_t {
        SIDE_BOTTOM = 0,
        SIDE_TOP,
        SIDE_LEFT,
        SIDE_RIGHT,
    };

    struct SAnim;

    class CGenieTransformer;

    struct SCorner {
        double radius = 0.0;
        double power  = 2.0;
        double border = 0.0;
    };

    struct SAnim {
        bool                     opening = true;
        PHLWINDOWREF             window;
        PHLMONITORREF            monitor;
        CBox                     icon;
        CBox                     source;
        SP<Render::IFramebuffer>    snapshot;
        Render::IWindowTransformer* transformer = nullptr;
        Render::IWindowTransformer* hider       = nullptr;
        Clock::time_point           start;
        Clock::time_point           warpUntil;
        float                    durationMs = 600.F;
        double                   c          = 1.0;
        double                   t          = 0.0;
        int                      style      = 0;
        CBox                     geoPx;
        SCorner                  corner;
        bool                     ws = false;
        CBox                     lastDamage;
        bool                     done = false;
    };

    std::vector<SIcon>     g_icons;
    std::vector<SArm>      g_arms;
    std::vector<SOrigin>   g_origins;
    std::vector<SP<SAnim>> g_anims;

    std::vector<CHyprSignalListener> g_listeners;
    SP<IPC::Socket1::SCommand>       g_command;
    Render::CRenderContext*          g_ctx = nullptr;
    Vector2D                         g_texOrigin;

    struct SCtxScope {
        Render::CRenderContext* prev;
        explicit SCtxScope(Render::CRenderContext& c) : prev(g_ctx) {
            g_ctx = &c;
        }
        ~SCtxScope() {
            g_ctx = prev;
        }
    };

    bool pinned(const PHLWINDOW& w) {
        return static_cast<bool>(w->m_state & Desktop::View::WINDOW_STATE_PINNED);
    }

    Vector2D windowOffset(const PHLWINDOW& w) {
        const auto RP = w->presentation().renderPresentation();
        return RP.workspaceOffset + RP.floatingOffset;
    }

    bool isSpecial(const PHLWORKSPACE& ws) {
        return ws && ws->type() == Workspace::eWorkspaceType::SPECIAL;
    }

    int64_t wsNum(const PHLWORKSPACE& ws) {
        const auto N = ws ? ws->numberedID() : std::nullopt;
        return N ? sc<int64_t>(*N) : -1;
    }

    double                           clamp01(double v) {
        return v < 0.0 ? 0.0 : (v > 1.0 ? 1.0 : v);
    }

    double lerp(double a, double b, double t) {
        return a + (b - a) * t;
    }

    struct SBezier {
        double x1, y1, x2, y2;

        double bx(double t) const {
            return 3 * (1 - t) * (1 - t) * t * x1 + 3 * (1 - t) * t * t * x2 + t * t * t;
        }
        double by(double t) const {
            return 3 * (1 - t) * (1 - t) * t * y1 + 3 * (1 - t) * t * t * y2 + t * t * t;
        }
        double operator()(double x) const {
            if (x <= 0)
                return 0;
            if (x >= 1)
                return 1;
            double lo = 0, hi = 1, t = 0.5;
            for (int i = 0; i < 28; ++i) {
                if (bx(t) < x)
                    lo = t;
                else
                    hi = t;
                t = (lo + hi) / 2;
            }
            return by(t);
        }
    };

    const SBezier STANDARD{0.2, 0.0, 0.0, 1.0};
    const SBezier EMPH_DECEL{0.05, 0.7, 0.1, 1.0};
    const SBezier INOUT{0.45, 0.0, 0.55, 1.0};

    std::string   lower(std::string s) {
        std::ranges::transform(s, s.begin(), [](unsigned char ch) { return std::tolower(ch); });
        return s;
    }

    bool keyMatches(const std::string& key, const std::string& cls) {
        if (key.empty() || cls.empty())
            return false;
        if (key == cls)
            return true;
        if (cls.size() > key.size() && cls.ends_with("." + key))
            return true;
        if (key.size() > cls.size() && key.ends_with("." + cls))
            return true;
        return false;
    }

    bool windowMatches(const PHLWINDOW& w, const std::vector<std::string>& keys) {
        const auto CLS  = lower(w->metadata().appID());
        const auto INIT = lower(w->metadata().initialAppID());
        for (auto const& k : keys) {
            if (keyMatches(k, CLS) || keyMatches(k, INIT))
                return true;
        }
        return false;
    }

    bool sameKeys(const std::vector<std::string>& a, const std::vector<std::string>& b) {
        for (auto const& x : a) {
            for (auto const& y : b) {
                if (x == y)
                    return true;
            }
        }
        return false;
    }

    CBox monitorLogical(const PHLMONITOR& m) {
        return CBox{m->m_position, m->m_size};
    }

    bool iconOnMonitor(const CBox& icon, const PHLMONITOR& m) {
        return monitorLogical(m).containsPoint(icon.middle());
    }

    PHLMONITOR monitorAt(const CBox& box) {
        for (auto const& m : State::monitorState()->monitors()) {
            if (m && iconOnMonitor(box, m))
                return m;
        }
        return nullptr;
    }

    CBox toMonitorPixels(const CBox& global, const PHLMONITOR& m) {
        CBox b = global.copy();
        b.translate(-m->m_position);
        b.scale(m->m_scale);
        return b;
    }

    CBox windowPixelBox(const PHLWINDOW& w, const PHLMONITOR& m) {
        CBox b = w->getFullWindowBoundingBox();
        b.translate(windowOffset(w) - m->m_position);
        b.scale(m->m_scale);
        return b;
    }

    eSide sideFor(const CBox& iconPx, const PHLMONITOR& m) {
        const auto   C    = iconPx.middle();
        const auto   SIZE = m->m_transformedSize;
        const double dB = SIZE.y - C.y, dT = C.y, dL = C.x, dR = SIZE.x - C.x;
        const double best = std::min({dB, dT, dL, dR});
        if (best == dB)
            return SIDE_BOTTOM;
        if (best == dT)
            return SIDE_TOP;
        if (best == dL)
            return SIDE_LEFT;
        return SIDE_RIGHT;
    }

    struct SRow {
        double a, lo, hi;
    };

    SRow rowAt(double winA, double winLen, double winLo, double winHi, double icA, double icLen, double icLo, double icHi, double c, double v, bool leadAtEnd) {
        const double LEAD = leadAtEnd ? v : 1.0 - v;
        const double EA   = INOUT(clamp01(c * 1.7 - (1.0 - LEAD) * 0.7));
        const double EW   = INOUT(clamp01(c * 2.0 - (1.0 - LEAD) * 0.9));
        return {lerp(winA + v * winLen, icA + v * icLen, EA), lerp(winLo, icLo, EW), lerp(winHi, icHi, EW)};
    }

    CBox genieBounds(const CBox& win, const CBox& icon) {
        const double X0 = std::min(win.x, icon.x), Y0 = std::min(win.y, icon.y);
        const double X1 = std::max(win.x + win.w, icon.x + icon.w), Y1 = std::max(win.y + win.h, icon.y + icon.h);
        return CBox{X0, Y0, X1 - X0, Y1 - Y0}.expand(std::max(8.0, 0.04 * std::max(win.w, win.h)));
    }


    const std::string VERT_SRC = R"(#version 300 es
uniform mat3 proj;
in vec2 pos;
out vec2 v_pos;
void main() {
    gl_Position = vec4(proj * vec3(pos, 1.0), 1.0);
    v_pos = pos;
}
)";

    const std::string FRAG_HEAD = R"(#version 300 es
precision highp float;
uniform sampler2D tex;
uniform vec2 texSize;
uniform vec2 texOrigin;
uniform vec4 box;
uniform float alpha;
in vec2 v_pos;
layout(location = 0) out vec4 fragColor;

vec4 sampleArea(vec2 px, vec2 foot) {
    vec2 n = clamp(ceil(foot), vec2(1.0), vec2(4.0));
    vec2 st = foot / n;
    vec4 acc = vec4(0.0);
    for (int i = 0; i < 4; ++i) {
        if (float(i) >= n.x)
            break;
        for (int j = 0; j < 4; ++j) {
            if (float(j) >= n.y)
                break;
            vec2 o = (vec2(float(i), float(j)) + 0.5) * st - foot * 0.5;
            acc += texture(tex, (px + o - texOrigin) / texSize);
        }
    }
    return acc / (n.x * n.y);
}
)";

    const std::string GENIE_SRC = FRAG_HEAD + R"(
uniform vec4 win;
uniform vec4 icon;
uniform vec2 edges;
uniform vec3 funnel;
uniform int vertical;

void main() {
    vec2  p    = box.xy + v_pos * box.zw;
    float a    = vertical == 1 ? p.y : p.x;
    float x    = vertical == 1 ? p.x : p.y;
    float span = funnel.y - funnel.x;
    float u    = clamp((a - funnel.x) / span, 0.0, 1.0);
    float s    = u * u * (3.0 - 2.0 * u);
    float ds   = 6.0 * u * (1.0 - u) / span;
    float k    = funnel.z * s;
    float lo   = mix(win.z, icon.z, k);
    float hi   = mix(win.w, icon.w, k);
    float dlo  = (icon.z - win.z) * funnel.z * ds;
    float dhi  = (icon.w - win.w) * funnel.z * ds;
    float cov  = clamp((x - lo) / sqrt(1.0 + dlo * dlo) + 0.5, 0.0, 1.0) * clamp((hi - x) / sqrt(1.0 + dhi * dhi) + 0.5, 0.0, 1.0);
    cov *= clamp(a - edges.x + 0.5, 0.0, 1.0) * clamp(edges.y - a + 0.5, 0.0, 1.0);
    if (cov <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    float len  = max(edges.y - edges.x, 0.001);
    float wid  = max(hi - lo, 0.001);
    float v    = clamp((a - edges.x) / len, 0.0, 1.0);
    float w    = clamp((x - lo) / wid, 0.0, 1.0);
    float ta   = mix(win.x, win.y, v);
    float tc   = mix(win.z, win.w, w);
    vec2  foot = vec2((win.w - win.z) / wid, (win.y - win.x) / len);
    vec2  px   = vertical == 1 ? vec2(tc, ta) : vec2(ta, tc);
    fragColor  = sampleArea(px, vertical == 1 ? foot : foot.yx) * (cov * alpha);
}
)";

    const std::string GENIE2_SRC = FRAG_HEAD + R"(
uniform vec4 win;
uniform vec4 icon;
uniform vec2 edges;
uniform vec2 vmap;
uniform vec2 tip;
uniform vec3 funnel;
uniform int vertical;

void main() {
    vec2  p    = box.xy + v_pos * box.zw;
    float a    = vertical == 1 ? p.y : p.x;
    float x    = vertical == 1 ? p.x : p.y;
    float span = funnel.y - funnel.x;
    float u    = clamp((a - funnel.x) / span, 0.0, 1.0);
    float w    = pow(u, 1.6);
    float s    = w * w * (3.0 - 2.0 * w);
    float ds   = 6.0 * w * (1.0 - w) * 1.6 * pow(u, 0.6) / span;
    float k    = funnel.z * s;
    float lo   = mix(win.z, icon.z, k);
    float hi   = mix(win.w, icon.w, k);
    float dlo  = (icon.z - win.z) * funnel.z * ds;
    float dhi  = (icon.w - win.w) * funnel.z * ds;
    float cov  = clamp((x - lo) / sqrt(1.0 + dlo * dlo) + 0.5, 0.0, 1.0) * clamp((hi - x) / sqrt(1.0 + dhi * dhi) + 0.5, 0.0, 1.0);
    cov *= clamp(a - edges.x + 0.5, 0.0, 1.0) * clamp(edges.y - a + 0.5, 0.0, 1.0);
    cov *= clamp((tip.x - a) / tip.y, 0.0, 1.0);
    if (cov <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    float len  = max(edges.y - edges.x, 0.001);
    float wid  = max(hi - lo, 0.001);
    float v    = mix(vmap.x, vmap.y, clamp((a - edges.x) / len, 0.0, 1.0));
    float c    = clamp((x - lo) / wid, 0.0, 1.0);
    float ta   = mix(win.x, win.y, v);
    float tc   = mix(win.z, win.w, c);
    vec2  foot = vec2((win.w - win.z) / wid, (win.y - win.x) * abs(vmap.y - vmap.x) / len);
    vec2  px   = vertical == 1 ? vec2(tc, ta) : vec2(ta, tc);
    vec4  col  = sampleArea(px, vertical == 1 ? foot : foot.yx);
    col.rgb   *= 1.0 - 0.16 * k;
    fragColor  = col * (cov * alpha);
}
)";

    const std::string SHAPE_SRC = FRAG_HEAD + R"(
uniform vec4 shapeBox;
uniform vec4 dst;
uniform vec4 src;
uniform vec4 shape;
uniform vec4 container;
uniform vec4 accent;
uniform int matte;
uniform vec4 rbox;
uniform vec3 corner;
uniform float outside;

void main() {
    vec2  p  = box.xy + v_pos * box.zw;
    vec2  d  = p - (shapeBox.xy + shapeBox.zw * 0.5);
    float m  = max(shapeBox.z, shapeBox.w) * 0.5;
    float ra = shapeBox.z * 0.5 / m;
    float rb = shapeBox.w * 0.5 / m;
    float th = atan(d.y, d.x);
    float n  = shape.x;
    float r  = m * ra * rb / pow(pow(abs(cos(th)) * rb, n) + pow(abs(sin(th)) * ra, n), 1.0 / n) * (1.0 + shape.y * cos(9.0 * (th + shape.z)));
    float f  = length(d) - r;
    if (corner.z > 0.0) {
        vec2  hs  = rbox.zw * 0.5;
        vec2  q   = abs(p - (rbox.xy + hs));
        float rad = min(corner.x, min(hs.x, hs.y));
        vec2  k   = q - (hs - rad);
        vec2  km  = max(k, 0.0);
        float lp  = km.x + km.y > 0.0 ? pow(pow(km.x, corner.y) + pow(km.y, corner.y), 1.0 / corner.y) : 0.0;
        f         = mix(f, lp + min(max(k.x, k.y), 0.0) - rad, corner.z);
    }
    float g   = length(vec2(dFdx(f), dFdy(f)));
    float cov = clamp(0.5 - f / max(g, 0.0001), 0.0, 1.0);
    if (cov <= 0.0 && outside <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    float ca      = shape.w;
    vec4  content = ca > 0.0 || outside > 0.0 ? sampleArea(src.xy + (p - dst.xy) * src.zw / dst.zw, src.zw / dst.zw) : vec4(0.0);
    vec4  fill    = mix(accent, container, corner.z);
    vec4  col     = matte == 1 ? (ca > 0.0 ? content : vec4(0.0)) : content * ca + fill * (1.0 - ca);
    fragColor     = (col * cov + content * (outside * (1.0 - cov))) * alpha;
}
)";

    const std::string BEAM_SRC = FRAG_HEAD + R"(
uniform vec4 full;
uniform vec4 geo;
uniform vec4 band;
uniform vec2 lim;
uniform vec4 cone;
uniform vec4 glow;
uniform int vertical;
uniform int matte;

void main() {
    vec2  p   = box.xy + v_pos * box.zw;
    float a   = vertical == 1 ? p.y : p.x;
    float x   = vertical == 1 ? p.x : p.y;
    float glo = vertical == 1 ? geo.x : geo.y;
    float gsz = vertical == 1 ? geo.z : geo.w;
    float inF = step(full.x, p.x) * step(p.x, full.x + full.z) * step(full.y, p.y) * step(p.y, full.y + full.w);
    float bc  = clamp(a - band.x + 0.5, 0.0, 1.0) * clamp(band.y - a + 0.5, 0.0, 1.0);
    vec4  col = inF * bc > 0.0 ? texture(tex, (p - texOrigin) / texSize) * (inF * bc) : vec4(0.0);
    if (matte == 1) {
        fragColor = col * alpha;
        return;
    }
    col *= mix(0.55, 1.0, band.z);
    float gx    = clamp(x - glo + 0.5, 0.0, 1.0) * clamp(glo + gsz - x + 0.5, 0.0, 1.0);
    float light = 0.0;
    if (cone.z > 0.0) {
        float t = (a - cone.x) / (cone.w - cone.x);
        if (t >= 0.0 && t <= 1.0) {
            float hw = mix(cone.z, gsz * 0.5, t);
            float cx = mix(cone.y, glo + gsz * 0.5, t);
            light += clamp(hw - abs(x - cx) + 0.5, 0.0, 1.0) * mix(0.5, 0.1, t);
        }
    }
    if (band.x > lim.x + 0.5)
        light += gx * clamp(1.0 - abs(a - band.x) / glow.w, 0.0, 1.0) * 0.9;
    if (band.y < lim.y - 0.5)
        light += gx * clamp(1.0 - abs(a - band.y) / glow.w, 0.0, 1.0) * 0.9;
    light *= band.w;
    fragColor = (col + vec4(glow.rgb * light, light * 0.35)) * alpha;
}
)";

    struct SGLProg {
        GLuint                                 prog   = 0;
        GLuint                                 vao    = 0;
        GLuint                                 vbo    = 0;
        bool                                   failed = false;
        std::unordered_map<std::string, GLint> locs;

        GLint                                  u(const std::string& name) {
            const auto IT = locs.find(name);
            if (IT != locs.end())
                return IT->second;
            const GLint L = glGetUniformLocation(prog, name.c_str());
            locs[name]    = L;
            return L;
        }
    };

    SGLProg     g_genieProg, g_genie2Prog, g_shapeProg, g_beamProg;
    std::string g_glError;

    GLuint      compileShader(GLenum type, const std::string& src) {
        const GLuint SH  = glCreateShader(type);
        const char*  PTR = src.c_str();
        glShaderSource(SH, 1, &PTR, nullptr);
        glCompileShader(SH);
        GLint ok = 0;
        glGetShaderiv(SH, GL_COMPILE_STATUS, &ok);
        if (!ok) {
            std::array<char, 2048> log{};
            glGetShaderInfoLog(SH, log.size(), nullptr, log.data());
            g_glError = log.data();
            glDeleteShader(SH);
            return 0;
        }
        return SH;
    }

    bool ensureProg(SGLProg& P, const std::string& frag, const std::string& vert = VERT_SRC) {
        if (P.prog)
            return true;
        if (P.failed)
            return false;
        const GLuint VS = compileShader(GL_VERTEX_SHADER, vert);
        const GLuint FS = VS ? compileShader(GL_FRAGMENT_SHADER, frag) : 0;
        if (!VS || !FS) {
            if (VS)
                glDeleteShader(VS);
            P.failed = true;
            return false;
        }
        P.prog = glCreateProgram();
        glAttachShader(P.prog, VS);
        glAttachShader(P.prog, FS);
        glBindAttribLocation(P.prog, 0, "pos");
        glBindAttribLocation(P.prog, 1, "uv");
        glLinkProgram(P.prog);
        glDetachShader(P.prog, VS);
        glDetachShader(P.prog, FS);
        glDeleteShader(VS);
        glDeleteShader(FS);
        GLint ok = 0;
        glGetProgramiv(P.prog, GL_LINK_STATUS, &ok);
        if (!ok) {
            std::array<char, 2048> log{};
            glGetProgramInfoLog(P.prog, log.size(), nullptr, log.data());
            g_glError = log.data();
            glDeleteProgram(P.prog);
            P.prog   = 0;
            P.failed = true;
            return false;
        }

        constexpr std::array<float, 8> QUAD = {0.F, 0.F, 0.F, 1.F, 1.F, 0.F, 1.F, 1.F};
        glGenVertexArrays(1, &P.vao);
        glBindVertexArray(P.vao);
        glGenBuffers(1, &P.vbo);
        glBindBuffer(GL_ARRAY_BUFFER, P.vbo);
        glBufferData(GL_ARRAY_BUFFER, sizeof(QUAD), QUAD.data(), GL_STATIC_DRAW);
        glEnableVertexAttribArray(0);
        glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, nullptr);
        glBindVertexArray(0);
        glBindBuffer(GL_ARRAY_BUFFER, 0);
        return true;
    }

    void destroyProg(SGLProg& P) {
        if (P.vbo)
            glDeleteBuffers(1, &P.vbo);
        if (P.vao)
            glDeleteVertexArrays(1, &P.vao);
        if (P.prog)
            glDeleteProgram(P.prog);
        P = SGLProg{};
    }

    template <typename F>
    bool drawProgV(SGLProg& P, const std::string& vert, const std::string& frag, SP<Render::ITexture> tex, const CBox& box, float alpha, bool flip, const PHLMONITOR& m,
                   F&& uniforms) {
        if (!g_ctx || !tex || !Render::GL::g_pHyprOpenGL || box.w < 1 || box.h < 1 || !ensureProg(P, frag, vert))
            return false;

        CBox projBox = box;
        g_ctx->m_data.renderModif.applyToBox(projBox);
        const auto MAT = g_pHyprRenderer->projectBoxToTarget(*g_ctx, projBox, tex->m_transform);

        GLint prev = 0;
        glGetIntegerv(GL_CURRENT_PROGRAM, &prev);
        Render::GL::g_pHyprOpenGL->blend(true);
        Render::GL::g_pHyprOpenGL->scissor(*g_ctx, sc<const pixman_box32*>(nullptr));

        glUseProgram(P.prog);
        glUniformMatrix3fv(P.u("proj"), 1, GL_TRUE, MAT.getMatrix().data());
        glUniform1i(P.u("tex"), 0);
        glUniform2f(P.u("texSize"), tex->m_size.x, tex->m_size.y);
        glUniform2f(P.u("texOrigin"), g_texOrigin.x, g_texOrigin.y);
        glUniform4f(P.u("box"), box.x, box.y, box.w, box.h);
        glUniform1f(P.u("alpha"), alpha);
        uniforms(P);

        glActiveTexture(GL_TEXTURE0);
        tex->bind();
        tex->setTexParameter(GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        tex->setTexParameter(GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        tex->setTexParameter(GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        tex->setTexParameter(GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        glBindVertexArray(P.vao);
        glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
        glBindVertexArray(0);
        tex->unbind();
        glUseProgram(prev);
        return true;
    }

    template <typename F>
    bool drawProg(SGLProg& P, const std::string& frag, SP<Render::ITexture> tex, const CBox& box, float alpha, bool flip, const PHLMONITOR& m, F&& uniforms) {
        return drawProgV(P, VERT_SRC, frag, tex, box, alpha, flip, m, std::forward<F>(uniforms));
    }

    const std::string MESH_VERT = R"(#version 300 es
uniform mat3 proj;
uniform vec4 box;
in vec3 pos;
in vec2 uv;
out vec2 v_uv;
void main() {
    vec3 n = proj * vec3((pos.xy - box.xy) / box.zw, 1.0);
    gl_Position = vec4(n.xy * pos.z, 0.0, pos.z);
    v_uv = uv;
}
)";

    const std::string MESH_SRC = R"(#version 300 es
precision highp float;
uniform sampler2D tex;
uniform vec2 texSize;
uniform vec2 texOrigin;
uniform vec4 geo;
uniform vec4 full;
uniform vec2 crop;
uniform vec2 size;
uniform vec2 corner;
uniform vec4 fill;
uniform float alpha;
uniform float dim;
uniform float outside;
in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

vec4 taps(vec2 px, vec2 foot) {
    vec2 n   = max(ceil(foot - 0.05), 1.0);
    vec2 st  = foot / n;
    vec4 acc = vec4(0.0);
    for (int i = 0; i < 4; ++i) {
        if (float(i) >= n.x)
            break;
        for (int j = 0; j < 4; ++j) {
            if (float(j) >= n.y)
                break;
            vec2 o = (vec2(float(i), float(j)) + 0.5) * st - foot * 0.5;
            acc += texture(tex, (px + o - texOrigin) / texSize);
        }
    }
    return acc / (n.x * n.y);
}

void main() {
    vec2  local = v_uv * size;
    vec2  inner = geo.xy + clamp(v_uv, 0.0, 1.0) * geo.zw * crop;
    vec2  foot  = clamp(fwidth(v_uv * geo.zw * crop), vec2(1.0), vec2(4.0));
    vec2  hs    = size * 0.5;
    float rad   = min(corner.x, min(hs.x, hs.y));
    vec2  k     = abs(local - hs) - (hs - rad);
    vec2  km    = max(k, 0.0);
    float lp    = km.x + km.y > 0.0 ? pow(pow(km.x, corner.y) + pow(km.y, corner.y), 1.0 / corner.y) : 0.0;
    float d     = lp + min(max(k.x, k.y), 0.0) - rad;
    float cov   = clamp(0.5 - d / max(length(vec2(dFdx(d), dFdy(d))), 0.0001), 0.0, 1.0);
    vec4  col   = fill.a > 0.0 ? fill : (cov > 0.0 ? taps(inner, foot) : vec4(0.0));
    vec4  rim   = vec4(0.0);
    if (outside > 0.0 && cov < 1.0) {
        vec2 a  = geo.xy + min(local, geo.zw * 0.5);
        vec2 b  = geo.xy + geo.zw - min(size - local, geo.zw * 0.5);
        vec2 px = mix(a, b, step(size * 0.5, local));
        vec2 w  = max(fwidth(px), vec2(0.0001));
        vec2 e  = clamp((px - full.xy) / w + 0.5, 0.0, 1.0) * clamp((full.xy + full.zw - px) / w + 0.5, 0.0, 1.0);
        rim     = taps(px, clamp(w, vec2(1.0), vec2(4.0))) * (e.x * e.y * outside);
    }
    vec4 c    = mix(rim, col, cov);
    fragColor = vec4(c.rgb * dim, c.a) * alpha;
}
)";

    SGLProg g_meshProg;
    GLuint  g_meshVao = 0, g_meshVbo = 0;

    struct SVert {
        float x, y, w, u, v;
    };

    struct SPoint {
        double x = 0.0, y = 0.0, w = 1.0;
    };

    struct SLook {
        CBox       geo;
        CBox       full;
        Vector2D   crop{1.0, 1.0};
        Vector2D   size;
        SCorner    corner;
        double     alpha   = 1.0;
        double     dim     = 1.0;
        double     outside = 1.0;
        CHyprColor fill{0.0, 0.0, 0.0, 0.0};
    };

    template <typename F>
    bool drawMesh(SP<Render::ITexture> tex, const SLook& L, int cells, const PHLMONITOR& m, F&& place) {
        if (!g_ctx || !tex || !Render::GL::g_pHyprOpenGL || L.size.x < 1 || L.size.y < 1 || L.geo.w < 1 || L.geo.h < 1 || L.alpha <= 0.0)
            return false;
        if (!ensureProg(g_meshProg, MESH_SRC, MESH_VERT))
            return false;

        const double U0 = -(std::max(0.0, L.geo.x - L.full.x) + 2.0) / L.size.x, U1 = 1.0 + (std::max(0.0, L.full.x + L.full.w - L.geo.x - L.geo.w) + 2.0) / L.size.x;
        const double V0 = -(std::max(0.0, L.geo.y - L.full.y) + 2.0) / L.size.y, V1 = 1.0 + (std::max(0.0, L.full.y + L.full.h - L.geo.y - L.geo.h) + 2.0) / L.size.y;
        const int    N = std::max(1, cells);

        std::vector<SVert> grid(sc<size_t>(N + 1) * (N + 1));
        for (int j = 0; j <= N; ++j) {
            for (int i = 0; i <= N; ++i) {
                const double U = lerp(U0, U1, sc<double>(i) / N), V = lerp(V0, V1, sc<double>(j) / N);
                const SPoint P = place(U, V);
                grid[j * (N + 1) + i] = {sc<float>(P.x), sc<float>(P.y), sc<float>(P.w), sc<float>(U), sc<float>(V)};
            }
        }
        std::vector<SVert> verts;
        verts.reserve(sc<size_t>(N) * N * 6);
        for (int j = 0; j < N; ++j) {
            for (int i = 0; i < N; ++i) {
                const auto &A = grid[j * (N + 1) + i], &B = grid[j * (N + 1) + i + 1], &C = grid[(j + 1) * (N + 1) + i], &D = grid[(j + 1) * (N + 1) + i + 1];
                verts.insert(verts.end(), {A, B, C, C, B, D});
            }
        }

        const CBox BOX{0.0, 0.0, m->m_transformedSize.x, m->m_transformedSize.y};
        CBox       projBox = BOX;
        g_ctx->m_data.renderModif.applyToBox(projBox);
        const auto MAT = g_pHyprRenderer->projectBoxToTarget(*g_ctx, projBox, tex->m_transform);

        GLint prev = 0;
        glGetIntegerv(GL_CURRENT_PROGRAM, &prev);
        Render::GL::g_pHyprOpenGL->blend(true);
        Render::GL::g_pHyprOpenGL->scissor(*g_ctx, sc<const pixman_box32*>(nullptr));

        auto& P = g_meshProg;
        glUseProgram(P.prog);
        glUniformMatrix3fv(P.u("proj"), 1, GL_TRUE, MAT.getMatrix().data());
        glUniform1i(P.u("tex"), 0);
        glUniform2f(P.u("texSize"), tex->m_size.x, tex->m_size.y);
        glUniform2f(P.u("texOrigin"), g_texOrigin.x, g_texOrigin.y);
        glUniform4f(P.u("box"), BOX.x, BOX.y, BOX.w, BOX.h);
        glUniform4f(P.u("geo"), L.geo.x, L.geo.y, L.geo.w, L.geo.h);
        glUniform4f(P.u("full"), L.full.x, L.full.y, L.full.w, L.full.h);
        glUniform2f(P.u("crop"), L.crop.x, L.crop.y);
        glUniform2f(P.u("size"), L.size.x, L.size.y);
        glUniform2f(P.u("corner"), L.corner.radius, L.corner.power);
        glUniform4f(P.u("fill"), L.fill.r * L.fill.a, L.fill.g * L.fill.a, L.fill.b * L.fill.a, L.fill.a);
        glUniform1f(P.u("alpha"), L.alpha);
        glUniform1f(P.u("dim"), L.dim);
        glUniform1f(P.u("outside"), L.outside);

        glActiveTexture(GL_TEXTURE0);
        tex->bind();
        tex->setTexParameter(GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        tex->setTexParameter(GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        tex->setTexParameter(GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        tex->setTexParameter(GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

        if (!g_meshVao)
            glGenVertexArrays(1, &g_meshVao);
        if (!g_meshVbo)
            glGenBuffers(1, &g_meshVbo);
        glBindVertexArray(g_meshVao);
        glBindBuffer(GL_ARRAY_BUFFER, g_meshVbo);
        glBufferData(GL_ARRAY_BUFFER, sc<GLsizeiptr>(verts.size() * sizeof(SVert)), verts.data(), GL_STREAM_DRAW);
        glEnableVertexAttribArray(0);
        glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, sizeof(SVert), nullptr);
        glEnableVertexAttribArray(1);
        glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(SVert), rc<const void*>(sizeof(float) * 3));
        glDrawArrays(GL_TRIANGLES, 0, sc<GLsizei>(verts.size()));
        glBindVertexArray(0);
        glBindBuffer(GL_ARRAY_BUFFER, 0);
        tex->unbind();
        glUseProgram(prev);
        return true;
    }

    struct SState {
        double x = 0.0, v = 0.0;
    };

    struct SKey {
        double t = 0.0, g = 0.0, z = 1.0, w = 0.01;
    };

    SState springStep(double y, double v, double t, double z, double w) {
        z              = std::min(z, 0.9995);
        const double D = w * std::sqrt(1.0 - z * z), E = std::exp(-z * w * t), C = std::cos(D * t), S = std::sin(D * t);
        return {E * (y * C + (v + z * w * y) / D * S), E * (v * C - (z * w * v + w * w * y) / D * S)};
    }

    struct STrack {
        double            x0 = 0.0, v0 = 0.0;
        std::vector<SKey> keys;

        void              to(double t, double g, double z, double w) {
            while (!keys.empty() && keys.back().t >= t)
                keys.pop_back();
            keys.push_back({t, g, z, w});
        }

        void restart(const SState& s) {
            x0 = s.x;
            v0 = s.v;
            keys.clear();
        }

        double goal() const {
            return keys.empty() ? x0 : keys.back().g;
        }

        SState at(double t) const {
            SState      s{x0, v0};
            const SKey* cur = nullptr;
            for (auto const& k : keys) {
                if (k.t > t)
                    break;
                if (cur) {
                    const auto R = springStep(s.x - cur->g, s.v, k.t - cur->t, cur->z, cur->w);
                    s            = {cur->g + R.x, R.v};
                }
                cur = &k;
            }
            if (!cur)
                return {x0, 0.0};
            const auto R = springStep(s.x - cur->g, s.v, t - cur->t, cur->z, cur->w);
            return {cur->g + R.x, R.v};
        }
    };

    double smooth01(double v) {
        v = clamp01(v);
        return v * v * (3.0 - 2.0 * v);
    }

    double clampAbs(double v, double lim) {
        return std::clamp(v, -lim, lim);
    }

    Vector2D coverOf(const CBox& box, const CBox& goal) {
        const double S = std::max({box.w / std::max(1.0, goal.w), box.h / std::max(1.0, goal.h), 0.0001});
        return {std::min(1.0, box.w / S / std::max(1.0, goal.w)), std::min(1.0, box.h / S / std::max(1.0, goal.h))};
    }

    CBox scaledAbout(const CBox& b, double s, double dx = 0.0, double dy = 0.0) {
        return CBox{b.x + b.w * (1.0 - s) / 2.0 + dx, b.y + b.h * (1.0 - s) / 2.0 + dy, b.w * s, b.h * s};
    }

    double msSince(const Clock::time_point& start) {
        return std::chrono::duration<double, std::milli>(Clock::now() - start).count();
    }

    std::array<double, 4> bezierWeights(double u) {
        const double K = 1.0 - u;
        return {K * K * K, 3.0 * u * K * K, 3.0 * u * u * K, u * u * u};
    }

    std::array<double, 4> bezierThrough(const std::array<double, 4>& p) {
        return {p[0], (-5.0 * p[0] + 18.0 * p[1] - 9.0 * p[2] + 2.0 * p[3]) / 6.0, (2.0 * p[0] - 9.0 * p[1] + 18.0 * p[2] - 5.0 * p[3]) / 6.0, p[3]};
    }

    using Patch = std::array<std::array<double, 4>, 4>;

    Patch patchThrough(const Patch& p) {
        Patch rows, out;
        for (size_t j = 0; j < 4; ++j)
            rows[j] = bezierThrough(p[j]);
        for (size_t i = 0; i < 4; ++i) {
            const auto C = bezierThrough({rows[0][i], rows[1][i], rows[2][i], rows[3][i]});
            for (size_t j = 0; j < 4; ++j)
                out[j][i] = C[j];
        }
        return out;
    }

    double patchAt(const Patch& p, double u, double v) {
        const auto A = bezierWeights(u), B = bezierWeights(v);
        double     s = 0.0;
        for (size_t j = 0; j < 4; ++j) {
            for (size_t i = 0; i < 4; ++i)
                s += p[j][i] * A[i] * B[j];
        }
        return s;
    }

    bool drawGenieShader(SP<Render::ITexture> tex, const CBox& win, const CBox& icon, double c, const PHLMONITOR& m, bool flip, bool vertical, bool leadEnd, double alpha) {
        const double WA0 = vertical ? win.y : win.x, WA1 = vertical ? win.y + win.h : win.x + win.w;
        const double WLO = vertical ? win.x : win.y, WHI = vertical ? win.x + win.w : win.y + win.h;
        const double IA0 = vertical ? icon.y : icon.x, IA1 = vertical ? icon.y + icon.h : icon.x + icon.w;
        const double ILO = vertical ? icon.x : icon.y, IHI = vertical ? icon.x + icon.w : icon.y + icon.h;

        const double LEAD  = INOUT(clamp01(c / 0.6));
        const double TRAIL = INOUT(clamp01((c - 0.28) / 0.72));
        const double BEND  = INOUT(clamp01(c / 0.42));

        double       fs = leadEnd ? WA0 : WA1, fe = leadEnd ? IA0 : IA1;
        if (std::abs(fe - fs) < 1.0)
            fe = fs + (leadEnd ? 1.0 : -1.0);
        const double E0 = lerp(WA0, IA0, leadEnd ? TRAIL : LEAD);
        const double E1 = lerp(WA1, IA1, leadEnd ? LEAD : TRAIL);

        return drawProg(g_genieProg, GENIE_SRC, tex, genieBounds(win, icon), sc<float>(alpha), flip, m, [&](SGLProg& P) {
            glUniform4f(P.u("win"), WA0, WA1, WLO, WHI);
            glUniform4f(P.u("icon"), IA0, IA1, ILO, IHI);
            glUniform2f(P.u("edges"), E0, E1);
            glUniform3f(P.u("funnel"), fs, fe, BEND);
            glUniform1i(P.u("vertical"), vertical ? 1 : 0);
        });
    }

    const SBezier GENIE_OPEN{0.33, 0.0, 0.2, 1.0};
    const SBezier GENIE_CLOSE{0.3, 0.05, 0.65, 0.95};

    bool drawGenie2Shader(SP<Render::ITexture> tex, const CBox& win, const CBox& icon, double c, const PHLMONITOR& m, bool flip, bool vertical, bool leadEnd) {
        const double WA0 = vertical ? win.y : win.x, WA1 = vertical ? win.y + win.h : win.x + win.w;
        const double WLO = vertical ? win.x : win.y, WHI = vertical ? win.x + win.w : win.y + win.h;
        const double IA0 = vertical ? icon.y : icon.x, IA1 = vertical ? icon.y + icon.h : icon.x + icon.w;
        const double ILO = vertical ? icon.x : icon.y, IHI = vertical ? icon.x + icon.w : icon.y + icon.h;

        const double LEN    = std::max(1.0, WA1 - WA0);
        const double MID    = (IA0 + IA1) / 2.0;
        const double CLIP   = leadEnd ? std::max(MID, WA1) : std::min(MID, WA0);
        const double SOFT   = std::max(0.5, std::max(4.0, (IA1 - IA0) * 0.5) * clamp01(c * 6.0));
        const double BEND   = INOUT(clamp01(c / 0.36));
        const double SLIDE  = clamp01((c - 0.1) / 0.9);
        const double TRAVEL = std::max(1.0, leadEnd ? CLIP - WA0 : WA1 - CLIP);
        const double SHIFT  = TRAVEL * (0.35 * SLIDE * SLIDE * (3.0 - 2.0 * SLIDE) + 0.65 * SLIDE);

        double E0, E1, v0, v1;
        if (leadEnd) {
            E0 = WA0 + SHIFT;
            E1 = std::min(WA1 + SHIFT, CLIP);
            v0 = 0.0;
            v1 = (E1 - E0) / LEN;
        } else {
            E1 = WA1 - SHIFT;
            E0 = std::max(WA0 - SHIFT, CLIP);
            v1 = 1.0;
            v0 = 1.0 - (E1 - E0) / LEN;
        }
        if (E1 - E0 < 0.5)
            return g_genie2Prog.prog != 0 || ensureProg(g_genie2Prog, GENIE2_SRC);

        double fs = leadEnd ? WA0 : WA1, fe = leadEnd ? IA0 : IA1;
        if (std::abs(fe - fs) < 1.0)
            fe = fs + (leadEnd ? 1.0 : -1.0);

        const double ALPHA = clamp01((1.0 - c) / 0.06);
        return drawProg(g_genie2Prog, GENIE2_SRC, tex, genieBounds(win, icon), sc<float>(ALPHA), flip, m, [&](SGLProg& P) {
            glUniform4f(P.u("win"), WA0, WA1, WLO, WHI);
            glUniform4f(P.u("icon"), IA0, IA1, ILO, IHI);
            glUniform2f(P.u("edges"), E0, E1);
            glUniform2f(P.u("vmap"), v0, v1);
            glUniform2f(P.u("tip"), CLIP, (leadEnd ? 1.0 : -1.0) * SOFT);
            glUniform3f(P.u("funnel"), fs, fe, BEND);
            glUniform1i(P.u("vertical"), vertical ? 1 : 0);
        });
    }

    void drawGenie(SP<Render::ITexture> tex, const CBox& win, const CBox& icon, double c, const PHLMONITOR& m, bool flip, bool opening) {
        if (!tex || win.w < 1 || win.h < 1)
            return;

        {
            const auto   S  = sideFor(icon, m);
            const bool   V  = S == SIDE_BOTTOM || S == SIDE_TOP;
            const bool   LE = S == SIDE_BOTTOM || S == SIDE_RIGHT;
            const double CE = opening ? 1.0 - GENIE_OPEN(1.0 - clamp01(c)) : GENIE_CLOSE(clamp01(c));
            if (CE >= 1.0)
                return;
            if (drawGenie2Shader(tex, win, icon, CE, m, flip, V, LE))
                return;
        }

        const auto   TEXSIZE  = tex->m_size;
        const auto   SIDE     = sideFor(icon, m);
        const bool   VERTICAL = SIDE == SIDE_BOTTOM || SIDE == SIDE_TOP;
        const bool   LEADEND  = SIDE == SIDE_BOTTOM || SIDE == SIDE_RIGHT;
        const double LEN      = VERTICAL ? win.h : win.w;
        const double SPAN     = VERTICAL ? std::abs((icon.y + icon.h) - win.y) : std::abs((icon.x + icon.w) - win.x);
        const int    N        = g_cfg.strips > 0 ? g_cfg.strips : std::clamp(sc<int>(std::max(LEN, SPAN) / 2.0), 64, 420);
        const double ALPHA    = clamp01((1.0 - c) / 0.12);
        if (ALPHA <= 0.0)
            return;

        if (drawGenieShader(tex, win, icon, c, m, flip, VERTICAL, LEADEND, ALPHA))
            return;

        const CRegion FULL{0.0, 0.0, m->m_transformedSize.x, m->m_transformedSize.y};

        auto          row = [&](double v) {
            if (VERTICAL)
                return rowAt(win.y, win.h, win.x, win.x + win.w, icon.y, icon.h, icon.x, icon.x + icon.w, c, v, LEADEND);
            return rowAt(win.x, win.w, win.y, win.y + win.h, icon.x, icon.w, icon.y, icon.y + icon.h, c, v, LEADEND);
        };

        if (!g_ctx)
            return;
        auto& rd = g_ctx->m_data;

        SRow  prev = row(0.0);
        for (int i = 0; i < N; ++i) {
            const double V0 = sc<double>(i) / N, V1 = sc<double>(i + 1) / N;
            const SRow   cur = row(V1);
            const double LO = (prev.lo + cur.lo) / 2.0, HI = (prev.hi + cur.hi) / 2.0;
            const double A0 = prev.a, A1 = cur.a;
            prev            = cur;

            if (HI - LO < 0.5 || A1 - A0 <= 0.0)
                continue;

            CBox     dest;
            Vector2D uvTL, uvBR;
            if (VERTICAL) {
                dest = CBox{LO, A0, HI - LO, A1 - A0 + 1.0};
                uvTL = {(win.x - g_texOrigin.x) / TEXSIZE.x, (win.y + V0 * win.h - g_texOrigin.y) / TEXSIZE.y};
                uvBR = {(win.x + win.w - g_texOrigin.x) / TEXSIZE.x, (win.y + V1 * win.h - g_texOrigin.y) / TEXSIZE.y};
            } else {
                dest = CBox{A0, LO, A1 - A0 + 1.0, HI - LO};
                uvTL = {(win.x + V0 * win.w - g_texOrigin.x) / TEXSIZE.x, (win.y - g_texOrigin.y) / TEXSIZE.y};
                uvBR = {(win.x + V1 * win.w - g_texOrigin.x) / TEXSIZE.x, (win.y + win.h - g_texOrigin.y) / TEXSIZE.y};
            }

            rd.primarySurfaceUVTopLeft     = uvTL;
            rd.primarySurfaceUVBottomRight = uvBR;

            CTexPassElement::SRenderData data;
            data.tex           = tex;
            data.box           = dest;
            data.a             = sc<float>(ALPHA);
            data.allowCustomUV = true;
            data.damage        = FULL;
            g_pHyprRenderer->draw(*g_ctx, data, FULL);
        }

        rd.primarySurfaceUVTopLeft     = Vector2D(-1, -1);
        rd.primarySurfaceUVBottomRight = Vector2D(-1, -1);
    }

    std::unordered_map<void*, std::array<SP<Render::IFramebuffer>, 2>> g_fbs;

    SP<Render::IFramebuffer> ownFB(const PHLMONITOR& m, int pass, const Vector2D& size) {
        auto& slot = g_fbs[m.get()][std::clamp(pass, 0, 1)];
        if (!slot)
            slot = g_pHyprRenderer->createFB("genie");
        if (!slot)
            return nullptr;
        if (!slot->isAllocated() || slot->m_size != size) {
            slot->alloc(sc<int>(size.x), sc<int>(size.y), DRM_FORMAT_ABGR8888);
            slot->setImageDescription(m->workBufferImageDescription());
        }
        return slot;
    }

    void drawShape(SP<Render::ITexture> tex, const CBox& fullPx, const CBox& geoPx, const CBox& iconPx, double t, bool opening, const PHLMONITOR& m, bool flip, bool matte,
                   const SCorner& corner);
    void drawHandoff(SP<Render::ITexture> tex, const CBox& fullPx, const CBox& geoPx, const CBox& iconPx, double t, bool opening, const PHLMONITOR& m, bool flip, bool matte,
                     const SCorner& corner);
    void drawBeam(SP<Render::ITexture> tex, const CBox& fullPx, const CBox& geoPx, const CBox& iconPx, double t, bool opening, const PHLMONITOR& m, bool flip, bool matte);
    SCorner cornerOf(const PHLWINDOW& w, const PHLMONITOR& m) {
        return SCorner{.radius = w->presentation().rounding() * m->m_scale, .power = std::max(1.0F, w->presentation().roundingPower()),
                       .border = w->presentation().borderSize() * m->m_scale};
    }
    CBox windowGeoPx(const PHLWINDOW& w, const PHLMONITOR& m);

    class CKillable : public Render::IWindowTransformer {
      public:
        virtual ~CKillable() = default;
        virtual bool active() const override {
            return !m_dead;
        }
        void kill() {
            m_dead = true;
        }

      private:
        bool m_dead = false;
    };

    class CGenieBase : public CKillable {
      public:
        explicit CGenieBase(PHLWINDOWREF w) : m_w(w) {}
        virtual ~CGenieBase() = default;

        virtual bool live() const = 0;
        virtual void paint(SP<Render::ITexture> tex, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) = 0;

        virtual CBox transformedExtents(const CBox& currentBox) const override {
            const auto W = m_w.lock();
            const auto M = W ? W->m_monitor.lock() : nullptr;
            if (!M || !live())
                return currentBox;
            return CBox{Vector2D{}, M->m_size};
        }

        virtual void preWindowRender(Render::CRenderContext& ctx, CSurfacePassElement::SRenderData* rd) override {
            m_calls = 0;
        }

        virtual Render::SWindowTransformBuffer transform(Render::CRenderContext& ctx, const Render::SWindowTransformBuffer& in,
                                                         const Render::SWindowTransformContext& context) override {
            const auto W = m_w.lock();
            const auto M = context.monitor.lock();
            if (context.standalone || context.renderingSnapshot || !W || !M || !live() || !in.framebuffer || !in.framebuffer->getTexture())
                return in;
            if (W->m_monitor.lock() != M)
                return in;

            const auto SIZE = M->m_transformedSize;
            const auto OUT  = ownFB(M, m_calls++, SIZE);
            if (!OUT)
                return in;

            {
                Render::GL::CFramebufferBindingGuard bindings{g_pHyprRenderer->glBackend()};
                auto                                 state = ctx.saveDrawState();
                g_pHyprRenderer->bindFB(ctx, OUT);
                ctx.m_data.damage = CRegion{0.0, 0.0, SIZE.x, SIZE.y};
                ctx.m_data.fbSize = SIZE;
                g_pHyprRenderer->setProjectionType(ctx, Render::RPT_EXPORT);
                g_pHyprRenderer->draw(ctx, CClearPassElement::SClearData{CHyprColor(0, 0, 0, 0)});
                SCtxScope scope(ctx);
                g_texOrigin = in.box.pos();
                paint(in.framebuffer->getTexture(), W, M, m_calls > 1);
                g_texOrigin = {};
            }

            return {.framebuffer = OUT, .box = CBox{0.0, 0.0, SIZE.x, SIZE.y}};
        }

      protected:
        PHLWINDOWREF m_w;

      private:
        int m_calls = 0;
    };

    class CGenieTransformer : public CGenieBase {
      public:
        CGenieTransformer(WP<SAnim> anim, PHLWINDOWREF w) : CGenieBase(w), m_anim(anim) {}
        virtual ~CGenieTransformer() = default;

        virtual bool live() const override {
            const auto ANIM = m_anim.lock();
            return ANIM && !ANIM->done;
        }

        virtual void paint(SP<Render::ITexture> tex, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) override {
            const auto ANIM = m_anim.lock();
            const CBox WIN  = windowPixelBox(w, m);
            const CBox ICON = toMonitorPixels(ANIM->icon, m);
            if (ANIM->style == 1)
                drawShape(tex, WIN, windowGeoPx(w, m), ICON, ANIM->t, true, m, false, matte, cornerOf(w, m));
            else if (ANIM->style == 2)
                drawHandoff(tex, WIN, windowGeoPx(w, m), ICON, ANIM->t, true, m, false, matte, cornerOf(w, m));
            else if (ANIM->style == 3)
                drawBeam(tex, WIN, windowGeoPx(w, m), ICON, ANIM->t, true, m, false, matte);
            else
                drawGenie(tex, WIN, ICON, ANIM->c, m, false, true);
        }

      private:
        WP<SAnim> m_anim;
    };

    class CGenieCloseElement : public IPassElement {
      public:
        explicit CGenieCloseElement(WP<SAnim> anim) : m_anim(anim) {}
        virtual ~CGenieCloseElement() = default;

        virtual std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override {
            SCtxScope  scope(ctx);
            const auto ANIM    = m_anim.lock();
            const auto MONITOR = ctx.m_data.pMonitor.lock();
            if (ANIM && !ANIM->done && ANIM->snapshot && MONITOR && ANIM->monitor == MONITOR) {
                if (ANIM->style == 1)
                    drawShape(ANIM->snapshot->getTexture(), ANIM->source, ANIM->geoPx, toMonitorPixels(ANIM->icon, MONITOR), ANIM->t, false, MONITOR, true, false, ANIM->corner);
                else if (ANIM->style == 2)
                    drawHandoff(ANIM->snapshot->getTexture(), ANIM->source, ANIM->geoPx, toMonitorPixels(ANIM->icon, MONITOR), ANIM->t, false, MONITOR, true, false, ANIM->corner);
                else if (ANIM->style == 3)
                    drawBeam(ANIM->snapshot->getTexture(), ANIM->source, ANIM->geoPx, toMonitorPixels(ANIM->icon, MONITOR), ANIM->t, false, MONITOR, true, false);
                else
                    drawGenie(ANIM->snapshot->getTexture(), ANIM->source, toMonitorPixels(ANIM->icon, MONITOR), ANIM->c, MONITOR, true, false);
            }
            return {};
        }

        virtual bool needsLiveBlur(Render::CRenderContext& ctx) override {
            return false;
        }
        virtual bool needsPrecomputeBlur(Render::CRenderContext& ctx) override {
            return false;
        }
        virtual const char* passName() override {
            return "CGenieCloseElement";
        }
        virtual ePassElementType type() override {
            return EK_CUSTOM;
        }
        virtual bool disableSimplification(Render::CRenderContext& ctx) override {
            return true;
        }

      private:
        WP<SAnim> m_anim;
    };

    class CHideTransformer : public CKillable {
      public:
        CHideTransformer() = default;
        virtual ~CHideTransformer() = default;

        virtual Render::SWindowTransformBuffer transform(Render::CRenderContext& ctx, const Render::SWindowTransformBuffer& in,
                                                         const Render::SWindowTransformContext& context) override {
            if (context.standalone || context.renderingSnapshot || !in.framebuffer)
                return in;
            Render::GL::CFramebufferBindingGuard bindings{g_pHyprRenderer->glBackend()};
            auto                                 state = ctx.saveDrawState();
            g_pHyprRenderer->bindFB(ctx, in.framebuffer);
            ctx.m_data.damage = CRegion{0.0, 0.0, in.box.w, in.box.h};
            ctx.m_data.fbSize = in.box.size();
            g_pHyprRenderer->setProjectionType(ctx, Render::RPT_EXPORT);
            g_pHyprRenderer->draw(ctx, CClearPassElement::SClearData{CHyprColor(0, 0, 0, 0)});
            return in;
        }
    };

    template <typename T, typename... Args>
    T* attach(const PHLWINDOW& w, Args&&... args) {
        return w->effects().transformers()->emplace<T>(std::forward<Args>(args)...);
    }

    void removeTransformer(const PHLWINDOWREF& window, Render::IWindowTransformer*& ptr) {
        if (!ptr)
            return;
        if (const auto W = window.lock()) {
            if (const auto K = dynamic_cast<CKillable*>(ptr))
                K->kill();
            W->effects().transformers()->removeInactive();
            g_pHyprRenderer->damageWindow(W);
        }
        ptr = nullptr;
    }

    void detachTransformer(SAnim& anim) {
        removeTransformer(anim.window, anim.transformer);
        removeTransformer(anim.window, anim.hider);
    }

    void warpWindow(const PHLWINDOW& w) {
        w->finishAnimation();
        for (auto& v : w->alpha().all()) {
            if (v)
                v->warp();
        }
    }

    std::string windowAddress(const PHLWINDOW& w) {
        return std::format("0x{:x}", rc<uintptr_t>(w.get()));
    }

    PHLWINDOW windowByAddress(const std::string& s) {
        uintptr_t addr = 0;
        try {
            addr = std::stoull(s, nullptr, 16);
        } catch (...) { return nullptr; }
        for (auto const& w : Desktop::windowState()->windows()) {
            if (rc<uintptr_t>(w.get()) == addr)
                return w;
        }
        return nullptr;
    }

    void damageAnim(SAnim& anim, const PHLMONITOR& m) {
        CBox win;
        if (anim.opening) {
            const auto W = anim.window.lock();
            if (!W)
                return;
            win = W->getFullWindowBoundingBox().translate(windowOffset(W));
        } else {
            win = anim.source.copy().scale(1.0 / m->m_scale).translate(m->m_position);
        }

        const CBox NOW = genieBounds(win, anim.icon);
        if (!anim.lastDamage.empty())
            g_pHyprRenderer->damageBox(anim.lastDamage);
        g_pHyprRenderer->damageBox(NOW);
        anim.lastDamage = NOW;
    }

    std::optional<CBox> iconForKeys(const std::vector<std::string>& keys, const PHLMONITOR& m) {
        std::optional<CBox> any;
        for (auto const& ic : g_icons) {
            if (!sameKeys(ic.keys, keys))
                continue;
            if (m && iconOnMonitor(ic.rect, m))
                return ic.rect;
            if (!any)
                any = ic.rect;
        }
        return any;
    }

    std::optional<CBox> iconForWindow(const PHLWINDOW& w) {
        const auto M = w->m_monitor.lock();
        for (auto const& o : g_origins) {
            if (o.window.lock() == w) {
                if (auto r = iconForKeys(o.keys, M))
                    return r;
                if (o.fromDock)
                    return o.rect;
                break;
            }
        }
        std::optional<CBox> any;
        for (auto const& ic : g_icons) {
            if (!windowMatches(w, ic.keys))
                continue;
            if (M && iconOnMonitor(ic.rect, M))
                return ic.rect;
            if (!any)
                any = ic.rect;
        }
        return any;
    }

    bool animatable(const PHLWINDOW& w) {
        if (!w || !w->m_workspace || !w->m_workspace->visible())
            return false;
        if (w->backend().traits().overrideRedirect || w->backend().parent())
            return false;
        if (Fullscreen::controller()->isFullscreen(w))
            return false;
        if (w->m_ruleApplicator->noAnim().valueOrDefault())
            return false;
        return true;
    }

    SP<SAnim> animFor(const PHLWINDOW& w, bool opening) {
        for (auto const& a : g_anims) {
            if (!a->done && a->opening == opening && a->window.lock() == w)
                return a;
        }
        return nullptr;
    }

    SP<SAnim> startOpen(const PHLWINDOW& w, const CBox& icon, const PHLMONITOR& monitor, int warpMs);

    void openTiledFromDock(const PHLWINDOW& w) {
        const auto MONITOR = w->m_monitor.lock();
        if (!MONITOR)
            return;
        for (auto const& ic : g_icons) {
            if (!windowMatches(w, ic.keys) || !iconOnMonitor(ic.rect, MONITOR))
                continue;
            g_origins.push_back({w, ic.keys, ic.rect, true});
            startOpen(w, ic.rect, MONITOR, 0);
            return;
        }
    }

    void onWindowOpen(PHLWINDOW w) {
        const auto NOW = Clock::now();
        std::erase_if(g_arms, [&](const SArm& a) { return NOW - a.at > std::chrono::seconds(10); });
        std::erase_if(g_origins, [](const SOrigin& o) { return !o.window.lock(); });

        if (!g_cfg.open || !animatable(w))
            return;

        auto it = std::ranges::find_if(g_arms, [&](const SArm& a) { return windowMatches(w, a.keys); });
        if (it == g_arms.end() && g_arms.size() == 1 && g_arms.front().fromDock && NOW - g_arms.front().at < std::chrono::milliseconds(3000))
            it = g_arms.begin();
        if (it == g_arms.end()) {
            if (g_cfg.tiled && !w->isFloating())
                openTiledFromDock(w);
            return;
        }

        const SArm ARM = *it;
        g_arms.erase(it);

        const auto MONITOR = w->m_monitor.lock();
        if (!MONITOR || !iconOnMonitor(ARM.rect, MONITOR))
            return;

        g_origins.push_back({w, ARM.keys, ARM.rect, ARM.fromDock});
        startOpen(w, ARM.rect, MONITOR, 0);
    }

    SP<SAnim> startOpen(const PHLWINDOW& w, const CBox& icon, const PHLMONITOR& monitor, int warpMs) {
        warpWindow(w);

        auto anim        = makeShared<SAnim>();
        anim->opening    = true;
        anim->window     = w;
        anim->monitor    = monitor;
        anim->icon       = icon;
        anim->start      = Clock::now();
        anim->warpUntil  = anim->start + std::chrono::milliseconds(warpMs);
        anim->durationMs = g_cfg.openMs;
        anim->c          = 1.0;
        anim->style      = g_cfg.style;

        anim->transformer = attach<CGenieTransformer>(w, anim, w);

        g_anims.push_back(anim);
        g_pHyprRenderer->damageMonitor(monitor);
        return anim;
    }

    std::string dispatchLua(const std::string& lua) {
        return HyprlandAPI::invokeHyprctlCommand("dispatch", lua);
    }

    std::string minimizeWindow(const PHLWINDOW& w) {
        if (!w || !w->mapped() || !w->m_workspace)
            return "no such window";
        if (isSpecial(w->m_workspace))
            return "already hidden";

        if (const auto OPENING = animFor(w, true)) {
            detachTransformer(*OPENING);
            OPENING->done = true;
        }

        const auto MONITOR = w->m_monitor.lock();
        const auto ICON    = iconForWindow(w);
        const bool ANIMATE = g_cfg.minimize && ICON && MONITOR && iconOnMonitor(*ICON, MONITOR) && animatable(w);

        if (ANIMATE) {
            const auto SNAPSHOT = g_pHyprRenderer->makeSnapshotFB(w);
            if (SNAPSHOT && SNAPSHOT->getTexture()) {
                auto anim        = makeShared<SAnim>();
                anim->opening    = false;
                anim->window     = w;
                anim->monitor    = MONITOR;
                anim->icon       = *ICON;
                anim->source     = windowPixelBox(w, MONITOR);
                anim->geoPx      = windowGeoPx(w, MONITOR);
                anim->corner     = cornerOf(w, MONITOR);
                anim->snapshot   = SNAPSHOT;
                anim->start      = Clock::now();
                anim->durationMs = g_cfg.closeMs;
                anim->c          = 0.0;
                anim->style      = g_cfg.style;

                anim->hider = attach<CHideTransformer>(w);

                g_anims.push_back(anim);
                g_pHyprRenderer->damageMonitor(MONITOR);
            }
        }

        return dispatchLua(std::format("hl.dsp.window.move({{ window = \"address:{}\", workspace = \"special:minimized\", follow = false }})", windowAddress(w)));
    }

    std::string restoreWindow(const PHLWINDOW& w) {
        if (!w || !w->mapped())
            return "no such window";

        for (auto const& a : g_anims) {
            if (!a->done && a->window.lock() == w) {
                detachTransformer(*a);
                a->done = true;
            }
        }

        const auto TARGET = Desktop::focusState()->monitor();
        if (!TARGET || !TARGET->m_activeWorkspace)
            return "no monitor";

        const auto ADDR = windowAddress(w);
        const auto NUM  = wsNum(TARGET->m_activeWorkspace);
        const auto WS   = NUM >= 0 ? std::to_string(NUM) : std::format("\"{}\"", TARGET->m_activeWorkspace->addressableName());
        dispatchLua(std::format("hl.dsp.window.move({{ window = \"address:{}\", workspace = {}, follow = true }})", ADDR, WS));
        dispatchLua(std::format("hl.dsp.focus({{ window = \"address:{}\" }})", ADDR));

        const auto MONITOR = w->m_monitor.lock();
        const auto ICON    = iconForWindow(w);
        if (g_cfg.minimize && ICON && MONITOR && iconOnMonitor(*ICON, MONITOR) && animatable(w))
            startOpen(w, *ICON, MONITOR, 120);

        return "ok";
    }

    std::string restoreAll() {
        const auto TARGET = Desktop::focusState()->monitor();
        if (!TARGET || !TARGET->m_activeWorkspace)
            return "no monitor";
        const auto NUM = wsNum(TARGET->m_activeWorkspace);
        const auto WS  = NUM >= 0 ? std::to_string(NUM) : std::format("\"{}\"", TARGET->m_activeWorkspace->addressableName());

        std::vector<PHLWINDOW> hidden;
        for (auto const& w : Desktop::windowState()->windows()) {
            if (w && w->mapped() && isSpecial(w->m_workspace) && w->m_workspace->addressableName().ends_with("minimized"))
                hidden.push_back(w);
        }
        for (auto const& w : hidden) {
            for (auto const& a : g_anims) {
                if (!a->done && a->window.lock() == w) {
                    detachTransformer(*a);
                    a->done = true;
                }
            }
            dispatchLua(std::format("hl.dsp.window.move({{ window = \"address:{}\", workspace = {}, follow = false }})", windowAddress(w), WS));
        }
        return std::format("ok {}", hidden.size());
    }

    const SBezier DECEL{0.05, 0.7, 0.1, 1.0};

    struct SFlightCfg {
        float flyMs     = 560.F;
        float backMs    = 460.F;
        float recedeMs  = 440.F;
        float returnMs  = 420.F;
        float scale     = 0.86F;
        float alpha     = 0.5F;
    } g_fly;

    CBox lerpBox(const CBox& a, const CBox& b, double t) {
        return CBox{lerp(a.x, b.x, t), lerp(a.y, b.y, t), lerp(a.w, b.w, t), lerp(a.h, b.h, t)};
    }

    CBox windowGeoLogical(const PHLWINDOW& w) {
        return CBox{w->position(Desktop::View::IGeometric::GEOMETRIC_CURRENT) + windowOffset(w), w->size(Desktop::View::IGeometric::GEOMETRIC_CURRENT)};
    }

    CBox windowFullLogical(const PHLWINDOW& w) {
        return w->getFullWindowBoundingBox().translate(windowOffset(w));
    }

    CBox mapFull(const CBox& geo, const CBox& full, const CBox& target) {
        const double SX = target.w / std::max(1.0, geo.w), SY = target.h / std::max(1.0, geo.h);
        return CBox{target.x + (full.x - geo.x) * SX, target.y + (full.y - geo.y) * SY, full.w * SX, full.h * SY};
    }

    void drawSub(SP<Render::ITexture> tex, const CBox& srcPx, const CBox& destPx, float alpha, bool flip, const PHLMONITOR& m) {
        if (!tex || srcPx.w < 1 || srcPx.h < 1 || destPx.w < 0.5 || destPx.h < 0.5 || alpha <= 0.F)
            return;
        if (!g_ctx)
            return;
        const auto    SIZE = tex->m_size;
        const CRegion FULL{0.0, 0.0, m->m_transformedSize.x, m->m_transformedSize.y};
        const CBox    SRC              = srcPx.copy().translate(-g_texOrigin);
        auto&         rd               = g_ctx->m_data;
        rd.primarySurfaceUVTopLeft     = {SRC.x / SIZE.x, SRC.y / SIZE.y};
        rd.primarySurfaceUVBottomRight = {(SRC.x + SRC.w) / SIZE.x, (SRC.y + SRC.h) / SIZE.y};
        CTexPassElement::SRenderData data;
        data.tex           = tex;
        data.box           = destPx;
        data.a             = alpha;
        data.allowCustomUV = true;
        data.damage        = FULL;
        g_pHyprRenderer->draw(*g_ctx, data, FULL);
        rd.primarySurfaceUVTopLeft     = Vector2D(-1, -1);
        rd.primarySurfaceUVBottomRight = Vector2D(-1, -1);
    }

    CBox windowGeoPx(const PHLWINDOW& w, const PHLMONITOR& m) {
        return windowGeoLogical(w).translate(-m->m_position).scale(m->m_scale);
    }

    double springAt(double sec, double z, double k) {
        const double W0 = std::sqrt(k);
        if (z >= 1.0)
            return 1.0 - std::exp(-W0 * sec) * (1.0 + W0 * sec);
        const double WD = W0 * std::sqrt(1.0 - z * z);
        return 1.0 - std::exp(-z * W0 * sec) * (std::cos(WD * sec) + z * W0 / WD * std::sin(WD * sec));
    }

    const SBezier SHAPE_PATH{0.4, 0.0, 0.2, 1.0};

    void drawShape(SP<Render::ITexture> tex, const CBox& fullPx, const CBox& geoPx, const CBox& iconPx, double t, bool opening, const PHLMONITOR& m, bool flip, bool matte,
                   const SCorner& corner) {
        if (!tex || geoPx.w < 1 || geoPx.h < 1)
            return;

        if (!opening && t >= 1.0)
            return;

        const double   U     = opening ? clamp01(t) : 1.0 - clamp01(t);
        const double   A     = SHAPE_PATH(clamp01(U / 0.62));
        const double   BT    = clamp01((U - 0.3) / 0.7);
        const double   B     = opening ? springAt(BT, 0.8, 60.0) / springAt(1.0, 0.8, 60.0) : SHAPE_PATH(BT);
        const Vector2D IC    = iconPx.middle(), WC = geoPx.middle();
        const double   D0    = std::min(iconPx.w, iconPx.h) * 0.8;
        const double   D1    = std::max(D0 * 1.5, 0.42 * std::min(geoPx.w, geoPx.h));
        const Vector2D SCN   = IC + (WC - IC) * A;
        const double   SD    = lerp(D0, D1, A * A);
        const CBox     SQ{SCN.x - SD / 2.0, SCN.y - SD / 2.0, SD, SD};
        const CBox     BOX   = lerpBox(SQ, geoPx, B);
        if (BOX.w < 1 || BOX.h < 1)
            return;
        const double   RR0      = clamp01((B - 0.05) / 0.7);
        const double   RR       = RR0 * RR0 * (3.0 - 2.0 * RR0);
        const double   contentA = clamp01((U - 0.36) / 0.26);
        const double   outsideA = (opening ? clamp01((U - 0.72) / 0.28) : clamp01((U - 0.6) / 0.3)) * RR;
        const double   ALPHA    = clamp01(U / 0.05);
        const CBox     DST      = mapFull(geoPx, fullPx, BOX);
        const double   N        = 2.0, AMP = 0.085, ROT = -1.6 * (1.0 - A) - 0.25 * (1.0 - RR);
        const double CX = BOX.x + BOX.w / 2.0, CY = BOX.y + BOX.h / 2.0, RA = BOX.w / 2.0, RB = BOX.h / 2.0;

        const double BS   = corner.border * BOX.w / std::max(1.0, geoPx.w);
        const CBox   RBOX = BOX.copy().expand(BS);
        CBox         QUAD = BOX.copy().expand(0.1 * std::max(BOX.w, BOX.h) + 2.0);
        if (outsideA > 0.0) {
            const double X0 = std::min(QUAD.x, DST.x), Y0 = std::min(QUAD.y, DST.y);
            const double X1 = std::max(QUAD.x + QUAD.w, DST.x + DST.w), Y1 = std::max(QUAD.y + QUAD.h, DST.y + DST.h);
            QUAD            = CBox{X0, Y0, X1 - X0, Y1 - Y0};
        }
        const bool DREW = drawProg(g_shapeProg, SHAPE_SRC, tex, QUAD, sc<float>(ALPHA), flip, m, [&](SGLProg& P) {
            const auto& K  = g_cfg.container;
            const auto& AC = g_cfg.accent;
            glUniform4f(P.u("accent"), AC.r * AC.a, AC.g * AC.a, AC.b * AC.a, AC.a);
            glUniform4f(P.u("shapeBox"), BOX.x, BOX.y, BOX.w, BOX.h);
            glUniform4f(P.u("dst"), DST.x, DST.y, std::max(1.0, DST.w), std::max(1.0, DST.h));
            glUniform4f(P.u("src"), fullPx.x, fullPx.y, fullPx.w, fullPx.h);
            glUniform4f(P.u("shape"), N, AMP, ROT, contentA);
            glUniform4f(P.u("container"), K.r * K.a, K.g * K.a, K.b * K.a, K.a);
            glUniform1i(P.u("matte"), matte ? 1 : 0);
            glUniform4f(P.u("rbox"), RBOX.x, RBOX.y, RBOX.w, RBOX.h);
            glUniform3f(P.u("corner"), corner.radius + BS, corner.power, RR);
            glUniform1f(P.u("outside"), outsideA);
        });
        if (DREW)
            return;

        constexpr int         PTS = 160;
        std::array<Vector2D, PTS> poly;
        for (int i = 0; i < PTS; ++i) {
            const double TH = sc<double>(i) / PTS * 2.0 * M_PI;
            const double C = std::abs(std::cos(TH)), S = std::abs(std::sin(TH));
            const double R = std::pow(std::pow(C / RA, N) + std::pow(S / RB, N), -1.0 / N) * (1.0 + AMP * std::cos(9.0 * (TH + ROT)));
            poly[i]        = {CX + std::cos(TH) * R, CY + std::sin(TH) * R};
        }

        double minY = poly[0].y, maxY = poly[0].y;
        for (auto const& p : poly) {
            minY = std::min(minY, p.y);
            maxY = std::max(maxY, p.y);
        }

        const CRegion FULL{0.0, 0.0, m->m_transformedSize.x, m->m_transformedSize.y};
        const double  RH   = std::max(1.0, (maxY - minY) / 260.0);
        const auto    SIZE = tex->m_size;
        if (!g_ctx)
            return;
        auto&         rd   = g_ctx->m_data;

        auto emit = [&](double x0, double x1, double y0, double y1) {
            const CBox R{x0, y0, x1 - x0, y1 - y0};
            if (R.w < 0.5 || R.h < 0.5)
                return;
            if (!matte && contentA < 1.0)
                g_pHyprRenderer->draw(*g_ctx, CRectPassElement::SRectData{.box = R, .color = g_cfg.container}, FULL);
            if (contentA <= 0.0)
                return;
            const double SX = fullPx.w / std::max(1.0, DST.w), SY = fullPx.h / std::max(1.0, DST.h);
            const double U0 = fullPx.x + (R.x - DST.x) * SX - g_texOrigin.x, V0 = fullPx.y + (R.y - DST.y) * SY - g_texOrigin.y;
            rd.primarySurfaceUVTopLeft     = {U0 / SIZE.x, V0 / SIZE.y};
            rd.primarySurfaceUVBottomRight = {(U0 + R.w * SX) / SIZE.x, (V0 + R.h * SY) / SIZE.y};
            CTexPassElement::SRenderData data;
            data.tex           = tex;
            data.box           = R;
            data.a             = matte ? 1.F : sc<float>(contentA);
            data.allowCustomUV = true;
            data.damage        = FULL;
            g_pHyprRenderer->draw(*g_ctx, data, FULL);
            rd.primarySurfaceUVTopLeft     = Vector2D(-1, -1);
            rd.primarySurfaceUVBottomRight = Vector2D(-1, -1);
        };

        bool   open = false;
        double runX0 = 0, runX1 = 0, runY = 0;
        std::vector<double> xs;
        for (double y = minY; y < maxY; y += RH) {
            const double YC = y + RH / 2.0;
            xs.clear();
            for (int i = 0; i < PTS; ++i) {
                const auto& A = poly[i];
                const auto& B = poly[(i + 1) % PTS];
                if ((A.y <= YC && YC < B.y) || (B.y <= YC && YC < A.y))
                    xs.push_back(A.x + (YC - A.y) * (B.x - A.x) / (B.y - A.y));
            }
            std::ranges::sort(xs);
            if (xs.size() == 2) {
                if (open && std::abs(xs[0] - runX0) < 0.6 && std::abs(xs[1] - runX1) < 0.6)
                    continue;
                if (open)
                    emit(runX0, runX1, runY, y);
                open  = true;
                runX0 = xs[0];
                runX1 = xs[1];
                runY  = y;
                continue;
            }
            if (open) {
                emit(runX0, runX1, runY, y);
                open = false;
            }
            for (size_t i = 0; i + 1 < xs.size(); i += 2)
                emit(xs[i], xs[i + 1], y, y + RH);
        }
        if (open)
            emit(runX0, runX1, runY, maxY);
    }

    void drawHandoff(SP<Render::ITexture> tex, const CBox& fullPx, const CBox& geoPx, const CBox& iconPx, double t, bool opening, const PHLMONITOR& m, bool flip, bool matte,
                     const SCorner& corner) {
        if (!tex || geoPx.w < 1 || geoPx.h < 1)
            return;
        if (!opening && t >= 1.0)
            return;

        const double U  = opening ? clamp01(t) : 1.0 - clamp01(t);
        const double TX = STANDARD(clamp01(U / 0.85));
        const double TY = STANDARD(clamp01((U - 0.08) / 0.92));
        const CBox   BOX{lerp(iconPx.x, geoPx.x, TX), lerp(iconPx.y, geoPx.y, TY), lerp(iconPx.w, geoPx.w, TX), lerp(iconPx.h, geoPx.h, TY)};
        if (BOX.w < 1 || BOX.h < 1)
            return;

        const CBox   DST      = mapFull(geoPx, fullPx, CBox{BOX.x, BOX.y, BOX.w, BOX.w * geoPx.h / geoPx.w});
        const double CA0      = clamp01((U - 0.25) / 0.4);
        const double contentA = CA0 * CA0 * (3.0 - 2.0 * CA0);
        const double outsideA = clamp01((U - 0.85) / 0.15);
        const double ALPHA    = clamp01(U / 0.05);
        const double BS       = corner.border * BOX.w / std::max(1.0, geoPx.w);
        const double RAD      = lerp(std::min(iconPx.w, iconPx.h) * 0.3, corner.radius, U) + BS;
        const double POW      = lerp(2.0, corner.power, U);
        const CBox   RBOX     = BOX.copy().expand(BS);
        CBox         QUAD     = RBOX.copy().expand(4.0);
        if (outsideA > 0.0) {
            const double X0 = std::min(QUAD.x, DST.x), Y0 = std::min(QUAD.y, DST.y);
            const double X1 = std::max(QUAD.x + QUAD.w, DST.x + DST.w), Y1 = std::max(QUAD.y + QUAD.h, DST.y + DST.h);
            QUAD            = CBox{X0, Y0, X1 - X0, Y1 - Y0};
        }
        drawProg(g_shapeProg, SHAPE_SRC, tex, QUAD, sc<float>(ALPHA), flip, m, [&](SGLProg& P) {
            const auto& K = g_cfg.container;
            glUniform4f(P.u("accent"), K.r * K.a, K.g * K.a, K.b * K.a, K.a);
            glUniform4f(P.u("container"), K.r * K.a, K.g * K.a, K.b * K.a, K.a);
            glUniform4f(P.u("shapeBox"), BOX.x, BOX.y, BOX.w, BOX.h);
            glUniform4f(P.u("dst"), DST.x, DST.y, std::max(1.0, DST.w), std::max(1.0, DST.h));
            glUniform4f(P.u("src"), fullPx.x, fullPx.y, fullPx.w, fullPx.h);
            glUniform4f(P.u("shape"), 2.0, 0.0, 0.0, contentA);
            glUniform1i(P.u("matte"), matte ? 1 : 0);
            glUniform4f(P.u("rbox"), RBOX.x, RBOX.y, RBOX.w, RBOX.h);
            glUniform3f(P.u("corner"), RAD, POW, 1.0);
            glUniform1f(P.u("outside"), outsideA);
        });
    }

    void drawBeam(SP<Render::ITexture> tex, const CBox& fullPx, const CBox& geoPx, const CBox& iconPx, double t, bool opening, const PHLMONITOR& m, bool flip, bool matte) {
        if (!tex || geoPx.w < 1 || geoPx.h < 1)
            return;
        if (!opening && t >= 1.0)
            return;

        const double   U      = opening ? clamp01(t) : 1.0 - clamp01(t);
        const Vector2D IC     = iconPx.middle();
        const auto     S      = sideFor(iconPx, m);
        const bool     V      = geoPx.containsPoint(IC) || S == SIDE_BOTTOM || S == SIDE_TOP;
        const double   FLO    = V ? fullPx.y : fullPx.x, FHI = FLO + (V ? fullPx.h : fullPx.w);
        const double   GLO    = V ? geoPx.y : geoPx.x, GHI = GLO + (V ? geoPx.h : geoPx.w);
        const double   OA     = V ? IC.y : IC.x, OX = V ? IC.x : IC.y;
        const double   E0     = clamp01((U - 0.08) / 0.82);
        const double   E      = E0 * E0 * (3.0 - 2.0 * E0);
        const double   ENV    = std::pow(std::max(0.0, std::sin(M_PI * U)), 0.6);
        const double   Y0     = std::clamp(OA, GLO, GHI);
        const double   LO     = lerp(Y0, FLO, E), HI = lerp(Y0, FHI, E);
        const bool     CONE   = OA > GHI || OA < GLO;
        const double   FRONT  = OA > GHI ? LO : HI;
        const double   HW     = CONE && std::abs(FRONT - OA) > 1.0 ? std::max(1.0, (V ? iconPx.w : iconPx.h) * 0.3) : 0.0;
        const double   THICK  = std::max(1.5, 2.0 * m->m_scale);

        drawProg(g_beamProg, BEAM_SRC, tex, genieBounds(fullPx, iconPx), 1.F, flip, m, [&](SGLProg& P) {
            const auto& C = g_cfg.beam;
            glUniform4f(P.u("full"), fullPx.x, fullPx.y, fullPx.w, fullPx.h);
            glUniform4f(P.u("geo"), geoPx.x, geoPx.y, geoPx.w, geoPx.h);
            glUniform4f(P.u("band"), LO, HI, E, ENV);
            glUniform2f(P.u("lim"), FLO, FHI);
            glUniform4f(P.u("cone"), OA, OX, HW, FRONT);
            glUniform4f(P.u("glow"), C.r, C.g, C.b, THICK);
            glUniform1i(P.u("vertical"), V ? 1 : 0);
            glUniform1i(P.u("matte"), matte ? 1 : 0);
        });
    }



    bool busyElsewhere(const PHLWINDOW& w);

    enum eMoveStyle : uint8_t {
        MOVE_SLINKY = 0,
        MOVE_SHAPE,
        MOVE_ELASTIC,
        MOVE_AROUND,
    };

    struct SMove;
    void takeBend(const PHLWINDOW& w, SMove& mv);

    struct SMove {
        PHLWINDOWREF                window;
        PHLMONITORREF               monitor;
        CBox                        fromFull;
        CBox                        fromGeo;
        Clock::time_point           start;
        float                       durMs = 450.F;
        int                         style = 0;
        double                      u     = 0.0;
        double                      t     = 0.0;
        double                      last  = 0.0;
        std::array<STrack, 4>       edge;
        STrack                      front;
        Patch                       bendX{}, bendY{};
        bool                        bent = false;
        Render::IWindowTransformer* transformer = nullptr;
        CBox                        lastDamage;
        bool                        done = false;
    };
    std::vector<SP<SMove>> g_moves;

    struct SGoal {
        PHLWINDOWREF    window;
        CBox            goal;
        PHLWORKSPACEREF workspace;
        CBox            drawn;
    };
    std::unordered_map<uintptr_t, SGoal> g_goals;

    SP<SMove> moveFor(const PHLWINDOW& w) {
        for (auto const& mv : g_moves) {
            if (!mv->done && mv->window.lock() == w)
                return mv;
        }
        return nullptr;
    }

    struct SMovePose {
        CBox   box;
        double vx = 0.0, vy = 0.0;
        double front = 1.0;
    };

    SMovePose movePoseAt(const SMove& mv, double t) {
        const auto L = mv.edge[0].at(t), T = mv.edge[1].at(t), R = mv.edge[2].at(t), B = mv.edge[3].at(t);
        return {.box   = CBox{L.x, T.x, std::max(20.0, R.x - L.x), std::max(20.0, B.x - T.x)},
                .vx    = (L.v + R.v) / 2.0,
                .vy    = (T.v + B.v) / 2.0,
                .front = clamp01(mv.front.at(t).x)};
    }

    CBox moveGeoAt(const SMove& mv, const CBox& toGeo) {
        if (mv.style == MOVE_SHAPE)
            return lerpBox(mv.fromGeo, toGeo, springAt(mv.u, 0.75, 70.0));
        return movePoseAt(mv, mv.t).box;
    }

    double moveOmega(int style, float durMs) {
        return (style == MOVE_AROUND ? 8.8 : 9.4) / std::max(1.F, durMs);
    }

    void drawSpringMove(SP<Render::ITexture> tex, const SMove& mv, const PHLWINDOW& w, const PHLMONITOR& m) {
        const CBox   FULL  = windowPixelBox(w, m);
        const CBox   GOAL  = windowGeoPx(w, m);
        const double SC    = m->m_scale;
        const auto   POSE  = movePoseAt(mv, mv.t);
        const CBox   BOX   = POSE.box.copy().translate(-m->m_position).scale(SC);
        const double REF   = moveOmega(mv.style, mv.durMs) * 0.42 * 760.0;
        const double NX    = clampAbs(POSE.vx / REF, 1.0), NY = clampAbs(POSE.vy / REF, 1.0);
        const double N     = std::min(1.0, std::hypot(NX, NY));
        const double FRONT = POSE.front, REAR = 1.0 - FRONT;

        SLook        look;
        look.geo    = GOAL;
        look.full   = FULL;
        look.crop   = coverOf(BOX, GOAL);
        look.size   = {BOX.w, BOX.h};
        look.corner = cornerOf(w, m);

        const double KEEP = mv.bent ? springStep(1.0, 0.0, mv.t, 0.55, 14.0 / std::max(1.F, mv.durMs)).x * SC : 0.0;
        const bool   BENT = std::abs(KEEP) > 0.002;
        const auto   BEND = [&](SPoint p, double u, double v) {
            if (!BENT)
                return p;
            p.x += patchAt(mv.bendX, clamp01(u), clamp01(v)) * KEEP;
            p.y += patchAt(mv.bendY, clamp01(u), clamp01(v)) * KEEP;
            return p;
        };
        const int CELLS = BENT ? 16 : 1;

        bool      drew = false;
        if (mv.style == MOVE_ELASTIC) {
            const double G   = std::max(std::abs(BOX.w - GOAL.w) / m->m_transformedSize.x, std::abs(BOX.h - GOAL.h) / m->m_transformedSize.y);
            const CBox   B   = scaledAbout(BOX, 1.0 - 0.1 * REAR * clamp01(G * 2.4));
            look.dim         = 1.0 - 0.4 * REAR * clamp01(G * 1.6);
            drew             = drawMesh(tex, look, CELLS, m, [&](double u, double v) { return BEND({B.x + u * B.w, B.y + v * B.h}, u, v); });
        } else if (mv.style == MOVE_AROUND) {
            const double REACH = (90.0 * FRONT + 100.0 * REAR) * SC;
            const CBox   B     = scaledAbout(BOX, 1.0 + 0.02 * FRONT * N - 0.22 * REAR * N, -NY * REACH, NX * REACH);
            const double A     = clampAbs(NX + NY, 1.0) * (FRONT - REAR) * 3.2 * M_PI / 180.0, CA = std::cos(A), SA = std::sin(A);
            const auto   MID   = B.middle();
            look.dim           = 1.0 - 0.45 * REAR * N;
            drew               = drawMesh(tex, look, CELLS, m, [&](double u, double v) {
                const double X = B.x + u * B.w - MID.x, Y = B.y + v * B.h - MID.y;
                return BEND({MID.x + X * CA - Y * SA, MID.y + X * SA + Y * CA}, u, v);
            });
        } else {
            const double LAG = 0.16 * FRONT + 0.128 * REAR, PINCH = 0.13 * FRONT + 0.195 * REAR;
            const auto   HEAD = [](double a, double n) { return n >= 0.0 ? a : 1.0 - a; };
            look.dim          = 1.0 - 0.3 * REAR * N;
            drew              = drawMesh(tex, look, 16, m, [&](double u, double v) {
                const double HX = HEAD(u, NX), HY = HEAD(v, NY);
                const double TX = std::max(0.0, 1.0 - HX), TY = std::max(0.0, 1.0 - HY);
                const double KY = 1.0 - PINCH * std::abs(NX) * smooth01(HX), KX = 1.0 - PINCH * std::abs(NY) * smooth01(HY);
                return BEND({BOX.x + (0.5 + (u - 0.5) * KX) * BOX.w - LAG * NX * BOX.w * TX * TX, BOX.y + (0.5 + (v - 0.5) * KY) * BOX.h - LAG * NY * BOX.h * TY * TY}, u, v);
            });
        }
        if (!drew)
            drawSub(tex, FULL, mapFull(GOAL, FULL, BOX), 1.F, false, m);
    }

    void drawMove(SP<Render::ITexture> tex, const SMove& mv, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) {
        if (mv.style != MOVE_SHAPE) {
            drawSpringMove(tex, mv, w, m);
            return;
        }

        const CBox TOFULL   = windowPixelBox(w, m);
        const CBox TOGEO    = windowGeoPx(w, m);
        const CBox FROMGEO  = toMonitorPixels(mv.fromGeo, m);

        const double P    = springAt(mv.u, 0.75, 70.0);
        const double BUMP = std::sin(M_PI * clamp01(P));
        const CBox   B0   = lerpBox(FROMGEO, TOGEO, P);
        const double SCL  = 1.0 - 0.14 * BUMP;
        const CBox   BOX{B0.middle().x - B0.w * SCL / 2.0, B0.middle().y - B0.h * SCL / 2.0, B0.w * SCL, B0.h * SCL};
        if (BOX.w < 1 || BOX.h < 1)
            return;
        const double RR   = 1.0 - 0.45 * BUMP;
        const double DIRX = TOGEO.middle().x - FROMGEO.middle().x, DIRY = TOGEO.middle().y - FROMGEO.middle().y;
        const double DIR  = (std::abs(DIRX) >= std::abs(DIRY) ? DIRX : DIRY) >= 0 ? -1.0 : 1.0;
        const double ROT  = DIR * 1.4 * clamp01(P);
        const CBox   DST  = mapFull(TOGEO, TOFULL, BOX);
        const SCorner CR  = cornerOf(w, m);
        const CBox   QUAD = BOX.copy().expand(0.1 * std::max(BOX.w, BOX.h) + 2.0);
        const bool   DREW = drawProg(g_shapeProg, SHAPE_SRC, tex, QUAD, 1.F, false, m, [&](SGLProg& PR) {
            const auto& K  = g_cfg.container;
            const auto& AC = g_cfg.accent;
            glUniform4f(PR.u("accent"), AC.r * AC.a, AC.g * AC.a, AC.b * AC.a, AC.a);
            glUniform4f(PR.u("shapeBox"), BOX.x, BOX.y, BOX.w, BOX.h);
            glUniform4f(PR.u("dst"), DST.x, DST.y, std::max(1.0, DST.w), std::max(1.0, DST.h));
            glUniform4f(PR.u("src"), TOFULL.x, TOFULL.y, TOFULL.w, TOFULL.h);
            glUniform4f(PR.u("shape"), 2.0, 0.06, ROT, 1.0);
            glUniform4f(PR.u("container"), K.r * K.a, K.g * K.a, K.b * K.a, K.a);
            glUniform1i(PR.u("matte"), matte ? 1 : 0);
            glUniform4f(PR.u("rbox"), BOX.x, BOX.y, BOX.w, BOX.h);
            glUniform3f(PR.u("corner"), CR.radius, CR.power, RR);
            glUniform1f(PR.u("outside"), 0.0);
        });
        if (!DREW)
            drawSub(tex, TOFULL, DST, 1.F, false, m);
    }

    class CMoveTransformer : public CGenieBase {
      public:
        CMoveTransformer(WP<SMove> mv, PHLWINDOWREF w) : CGenieBase(w), m_move(mv) {}
        virtual ~CMoveTransformer() = default;

        virtual bool live() const override {
            const auto MV = m_move.lock();
            return MV && !MV->done;
        }

        virtual void paint(SP<Render::ITexture> tex, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) override {
            drawMove(tex, *m_move.lock(), w, m, matte);
        }

      private:
        WP<SMove> m_move;
    };

    void endMove(SMove& mv) {
        if (mv.transformer)
            removeTransformer(mv.window, mv.transformer);
        mv.done = true;
        if (!mv.lastDamage.empty())
            g_pHyprRenderer->damageBox(mv.lastDamage);
    }

    bool dragging() {
        return g_layoutManager && g_layoutManager->dragController() && g_layoutManager->dragController()->mode() != MBIND_INVALID;
    }

    struct SShift {
        PHLWINDOW window;
        CBox      drawn;
        double    dist = 0.0;
        bool      jump = false;
    };

    void aimMove(SMove& mv, const CBox& goal, bool front, double t) {
        const auto   POSE = movePoseAt(mv, t);
        const double DUR  = std::max(1.F, mv.durMs);
        const double REAR = front ? 0.0 : 1.0;
        const std::array<double, 4> G{goal.x, goal.y, goal.x + goal.w, goal.y + goal.h};
        const std::array<double, 4> X{POSE.box.x, POSE.box.y, POSE.box.x + POSE.box.w, POSE.box.y + POSE.box.h};

        for (size_t i = 0; i < 4; ++i) {
            if (std::abs(mv.edge[i].goal() - G[i]) < 0.5 && std::abs(X[i] - G[i]) < 0.5)
                continue;
            if (mv.style != MOVE_ELASTIC) {
                mv.edge[i].to(t + REAR * (mv.style == MOVE_AROUND ? 0.02 : 0.03) * DUR, G[i], 0.86, moveOmega(mv.style, mv.durMs));
                continue;
            }
            const bool   HOR   = i % 2 == 0;
            const double DELTA = HOR ? goal.middle().x - POSE.box.middle().x : goal.middle().y - POSE.box.middle().y;
            const bool   LEAD  = (DELTA >= 0.0) == (i >= 2);
            mv.edge[i].to(t + (REAR * 0.05 + (LEAD ? 0.0 : 0.1)) * DUR, G[i], LEAD ? 0.88 : 0.84, (LEAD ? 13.5 : 8.2) / DUR);
        }
        mv.front.to(t, front ? 1.0 : 0.0, 0.9995, 14.0 / DUR);
        mv.last = t;
    }

    void startMove(const PHLWINDOW& w, const PHLMONITOR& m, const CBox& drawn, bool front) {
        const CBox CURGEO  = windowGeoLogical(w);
        const CBox CURFULL = windowFullLogical(w);
        CBox       fromGeo = drawn;
        const auto OLD     = moveFor(w);
        const int  STYLE   = g_cfg.moveStyle;

        if (OLD && OLD->style == STYLE && STYLE != MOVE_SHAPE) {
            OLD->t = msSince(OLD->start);
            w->positionAnimation()->warp();
            w->sizeAnimation()->warp();
            aimMove(*OLD, windowGeoLogical(w), front, OLD->t);
            g_pHyprRenderer->damageMonitor(m);
            return;
        }

        if (OLD) {
            fromGeo = moveGeoAt(*OLD, windowGeoLogical(w));
            endMove(*OLD);
        }
        const CBox FROMFULL = mapFull(CURGEO, CURFULL, fromGeo);
        auto mv      = makeShared<SMove>();
        mv->fromGeo  = fromGeo;
        takeBend(w, *mv);
        w->positionAnimation()->warp();
        w->sizeAnimation()->warp();

        mv->window   = w;
        mv->monitor  = m;
        mv->fromFull = FROMFULL;
        mv->start    = Clock::now();
        mv->durMs    = g_cfg.moveMs;
        mv->style    = STYLE;
        if (STYLE != MOVE_SHAPE) {
            mv->edge[0].x0 = fromGeo.x;
            mv->edge[1].x0 = fromGeo.y;
            mv->edge[2].x0 = fromGeo.x + fromGeo.w;
            mv->edge[3].x0 = fromGeo.y + fromGeo.h;
            mv->front.x0   = front ? 1.0 : 0.0;
            aimMove(*mv, windowGeoLogical(w), front, 0.0);
        }

        mv->transformer = attach<CMoveTransformer>(w, mv, w);
        g_moves.push_back(mv);
        g_pHyprRenderer->damageMonitor(m);
    }

    void raiseFront(const PHLWINDOW& front, const std::vector<SShift>& movers) {
        if (!front || front->isFloating())
            return;
        bool found = false;
        for (auto const& w : Desktop::windowState()->windows()) {
            if (w == front) {
                found = true;
                continue;
            }
            if (found && std::ranges::any_of(movers, [&](const SShift& s) { return s.window == w; })) {
                Desktop::windowState()->raise(front);
                return;
            }
        }
    }

    void scanMoves(const PHLMONITOR& m) {
        if (!g_cfg.move) {
            if (!g_goals.empty())
                g_goals.clear();
            return;
        }
        const bool          DRAG   = dragging();
        const bool          SPRING = g_cfg.moveStyle != MOVE_SHAPE;
        std::vector<SShift> shifts;
        for (auto const& w : Desktop::windowState()->windows()) {
            if (!w->mapped() || w->isHidden() || !w->m_workspace || w->m_monitor.lock() != m)
                continue;
            const CBox GOAL  = w->geometricBox(Desktop::View::IGeometric::GEOMETRIC_GOAL);
            const CBox DRAWN = windowGeoLogical(w);
            const auto KEY   = rc<uintptr_t>(w.get());
            auto       it    = g_goals.find(KEY);
            if (it == g_goals.end() || it->second.window.lock() != w) {
                g_goals[KEY] = {w, GOAL, w->m_workspace, DRAWN};
                continue;
            }
            auto&      g      = it->second;
            const CBox PREV   = g.goal;
            const CBox WAS    = g.drawn;
            const bool SAMEWS = g.workspace.lock() == w->m_workspace;
            g.goal            = GOAL;
            g.workspace       = w->m_workspace;
            g.drawn           = DRAWN;
            if (!SAMEWS)
                continue;
            const double D    = std::hypot(GOAL.x - PREV.x, GOAL.y - PREV.y);
            const bool   JUMP = D >= 24.0;
            if (!JUMP && !(SPRING && std::max({D, std::abs(GOAL.w - PREV.w), std::abs(GOAL.h - PREV.h)}) >= 1.0))
                continue;
            if (DRAG || w->isFloating() || pinned(w) || !w->m_workspace->visible() || w->m_workspace->m_renderOffset->isBeingAnimated() || !animatable(w))
                continue;
            if (animFor(w, true) || busyElsewhere(w))
                continue;
            shifts.push_back({w, WAS, D, JUMP});
        }
        if (g_goals.size() > 256)
            std::erase_if(g_goals, [](const auto& kv) { return !kv.second.window.lock(); });
        if (shifts.empty())
            return;

        const bool ANYJUMP = std::ranges::any_of(shifts, [](const SShift& s) { return s.jump; });
        std::erase_if(shifts, [&](const SShift& s) { return !s.jump && !ANYJUMP && !moveFor(s.window); });
        if (shifts.empty())
            return;

        const auto FOCUSED = Desktop::focusState()->window();
        PHLWINDOW  front;
        for (auto const& s : shifts) {
            if (s.window == FOCUSED)
                front = s.window;
        }
        if (!front)
            front = std::ranges::max_element(shifts, {}, &SShift::dist)->window;
        if (SPRING)
            raiseFront(front, shifts);
        for (auto const& s : shifts)
            startMove(s.window, m, s.drawn, s.window == front);
    }

    bool moveSettled(const SMove& mv) {
        if (mv.t < mv.last + mv.durMs)
            return false;
        if (mv.t > mv.last + mv.durMs * 1.7)
            return true;
        return std::ranges::all_of(mv.edge, [&](const STrack& e) { return std::abs(e.at(mv.t).x - e.goal()) < 0.1; });
    }

    void tickMoves(const PHLMONITOR& m, Clock::time_point now) {
        for (auto const& mv : g_moves) {
            if (mv->done || mv->monitor.lock() != m)
                continue;
            const auto W = mv->window.lock();
            if (!W || !W->mapped()) {
                if (W)
                    endMove(*mv);
                mv->done = true;
                continue;
            }
            mv->t         = std::chrono::duration<double, std::milli>(now - mv->start).count();
            mv->u         = clamp01(mv->t / std::max(1.F, mv->durMs));
            const CBox TO = windowFullLogical(W);
            CBox       dmg;
            if (mv->style == MOVE_SHAPE) {
                const double X0 = std::min(TO.x, mv->fromFull.x), Y0 = std::min(TO.y, mv->fromFull.y);
                const double X1 = std::max(TO.x + TO.w, mv->fromFull.x + mv->fromFull.w), Y1 = std::max(TO.y + TO.h, mv->fromFull.y + mv->fromFull.h);
                dmg             = CBox{X0, Y0, X1 - X0, Y1 - Y0}.expand(0.08 * std::max(X1 - X0, Y1 - Y0));
            } else {
                const CBox NOW = mapFull(windowGeoLogical(W), TO, movePoseAt(*mv, mv->t).box).expand(8.0);
                dmg            = NOW.copy().expand(0.2 * std::max(NOW.w, NOW.h) + 110.0);
            }
            if (!mv->lastDamage.empty())
                g_pHyprRenderer->damageBox(mv->lastDamage);
            g_pHyprRenderer->damageBox(dmg);
            mv->lastDamage = dmg;
            if (mv->style == MOVE_SHAPE ? mv->u >= 1.0 : moveSettled(*mv))
                endMove(*mv);
        }
        std::erase_if(g_moves, [](const SP<SMove>& mv) { return mv->done; });
    }

    struct SDrag {
        PHLWINDOWREF                          window;
        PHLMONITORREF                         monitor;
        int                                   style = 1;
        bool                                  held  = true;
        bool                                  calm  = false;
        Vector2D                              grab{0.5, 0.1};
        Vector2D                              pos;
        Vector2D                              speed;
        Vector2D                              tilt, tiltV;
        std::array<std::array<double, 4>, 16> grid{};
        double                                amount = 1.0;
        Clock::time_point                     last;
        Render::IWindowTransformer*           transformer = nullptr;
        CBox                                  lastDamage;
        bool                                  done = false;
    };
    std::vector<SP<SDrag>> g_drags;

    SP<SDrag> dragFor(const PHLWINDOW& w) {
        for (auto const& d : g_drags) {
            if (!d->done && d->window.lock() == w)
                return d;
        }
        return nullptr;
    }

    std::function<SPoint(double, double)> dragPlace(const SDrag& d, const CBox& GEO, double SC) {
        if (d.style == 2) {
            Patch px, py;
            for (size_t j = 0; j < 4; ++j) {
                for (size_t i = 0; i < 4; ++i) {
                    const auto& P = d.grid[j * 4 + i];
                    px[j][i]      = (P[0] - (d.pos.x + i / 3.0 * GEO.w / SC)) * d.amount * SC;
                    py[j][i]      = (P[1] - (d.pos.y + j / 3.0 * GEO.h / SC)) * d.amount * SC;
                }
            }
            px              = patchThrough(px);
            py              = patchThrough(py);
            const double AX = patchAt(px, d.grab.x, d.grab.y), AY = patchAt(py, d.grab.x, d.grab.y);
            return [=](double u, double v) {
                const double U = clamp01(u), V = clamp01(v);
                return SPoint{GEO.x + u * GEO.w + patchAt(px, U, V) - AX, GEO.y + v * GEO.h + patchAt(py, U, V) - AY};
            };
        }
        const Vector2D GRAB = d.grab;
        const double   RY = -d.tilt.x * d.amount * 0.42, RX = d.tilt.y * d.amount * 0.36, RZ = -d.tilt.x * d.amount * 0.1 * std::clamp((0.5 - d.grab.y) * -4.0, -1.0, 1.0);
        const double   F = 1500.0 * SC, GX = GEO.x + d.grab.x * GEO.w, GY = GEO.y + d.grab.y * GEO.h;
        return [=](double u, double v) {
            const double X0 = (u - GRAB.x) * GEO.w, Y0 = (v - GRAB.y) * GEO.h;
            const double X = X0 * std::cos(RZ) - Y0 * std::sin(RZ), Y = X0 * std::sin(RZ) + Y0 * std::cos(RZ);
            const double Z = -X * std::sin(RY) - Y * std::sin(RX), K = F / std::max(F * 0.2, F + Z);
            return SPoint{GX + X * std::cos(RY) * K, GY + Y * std::cos(RX) * K, 1.0 / K};
        };
    }

    void drawDrag(SP<Render::ITexture> tex, const SDrag& d, const PHLWINDOW& w, const PHLMONITOR& m) {
        const CBox FULL = windowPixelBox(w, m);
        const CBox GEO  = windowGeoPx(w, m);

        SLook      look;
        look.geo    = GEO;
        look.full   = FULL;
        look.size   = {GEO.w, GEO.h};
        look.corner = cornerOf(w, m);
        if (!drawMesh(tex, look, d.style == 2 ? 16 : 1, m, dragPlace(d, GEO, m->m_scale)))
            drawSub(tex, FULL, FULL, 1.F, false, m);
    }

    class CDragTransformer : public CGenieBase {
      public:
        CDragTransformer(WP<SDrag> d, PHLWINDOWREF w) : CGenieBase(w), m_drag(d) {}
        virtual ~CDragTransformer() = default;

        virtual bool live() const override {
            const auto D = m_drag.lock();
            return D && !D->done && !D->calm;
        }

        virtual void paint(SP<Render::ITexture> tex, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) override {
            drawDrag(tex, *m_drag.lock(), w, m);
        }

      private:
        WP<SDrag> m_drag;
    };

    void endDrag(SDrag& d) {
        removeTransformer(d.window, d.transformer);
        d.done = true;
        if (!d.lastDamage.empty())
            g_pHyprRenderer->damageBox(d.lastDamage);
    }

    void takeBend(const PHLWINDOW& w, SMove& mv) {
        const auto D = dragFor(w);
        if (!D)
            return;
        const CBox GEO{D->pos.x, D->pos.y, mv.fromGeo.w, mv.fromGeo.h};
        const auto PLACE = dragPlace(*D, GEO, 1.0);
        for (size_t j = 0; j < 4; ++j) {
            for (size_t i = 0; i < 4; ++i) {
                const auto P   = PLACE(i / 3.0, j / 3.0);
                mv.bendX[j][i] = P.x - (GEO.x + i / 3.0 * GEO.w);
                mv.bendY[j][i] = P.y - (GEO.y + j / 3.0 * GEO.h);
            }
        }
        mv.bendX = patchThrough(mv.bendX);
        mv.bendY = patchThrough(mv.bendY);
        mv.bent  = !D->calm;
        endDrag(*D);
    }

    double overhang(const CBox& box, const PHLMONITOR& m) {
        const auto OWN  = monitorLogical(m);
        double     most = 0.0;
        for (auto const& o : State::monitorState()->monitors()) {
            if (!o || o == m || !o->m_enabled)
                continue;
            const auto   B = monitorLogical(o);
            const double X = std::min(box.x + box.w, B.x + B.w) - std::max(box.x, B.x), Y = std::min(box.y + box.h, B.y + B.h) - std::max(box.y, B.y);
            if (X > 0.0 && Y > 0.0 && (B.x >= OWN.x + OWN.w || B.x + B.w <= OWN.x || B.y >= OWN.y + OWN.h || B.y + B.h <= OWN.y))
                most = std::max(most, std::min(X, Y));
        }
        return most;
    }

    void stepDrag(SDrag& d, const CBox& geo, double dt) {
        const Vector2D FROM = d.pos, TO = geo.pos();
        const int      N = std::max(1, sc<int>(std::ceil(dt / 0.004)));
        const double   H = dt / N;
        const Vector2D V = (TO - FROM) / dt;
        const double   DIAG = std::max(1.0, std::hypot(geo.w, geo.h));

        for (int q = 1; q <= N; ++q) {
            const Vector2D P = FROM + (TO - FROM) * (sc<double>(q) / N);
            d.speed          = d.speed + (V - d.speed) * std::min(1.0, H * 28.0);

            const auto SWING = [&](double& x, double& v, double speed) {
                v += ((clampAbs(speed / 2600.0, 1.0) - x) * 13.5 * 13.5 - 2.0 * 0.3 * 13.5 * v) * H;
                x += v * H;
            };
            SWING(d.tilt.x, d.tiltV.x, d.speed.x);
            SWING(d.tilt.y, d.tiltV.y, d.speed.y);

            for (int k = 0; k < 16; ++k) {
                auto&        g  = d.grid[k];
                const double U = (k % 4) / 3.0, W = (k / 4) / 3.0;
                const double FAR = std::hypot((U - d.grab.x) * geo.w, (W - d.grab.y) * geo.h) / DIAG;
                const double OM = 27.0 - 15.0 * FAR, Z = 0.36;
                g[2] += ((P.x + U * geo.w - g[0]) * OM * OM - 2.0 * Z * OM * g[2]) * H;
                g[3] += ((P.y + W * geo.h - g[1]) * OM * OM - 2.0 * Z * OM * g[3]) * H;
                g[0] += g[2] * H;
                g[1] += g[3] * H;
            }
        }
        d.pos = TO;
    }

    bool dragCalm(const SDrag& d, const CBox& geo) {
        if (d.speed.size() > 4.0)
            return false;
        if (d.style != 2)
            return d.tilt.size() < 0.002 && d.tiltV.size() < 0.02;
        for (int k = 0; k < 16; ++k) {
            const auto& g = d.grid[k];
            if (std::hypot(g[0] - (geo.x + (k % 4) / 3.0 * geo.w), g[1] - (geo.y + (k / 4) / 3.0 * geo.h)) > 0.4 || std::hypot(g[2], g[3]) > 6.0)
                return false;
        }
        return true;
    }

    void tickDrags(const PHLMONITOR& m, Clock::time_point now) {
        PHLWINDOW held;
        if (g_cfg.dragStyle != 0 && dragging() && g_layoutManager->dragController()->mode() == MBIND_MOVE) {
            const auto T = g_layoutManager->dragController()->target();
            held         = T ? T->window() : nullptr;
        }

        if (held && held->mapped() && held->m_monitor.lock() == m && animatable(held) && !animFor(held, true) && !busyElsewhere(held)) {
            auto d = dragFor(held);
            if (d && d->style != g_cfg.dragStyle) {
                endDrag(*d);
                d = nullptr;
            }
            const CBox GEO = windowGeoLogical(held);
            if (!d && !(held->isFloating() || g_layoutManager->dragController()->dragThresholdReached()))
                held = nullptr;
            else {
                const bool FRESH = !d;
                if (FRESH) {
                    if (const auto MV = moveFor(held))
                        endMove(*MV);
                    d         = makeShared<SDrag>();
                    d->window = held;
                    d->style  = g_cfg.dragStyle;
                    d->pos    = GEO.pos();
                    d->last   = now;
                    for (int k = 0; k < 16; ++k)
                        d->grid[k] = {GEO.x + (k % 4) / 3.0 * GEO.w, GEO.y + (k / 4) / 3.0 * GEO.h, 0.0, 0.0};
                    d->transformer = attach<CDragTransformer>(held, d, held);
                    g_drags.push_back(d);
                }
                if (FRESH || !d->held) {
                    const auto MOUSE = Pointer::mgr()->position();
                    d->grab          = {clamp01((MOUSE.x - GEO.x) / std::max(1.0, GEO.w)), clamp01((MOUSE.y - GEO.y) / std::max(1.0, GEO.h))};
                }
                d->monitor = m;
                d->held    = true;
            }
        }

        for (auto const& d : g_drags) {
            if (d->done)
                continue;
            const auto W = d->window.lock();
            if (!W || !W->mapped()) {
                if (W)
                    endDrag(*d);
                d->done = true;
                continue;
            }
            if (d->monitor.lock() != m)
                continue;
            if (d->held && W != held)
                d->held = false;
            if (!d->held && (W->m_monitor.lock() != m || moveFor(W) || animFor(W, true) || busyElsewhere(W))) {
                endDrag(*d);
                continue;
            }

            const CBox   GEO = windowGeoLogical(W);
            const double GAP = std::chrono::duration<double>(now - d->last).count();
            if (GAP < 0.0005)
                continue;
            d->last = now;
            if (d->calm && GAP > 0.05) {
                for (int k = 0; k < 16; ++k)
                    d->grid[k] = {d->pos.x + (k % 4) / 3.0 * GEO.w, d->pos.y + (k / 4) / 3.0 * GEO.h, 0.0, 0.0};
                d->speed = {};
            }
            stepDrag(*d, GEO, d->calm && GAP > 0.05 ? 1.0 / 60.0 : std::min(GAP, 0.05));
            d->amount = 1.0 - smooth01(overhang(GEO, m) / 60.0);

            const bool CALM = dragCalm(*d, GEO);
            const bool WAS  = d->calm;
            d->calm         = CALM;
            if (CALM && !d->held) {
                endDrag(*d);
                continue;
            }
            if (CALM && WAS)
                continue;
            const CBox DMG = windowFullLogical(W).expand(40.0 + 0.3 * std::max(GEO.w, GEO.h));
            if (!d->lastDamage.empty())
                g_pHyprRenderer->damageBox(d->lastDamage);
            g_pHyprRenderer->damageBox(DMG);
            d->lastDamage = DMG;
        }
        std::erase_if(g_drags, [](const SP<SDrag>& d) { return d->done; });
    }

    struct SFlight {
        PHLWINDOWREF                window;
        PHLMONITORREF               monitor;
        SP<Render::IFramebuffer>    snapshot;
        CBox                        srcPx;
        CBox                        geo;
        CBox                        full;
        CBox                        fromGeo;
        CBox                        toGeo;
        bool                        toTile = true;
        Clock::time_point           start;
        float                       delayMs = 0.F;
        float                       durMs   = 560.F;
        double                      e       = 0.0;
        bool                        flying  = true;
        Render::IWindowTransformer* hider   = nullptr;
        CBox                        lastDamage;
        bool                        done = false;
    };
    std::vector<SP<SFlight>> g_flights;

    CBox flightRect(const SFlight& f) {
        CBox geoNow = lerpBox(f.fromGeo, f.toGeo, f.e);
        if (f.toTile) {
            const auto MON = f.monitor.lock();
            if (MON)
                geoNow.y -= MON->m_size.y * 0.04 * std::sin(M_PI * f.e);
        }
        return mapFull(f.geo, f.full, geoNow);
    }

    class CFlightElement : public IPassElement {
      public:
        explicit CFlightElement(WP<SFlight> f) : m_f(f) {}
        virtual ~CFlightElement() = default;

        virtual std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override {
            SCtxScope  scope(ctx);
            const auto F   = m_f.lock();
            const auto MON = ctx.m_data.pMonitor.lock();
            if (F && F->flying && !F->done && F->snapshot && MON && F->monitor == MON)
                drawSub(F->snapshot->getTexture(), F->srcPx, toMonitorPixels(flightRect(*F), MON), 1.F, true, MON);
            return {};
        }
        virtual bool needsLiveBlur(Render::CRenderContext& ctx) override {
            return false;
        }
        virtual bool needsPrecomputeBlur(Render::CRenderContext& ctx) override {
            return false;
        }
        virtual const char* passName() override {
            return "CGenieFlightElement";
        }
        virtual ePassElementType type() override {
            return EK_CUSTOM;
        }
        virtual bool disableSimplification(Render::CRenderContext& ctx) override {
            return true;
        }

      private:
        WP<SFlight> m_f;
    };

    SP<SFlight> flightFor(const PHLWINDOW& w) {
        for (auto const& f : g_flights) {
            if (!f->done && f->window.lock() == w)
                return f;
        }
        return nullptr;
    }

    void endFlight(SFlight& f) {
        removeTransformer(f.window, f.hider);
        if (!f.lastDamage.empty())
            g_pHyprRenderer->damageBox(f.lastDamage);
        if (const auto W = f.window.lock())
            g_pHyprRenderer->damageWindow(W);
        f.snapshot.reset();
        f.done = true;
    }

    void cancelGenieOn(const PHLWINDOW& w) {
        for (auto const& a : g_anims) {
            if (!a->done && a->opening && a->window.lock() == w) {
                detachTransformer(*a);
                a->done = true;
            }
        }
    }

    std::string startFlight(const PHLWINDOW& w, const CBox& tile, float delayMs, bool toTile) {
        if (!w || !w->mapped() || !w->m_workspace)
            return "no such window";

        cancelGenieOn(w);
        const auto OLD = flightFor(w);
        if (OLD)
            removeTransformer(OLD->window, OLD->hider);

        if (!toTile) {
            w->m_workspace->m_renderOffset->warp();
            w->m_workspace->m_alpha->warp();
            warpWindow(w);
        }

        const auto MON = w->m_monitor.lock();
        if (!MON)
            return "no monitor";

        auto snapshot = g_pHyprRenderer->makeSnapshotFB(w);
        if ((!snapshot || !snapshot->getTexture()) && OLD)
            snapshot = OLD->snapshot;
        if (OLD)
            OLD->done = true;
        if (!snapshot || !snapshot->getTexture())
            return "not visible";

        auto f      = makeShared<SFlight>();
        f->window   = w;
        f->monitor  = MON;
        f->snapshot = snapshot;
        f->srcPx    = OLD && OLD->snapshot == snapshot ? OLD->srcPx : windowPixelBox(w, MON);
        f->geo      = OLD && OLD->snapshot == snapshot ? OLD->geo : windowGeoLogical(w);
        f->full     = OLD && OLD->snapshot == snapshot ? OLD->full : windowFullLogical(w);
        f->toTile   = toTile;
        f->fromGeo  = toTile ? windowGeoLogical(w) : tile;
        f->toGeo    = toTile ? tile : windowGeoLogical(w);
        f->start    = Clock::now();
        f->delayMs  = delayMs;
        f->durMs    = toTile ? g_fly.flyMs : g_fly.backMs;

        f->hider = attach<CHideTransformer>(w);

        g_flights.push_back(f);
        g_pHyprRenderer->damageMonitor(MON);
        return "ok";
    }

    void releaseFlights() {
        for (auto const& f : g_flights) {
            if (!f->done)
                endFlight(*f);
        }
        g_flights.clear();
    }

    void tickFlights(const PHLMONITOR& m, Clock::time_point now) {
        for (auto const& f : g_flights) {
            if (f->done || !f->flying || f->monitor.lock() != m)
                continue;
            if (!f->window.lock()) {
                f->done = true;
                continue;
            }
            const double MS = std::chrono::duration<double, std::milli>(now - f->start).count() - f->delayMs;
            const double T  = clamp01(MS / std::max(1.F, f->durMs));
            f->e            = f->toTile ? DECEL(T) : STANDARD(T);

            const CBox NOW = flightRect(*f).expand(4);
            if (!f->lastDamage.empty())
                g_pHyprRenderer->damageBox(f->lastDamage);
            g_pHyprRenderer->damageBox(NOW);
            f->lastDamage = NOW;

            if (T >= 1.0) {
                if (f->toTile) {
                    f->flying = false;
                    g_pHyprRenderer->damageBox(f->lastDamage);
                } else
                    endFlight(*f);
            }
        }
        std::erase_if(g_flights, [](const SP<SFlight>& f) { return f->done; });
    }

    struct SRecede;

    class CRecedeTransformer : public CGenieBase {
      public:
        CRecedeTransformer(WP<SRecede> r, PHLWINDOWREF w) : CGenieBase(w), m_r(r) {}
        virtual ~CRecedeTransformer() = default;

        virtual bool live() const override;
        virtual void paint(SP<Render::ITexture> tex, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) override;

      private:
        WP<SRecede> m_r;
    };

    struct SRecede {
        PHLWINDOWREF                window;
        PHLMONITORREF               monitor;
        Render::IWindowTransformer* transformer = nullptr;
        Clock::time_point           start;
        double                      eFrom = 0.0, eTo = 1.0, e = 0.0;
        float                       durMs = 440.F;
        CBox                        lastDamage;
        bool                        settled = false;
        bool                        done    = false;
    };
    std::vector<SP<SRecede>> g_recedes;

    bool CRecedeTransformer::live() const {
        const auto R = m_r.lock();
        return R && !R->done && R->e > 0.0005;
    }

    void CRecedeTransformer::paint(SP<Render::ITexture> tex, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) {
        const auto     R   = m_r.lock();
        const CBox     SRC = windowPixelBox(w, m);
        const Vector2D C   = m->m_transformedSize / 2.0;
        const double   S   = lerp(1.0, g_fly.scale, R->e);
        const CBox     DST{C.x + (SRC.x - C.x) * S, C.y + (SRC.y - C.y) * S, SRC.w * S, SRC.h * S};
        drawSub(tex, SRC, DST, sc<float>(lerp(1.0, g_fly.alpha, R->e)), false, m);
    }

    SP<SRecede> recedeFor(const PHLWINDOW& w) {
        for (auto const& r : g_recedes) {
            if (!r->done && r->window.lock() == w)
                return r;
        }
        return nullptr;
    }

    void dropRecede(SRecede& r) {
        removeTransformer(r.window, r.transformer);
        if (!r.lastDamage.empty())
            g_pHyprRenderer->damageBox(r.lastDamage);
        r.done = true;
    }

    std::string recedeAll(bool in) {
        const auto NOW = Clock::now();
        int        n   = 0;
        if (in) {
            for (auto const& w : Desktop::windowState()->windows()) {
                if (!w->mapped() || !w->m_workspace || !w->m_workspace->visible() || w->isHidden())
                    continue;
                auto r = recedeFor(w);
                if (!r) {
                    r          = makeShared<SRecede>();
                    r->window  = w;
                    r->monitor = w->m_monitor;
                    r->transformer = attach<CRecedeTransformer>(w, r, w);
                    g_recedes.push_back(r);
                }
                r->eFrom   = r->e;
                r->eTo     = 1.0;
                r->start   = NOW;
                r->settled = false;
                r->durMs = g_fly.recedeMs;
                ++n;
            }
        } else {
            for (auto const& r : g_recedes) {
                if (r->done)
                    continue;
                r->eFrom   = r->e;
                r->eTo     = 0.0;
                r->start   = NOW;
                r->settled = false;
                r->durMs = g_fly.returnMs;
                ++n;
            }
        }
        for (auto const& m : State::monitorState()->monitors())
            g_pHyprRenderer->damageMonitor(m);
        return std::format("ok {}", n);
    }

    void tickRecedes(const PHLMONITOR& m, Clock::time_point now) {
        for (auto const& r : g_recedes) {
            if (r->done || r->monitor.lock() != m)
                continue;
            const auto W = r->window.lock();
            if (!W) {
                r->done = true;
                continue;
            }
            const double T  = clamp01(std::chrono::duration<double, std::milli>(now - r->start).count() / std::max(1.F, r->durMs));
            const double K  = r->eTo > r->eFrom ? DECEL(T) : STANDARD(T);
            r->e            = lerp(r->eFrom, r->eTo, K);
            if (T < 1.0 || !r->settled) {
                const CBox NOW = windowFullLogical(W).expand(4);
                if (!r->lastDamage.empty())
                    g_pHyprRenderer->damageBox(r->lastDamage);
                g_pHyprRenderer->damageBox(NOW);
                r->lastDamage = NOW;
            }
            r->settled = T >= 1.0;
            if (T >= 1.0 && r->eTo == 0.0)
                dropRecede(*r);
        }
        std::erase_if(g_recedes, [](const SP<SRecede>& r) { return r->done; });
    }

    void onWindowClose(PHLWINDOW w) {
        double resume = 1.0;
        if (const auto OPENING = animFor(w, true)) {
            resume = OPENING->start <= Clock::now() ? clamp01(OPENING->t) : 0.0;
            detachTransformer(*OPENING);
            OPENING->done = true;
        }
        if (const auto R = recedeFor(w))
            dropRecede(*R);
        if (const auto F = flightFor(w))
            endFlight(*F);
        if (const auto MV = moveFor(w))
            endMove(*MV);

        if (!g_cfg.close || !animatable(w))
            return;

        const auto ICON = iconForWindow(w);
        if (!ICON)
            return;

        const auto MONITOR = w->m_monitor.lock();
        if (!MONITOR || !iconOnMonitor(*ICON, MONITOR))
            return;

        const auto SNAPSHOT = g_pHyprRenderer->makeSnapshotFB(w);
        if (!SNAPSHOT || !SNAPSHOT->getTexture())
            return;

        w->m_ruleApplicator->noAnimOverride(Desktop::Types::COverridableVar<bool>(true, Desktop::Types::PRIORITY_SET_PROP));

        auto anim        = makeShared<SAnim>();
        anim->opening    = false;
        anim->monitor    = MONITOR;
        anim->icon       = *ICON;
        anim->source     = windowPixelBox(w, MONITOR);
        anim->geoPx      = windowGeoPx(w, MONITOR);
        anim->corner     = cornerOf(w, MONITOR);
        anim->snapshot   = SNAPSHOT;
        anim->start      = Clock::now() - std::chrono::duration_cast<Clock::duration>(std::chrono::duration<double, std::milli>(g_cfg.closeMs * (1.0 - resume)));
        anim->durationMs = g_cfg.closeMs;
        anim->c          = 1.0 - resume;
        anim->t          = 1.0 - resume;
        anim->style      = g_cfg.style;

        g_anims.push_back(anim);
        g_pHyprRenderer->damageMonitor(MONITOR);
    }


    bool inScene(const PHLWINDOW& w);

    bool busyElsewhere(const PHLWINDOW& w) {
        return flightFor(w) || recedeFor(w) || inScene(w);
    }

    struct SWsBar {
        CBox rect;
        int  count = 1;
    };
    std::vector<SWsBar>                          g_wsBars;
    std::unordered_map<void*, PHLWORKSPACEREF>   g_lastWs;

    std::optional<CBox> dotFor(const PHLMONITOR& m, int64_t id) {
        for (auto const& b : g_wsBars) {
            if (!iconOnMonitor(b.rect, m))
                continue;
            const int  N    = std::max(1, b.count);
            const bool HORZ = b.rect.w >= b.rect.h;
            if (id < 1 || id > N) {
                const auto C = b.rect.middle();
                return CBox{C.x - 6, C.y - 6, 12, 12};
            }
            const double SLOT = (HORZ ? b.rect.w : b.rect.h) / N;
            const double I    = sc<double>(id - 1);
            if (HORZ)
                return CBox{b.rect.x + SLOT * I + SLOT * 0.2, b.rect.y + b.rect.h * 0.25, SLOT * 0.6, b.rect.h * 0.5};
            return CBox{b.rect.x + b.rect.w * 0.25, b.rect.y + SLOT * I + SLOT * 0.2, b.rect.w * 0.5, SLOT * 0.6};
        }
        return std::nullopt;
    }

    bool wsWindow(const PHLWINDOW& w, const PHLWORKSPACE& ws) {
        return w->mapped() && !w->isHidden() && w->m_workspace == ws && !pinned(w) && !w->backend().traits().overrideRedirect && !w->backend().parent() &&
            !Fullscreen::controller()->isFullscreen(w) && !w->m_ruleApplicator->noAnim().valueOrDefault() && !dragFor(w);
    }

    enum eWsStyle : uint8_t {
        WS_DOT = 0,
        WS_GLIDE,
        WS_CAROUSEL,
        WS_RESHAPE,
        WS_CURTAIN,
    };

    struct SWsCfg {
        int        style = 0;
        bool       lean  = true;
        float      zoom  = 0.27F;
        bool       cards = true;
        CHyprColor card{0.12, 0.13, 0.12, 1.0};
        CHyprColor label{0.89, 0.89, 0.87, 1.0};
    } g_wsCfg;

    struct SWsTile {
        PHLWINDOWREF                window;
        SP<Render::IFramebuffer>    snapshot;
        CBox                        full, geo;
        SCorner                     corner;
        STrack                      pos;
        std::array<STrack, 4>       box;
        double                      born   = -1.0;
        double                      gone   = 0.0;
        double                      alpha0 = 1.0;
        double                      base0  = 0.0;
        bool                        fresh  = false;
        Render::IWindowTransformer* tr     = nullptr;
    };

    struct SWsPage {
        PHLWORKSPACEREF          ws;
        int64_t                  num  = 0;
        int                      slot = 0;
        bool                     live = false;
        CBox                     area;
        std::vector<SP<SWsTile>> tiles;
    };

    struct SWsScene {
        PHLMONITORREF                                    monitor;
        int                                              style = 1;
        Clock::time_point                                start;
        float                                            durMs = 500.F;
        double                                           t     = 0.0;
        double                                           last  = 0.0;
        std::vector<SP<SWsPage>>                         pages;
        SP<SWsPage>                                      active;
        std::vector<SP<SWsTile>>                         ghosts;
        std::vector<std::pair<PHLWORKSPACEREF, int64_t>> order;
        STrack                                           base, zoom;
        bool                                             done = false;
    };
    std::vector<SP<SWsScene>>                         g_scenes;
    std::unordered_map<int64_t, SP<Render::ITexture>> g_wsLabels;

    double                                            glideOmega(const SWsScene& sc) {
        return 9.8 / (0.8 * std::max(1.F, sc.durMs));
    }

    double curtainOmega(const SWsScene& sc) {
        return 9.8 / std::max(1.F, sc.durMs);
    }

    int curtainSide(const CBox& geo, const PHLMONITOR& m) {
        const double X = geo.middle().x / std::max(1.0, m->m_transformedSize.x);
        return X < 0.42 ? -1 : (X > 0.58 ? 1 : 0);
    }

    CBox tileBox(const SWsTile& tile, double t) {
        return CBox{tile.box[0].at(t).x, tile.box[1].at(t).x, std::max(2.0, tile.box[2].at(t).x), std::max(2.0, tile.box[3].at(t).x)};
    }

    double tileAlpha(const SWsScene& sc, const SWsTile& tile) {
        if (tile.born < 0.0)
            return 1.0;
        const double U = (sc.t - tile.born) / std::max(1.F, sc.durMs);
        return tile.fresh ? smooth01(U / 0.4) : smooth01(U / 0.3 - 0.35);
    }

    double tileBase(const SWsScene& sc, const SWsTile& tile) {
        if (tile.fresh || tile.born < 0.0)
            return 0.0;
        const double U = (sc.t - tile.born) / std::max(1.F, sc.durMs);
        return lerp(tile.base0, 1.0, smooth01(U / 0.1)) * (1.0 - smooth01((U - 0.42) / 0.2));
    }

    struct SCarousel {
        double   S = 1.0, cam = 0.0, span = 0.0, hump = 0.0;
        Vector2D C;
    };

    SCarousel carouselAt(const SWsScene& sc, const PHLMONITOR& m) {
        SCarousel c;
        c.hump = clamp01(sc.zoom.at(sc.t).x);
        c.S    = 1.0 - g_wsCfg.zoom * c.hump;
        c.span = m->m_transformedSize.x * 1.1;
        c.cam  = sc.base.at(sc.t).x * c.span;
        c.C    = m->m_transformedSize / 2.0;
        return c;
    }

    CBox carouselPlace(const SCarousel& c, const CBox& r, int slot) {
        return CBox{c.C.x + (r.x + slot * c.span - c.C.x - c.cam) * c.S, c.C.y + (r.y - c.C.y) * c.S, r.w * c.S, r.h * c.S};
    }

    void drawTile(SP<Render::ITexture> tex, const SWsScene& sc, const SWsPage* page, const SWsTile& tile, const CBox& full, const CBox& geo, const SCorner& corner, const PHLMONITOR& m,
                  double alpha) {
        const auto SIZE = m->m_transformedSize;
        SLook      look;
        look.geo    = geo;
        look.full   = full;
        look.size   = {geo.w, geo.h};
        look.corner = corner;
        look.alpha  = alpha;
        CBox flat   = geo;

        if (sc.style == WS_GLIDE && page) {
            const auto   P   = tile.pos.at(sc.t);
            const double REL = page->slot - P.x;
            if (std::abs(REL) >= 1.02)
                return;
            const double N  = g_wsCfg.lean ? clampAbs(P.v / (glideOmega(sc) * 0.42), 1.0) : 0.0;
            const double RY = -N * 9.0 * M_PI / 180.0, LIFT = std::abs(N) * 120.0 * m->m_scale, F = SIZE.x * 1.5;
            const double SHIFT = REL * (SIZE.x + 60.0 * m->m_scale);
            const auto   MID   = geo.middle();
            if (drawMesh(tex, look, 1, m, [&](double u, double v) {
                    const double X = geo.x + u * geo.w - MID.x, Y = geo.y + v * geo.h;
                    const double K = F / std::max(F * 0.2, F - X * std::sin(RY) + LIFT);
                    return SPoint{SIZE.x / 2.0 + (MID.x + SHIFT + X * std::cos(RY) - SIZE.x / 2.0) * K, SIZE.y / 2.0 + (Y - SIZE.y / 2.0) * K, 1.0 / K};
                }))
                return;
            flat.x += SHIFT;
        } else if (sc.style == WS_CAROUSEL && page) {
            flat = carouselPlace(carouselAt(sc, m), geo, page->slot);
            if (flat.x > SIZE.x || flat.x + flat.w < 0.0)
                return;
        } else if (sc.style == WS_CURTAIN && page) {
            const double REL = page->slot - tile.pos.at(sc.t).x;
            if (REL >= 1.0 || REL <= -1.05)
                return;
            if (REL > 0.0) {
                const double S = 1.0 - 0.14 * REL;
                flat           = CBox{SIZE.x / 2.0 + (geo.x - SIZE.x / 2.0) * S, SIZE.y / 2.0 + (geo.y - SIZE.y / 2.0) * S, geo.w * S, geo.h * S};
                look.dim       = 1.0 - 0.55 * REL;
                look.alpha *= clamp01((1.0 - REL) / 0.12);
            } else {
                const int    SIDE = curtainSide(geo, m);
                const double PAD  = 40.0 * m->m_scale;
                const double GO   = SIDE < 0 ? geo.x + geo.w + PAD : (SIDE > 0 ? SIZE.x - geo.x + PAD : geo.y + geo.h + PAD);
                flat.x -= SIDE * GO * REL;
                if (SIDE == 0)
                    flat.y += GO * REL;
            }
        } else if (sc.style == WS_RESHAPE) {
            flat      = tileBox(tile, sc.t);
            look.size = {flat.w, flat.h};
            look.crop = coverOf(flat, geo);
        }

        if (!drawMesh(tex, look, 1, m, [&](double u, double v) { return SPoint{flat.x + u * flat.w, flat.y + v * flat.h}; }))
            drawSub(tex, full, mapFull(geo, full, flat), static_cast<float>(look.alpha), false, m);
    }

    void drawSnapshot(const SWsScene& sc, const SWsPage* page, const SWsTile& tile, const PHLMONITOR& m, double alpha) {
        if (tile.snapshot && tile.snapshot->getTexture())
            drawTile(tile.snapshot->getTexture(), sc, page, tile, tile.full, tile.geo, tile.corner, m, alpha);
    }

    class CWsTransformer : public CGenieBase {
      public:
        CWsTransformer(WP<SWsScene> scene, WP<SWsPage> page, WP<SWsTile> tile, PHLWINDOWREF w) : CGenieBase(w), m_scene(scene), m_page(page), m_tile(tile) {}
        virtual ~CWsTransformer() = default;

        virtual bool live() const override {
            const auto SC = m_scene.lock();
            return SC && !SC->done && m_page.lock() && m_tile.lock();
        }

        virtual void paint(SP<Render::ITexture> tex, const PHLWINDOW& w, const PHLMONITOR& m, bool matte) override {
            const auto SC   = m_scene.lock();
            const auto PAGE = m_page.lock();
            const auto TILE = m_tile.lock();
            if (SC->monitor.lock() != m)
                return;
            drawTile(tex, *SC, PAGE.get(), *TILE, windowPixelBox(w, m), windowGeoPx(w, m), cornerOf(w, m), m, SC->style == WS_RESHAPE ? tileAlpha(*SC, *TILE) : 1.0);
        }

      private:
        WP<SWsScene> m_scene;
        WP<SWsPage>  m_page;
        WP<SWsTile>  m_tile;
    };

    SP<Render::ITexture> wsLabel(int64_t id, const PHLMONITOR& m) {
        auto& t = g_wsLabels[id];
        if (!t)
            t = g_pHyprRenderer->renderText(std::format("Workspace {}", id), g_wsCfg.label, sc<int>(std::round(15.0 * m->m_scale)), false, "Rubik", 0, 600);
        return t;
    }

    class CWsSceneElement : public IPassElement {
      public:
        CWsSceneElement(WP<SWsScene> scene, bool front) : m_scene(scene), m_front(front) {}
        virtual ~CWsSceneElement() = default;

        virtual std::vector<UP<IPassElement>> draw(Render::CRenderContext& ctx) override {
            SCtxScope  scope(ctx);
            const auto SC  = m_scene.lock();
            const auto MON = ctx.m_data.pMonitor.lock();
            if (!SC || SC->done || !MON || SC->monitor.lock() != MON)
                return {};
            if (SC->style == WS_RESHAPE) {
                if (!m_front)
                    drawGhosts(*SC, MON);
                return {};
            }
            if (SC->style == WS_CAROUSEL && !m_front) {
                drawCards(*SC, MON);
                return {};
            }

            std::vector<SWsPage*> list;
            for (auto const& p : SC->pages) {
                if (p->live)
                    continue;
                const bool BEHIND = SC->style == WS_CURTAIN && SC->active && p->slot > SC->active->slot;
                if (BEHIND != m_front)
                    list.push_back(p.get());
            }
            std::ranges::sort(list, [](const SWsPage* a, const SWsPage* b) { return a->slot > b->slot; });
            for (const auto* p : list) {
                for (auto const& t : p->tiles)
                    drawSnapshot(*SC, p, *t, MON, 1.0);
            }
            if (SC->style == WS_CAROUSEL)
                drawLabels(*SC, MON);
            return {};
        }

        virtual bool needsLiveBlur(Render::CRenderContext& ctx) override {
            return false;
        }
        virtual bool needsPrecomputeBlur(Render::CRenderContext& ctx) override {
            return false;
        }
        virtual const char* passName() override {
            return "CGenieWsSceneElement";
        }
        virtual ePassElementType type() override {
            return EK_CUSTOM;
        }
        virtual bool disableSimplification(Render::CRenderContext& ctx) override {
            return true;
        }

      private:
        WP<SWsScene> m_scene;
        bool         m_front = true;

        void         drawGhosts(const SWsScene& sc, const PHLMONITOR& mon) {
            SP<Render::ITexture> any;
            for (auto const& g : sc.ghosts) {
                if (g->snapshot && g->snapshot->getTexture())
                    any = g->snapshot->getTexture();
            }
            if (any && sc.active) {
                for (auto const& t : sc.active->tiles) {
                    const double A = tileBase(sc, *t);
                    if (A <= 0.001)
                        continue;
                    const CBox B = tileBox(*t, sc.t);
                    SLook      look;
                    look.geo = look.full = B;
                    look.size            = {B.w, B.h};
                    look.corner          = t->corner;
                    look.outside         = 0.0;
                    look.alpha           = A;
                    look.fill            = g_cfg.container;
                    look.fill.a          = 1.0;
                    drawMesh(any, look, 1, mon, [&](double u, double v) { return SPoint{B.x + u * B.w, B.y + v * B.h}; });
                }
            }
            for (auto const& g : sc.ghosts) {
                const double A = g->alpha0 * (1.0 - smooth01((sc.t - g->gone) / std::max(1.F, sc.durMs) / 0.24));
                if (A > 0.001)
                    drawSnapshot(sc, nullptr, *g, mon, A);
            }
        }

        void drawCards(const SWsScene& sc, const PHLMONITOR& mon) {
            const auto C = carouselAt(sc, mon);
            if (C.hump <= 0.001 || !g_wsCfg.cards)
                return;
            const CRegion FULL{0.0, 0.0, mon->m_transformedSize.x, mon->m_transformedSize.y};
            for (auto const& p : sc.pages) {
                const CBox CARD = carouselPlace(C, p->area.copy().expand(12.0 * mon->m_scale), p->slot);
                if (CARD.x > mon->m_transformedSize.x || CARD.x + CARD.w < 0.0)
                    continue;
                auto col = g_wsCfg.card;
                col.a    = 0.82 * C.hump;
                g_pHyprRenderer->draw(*g_ctx, CRectPassElement::SRectData{.box = CARD, .color = col, .round = ::sc<int>(std::round(34.0 * C.S * mon->m_scale)), .roundingPower = 2.F},
                                      FULL);
            }
        }

        void drawLabels(const SWsScene& sc, const PHLMONITOR& mon) {
            const auto   C = carouselAt(sc, mon);
            const double A = smooth01((C.hump - 0.5) / 0.4);
            if (A <= 0.001 || !g_wsCfg.cards)
                return;
            const CRegion FULL{0.0, 0.0, mon->m_transformedSize.x, mon->m_transformedSize.y};
            const double  K = mon->m_scale;
            for (auto const& p : sc.pages) {
                if (p->num < 1)
                    continue;
                const CBox CARD = carouselPlace(C, p->area.copy().expand(12.0 * K), p->slot);
                if (CARD.x > mon->m_transformedSize.x || CARD.x + CARD.w < 0.0)
                    continue;
                const auto TEX = wsLabel(p->num, mon);
                if (!TEX)
                    continue;
                const double PW = TEX->m_size.x + 40.0 * K, PH = TEX->m_size.y + 12.0 * K;
                const CBox   PILL{CARD.x + 24.0 * K, CARD.y - PH - 14.0 * K, PW, PH};
                if (PILL.y < 0 || PILL.x + PILL.w < 0 || PILL.x > mon->m_transformedSize.x)
                    continue;
                auto bg = g_cfg.container;
                bg.a    = A;
                g_pHyprRenderer->draw(*g_ctx, CRectPassElement::SRectData{.box = PILL, .color = bg, .round = ::sc<int>(PH / 2.0), .roundingPower = 2.F}, FULL);
                drawSub(TEX, CBox{0.0, 0.0, TEX->m_size.x, TEX->m_size.y}, CBox{PILL.x + 20.0 * K, PILL.y + 6.0 * K, TEX->m_size.x, TEX->m_size.y}, ::sc<float>(A), true, mon);
            }
        }
    };

    SP<SWsScene> sceneOn(const PHLMONITOR& m) {
        for (auto const& s : g_scenes) {
            if (!s->done && s->monitor.lock() == m)
                return s;
        }
        return nullptr;
    }

    bool inScene(const PHLWINDOW& w) {
        for (auto const& s : g_scenes) {
            if (s->done || !s->active)
                continue;
            for (auto const& t : s->active->tiles) {
                if (t->tr && t->window.lock() == w)
                    return true;
            }
        }
        return false;
    }

    void endScene(SWsScene& sc) {
        for (auto const& p : sc.pages) {
            for (auto const& t : p->tiles) {
                removeTransformer(t->window, t->tr);
                t->snapshot.reset();
            }
        }
        sc.ghosts.clear();
        sc.done = true;
        if (const auto M = sc.monitor.lock())
            g_pHyprRenderer->damageMonitor(M);
    }

    void cancelScene(const PHLMONITOR& m) {
        if (const auto S = sceneOn(m))
            endScene(*S);
        std::erase_if(g_scenes, [](const SP<SWsScene>& s) { return s->done; });
    }

    CBox unionBox(const std::vector<CBox>& boxes) {
        double X0 = boxes[0].x, Y0 = boxes[0].y, X1 = boxes[0].x + boxes[0].w, Y1 = boxes[0].y + boxes[0].h;
        for (auto const& b : boxes) {
            X0 = std::min(X0, b.x);
            Y0 = std::min(Y0, b.y);
            X1 = std::max(X1, b.x + b.w);
            Y1 = std::max(Y1, b.y + b.h);
        }
        return CBox{X0, Y0, X1 - X0, Y1 - Y0};
    }

    CBox remapBox(const CBox& b, const CBox& from, const CBox& to) {
        const double SX = to.w / std::max(1.0, from.w), SY = to.h / std::max(1.0, from.h);
        return CBox{to.x + (b.x - from.x) * SX, to.y + (b.y - from.y) * SY, b.w * SX, b.h * SY};
    }

    void measurePage(SWsPage& page, const PHLMONITOR& m) {
        std::vector<CBox> boxes;
        for (auto const& t : page.tiles)
            boxes.push_back(t->geo);
        page.area = boxes.empty() ? CBox{0.0, 0.0, m->m_transformedSize.x, m->m_transformedSize.y}.expand(-24.0 * m->m_scale) : unionBox(boxes);
    }

    void measureTile(SWsTile& tile, const PHLWINDOW& w, const PHLMONITOR& m) {
        tile.full   = windowPixelBox(w, m);
        tile.geo    = windowGeoPx(w, m);
        tile.corner = cornerOf(w, m);
    }

    bool freezeTile(SWsTile& tile, const PHLMONITOR& m) {
        const auto W = tile.window.lock();
        removeTransformer(tile.window, tile.tr);
        if (!W || !W->mapped())
            return false;
        measureTile(tile, W, m);
        tile.snapshot = g_pHyprRenderer->makeSnapshotFB(W);
        return tile.snapshot && tile.snapshot->getTexture();
    }

    std::vector<PHLWINDOW> windowsOn(const PHLWORKSPACE& ws) {
        std::vector<PHLWINDOW> out;
        for (auto const& w : Desktop::windowState()->windows()) {
            if (wsWindow(w, ws))
                out.push_back(w);
        }
        return out;
    }

    SP<SWsPage> freezePage(const PHLWORKSPACE& ws, const PHLMONITOR& m, int limit = 64) {
        auto page = makeShared<SWsPage>();
        page->ws  = ws;
        page->num = wsNum(ws);
        for (auto const& w : windowsOn(ws)) {
            if (::sc<int>(page->tiles.size()) >= limit)
                break;
            if (const auto MV = moveFor(w))
                endMove(*MV);
            auto tile    = makeShared<SWsTile>();
            tile->window = w;
            if (freezeTile(*tile, m))
                page->tiles.push_back(tile);
        }
        measurePage(*page, m);
        return page;
    }

    SP<SWsPage> freezeHidden(const PHLWORKSPACE& ws, const PHLMONITOR& m, int limit) {
        const auto  OFF   = ws->m_renderOffset->value();
        const float ALPHA = ws->m_alpha->value();
        const bool  FORCE = ws->m_forceRendering;
        ws->m_forceRendering = true;
        ws->m_renderOffset->setValueAndWarp(Vector2D{});
        ws->m_alpha->setValueAndWarp(1.F);
        const auto PAGE      = freezePage(ws, m, limit);
        ws->m_forceRendering = FORCE;
        ws->m_renderOffset->setValueAndWarp(OFF);
        ws->m_alpha->setValueAndWarp(ALPHA);
        return PAGE;
    }

    void wakePage(const SP<SWsScene>& sc, const SP<SWsPage>& page, const PHLWORKSPACE& ws, const PHLMONITOR& m, const STrack& lane) {
        std::vector<SP<SWsTile>> tiles;
        for (auto const& w : windowsOn(ws)) {
            if (animFor(w, true))
                continue;
            if (const auto MV = moveFor(w))
                endMove(*MV);
            SP<SWsTile> tile;
            for (auto const& t : page->tiles) {
                if (t->window.lock() == w)
                    tile = t;
            }
            if (!tile) {
                tile         = makeShared<SWsTile>();
                tile->window = w;
                tile->pos    = page->tiles.empty() ? lane : page->tiles.front()->pos;
            }
            tile->snapshot.reset();
            measureTile(*tile, w, m);
            tiles.push_back(tile);
        }
        page->tiles = std::move(tiles);
        page->live  = true;
        measurePage(*page, m);
        for (auto const& t : page->tiles) {
            const auto W = t->window.lock();
            t->tr        = attach<CWsTransformer>(W, sc, page, t, W);
        }
        sc->active = page;
    }

    std::vector<int> travelOrder(const SWsPage& page, int dir) {
        std::vector<int> idx(page.tiles.size());
        for (size_t i = 0; i < idx.size(); ++i)
            idx[i] = ::sc<int>(i);
        std::ranges::sort(idx, [&](int a, int b) {
            const auto &A = page.tiles[a]->geo, &B = page.tiles[b]->geo;
            if (std::abs(A.x - B.x) > 1.0)
                return dir * (A.x - B.x) < 0;
            return A.y < B.y;
        });
        std::vector<int> order(idx.size());
        for (size_t i = 0; i < idx.size(); ++i)
            order[idx[i]] = ::sc<int>(i);
        return order;
    }

    int orderSlot(SWsScene& sc, const PHLWORKSPACE& ws) {
        for (size_t i = 0; i < sc.order.size(); ++i) {
            if (sc.order[i].first.lock() == ws)
                return ::sc<int>(i);
        }
        size_t at = 0;
        while (at < sc.order.size() && sc.order[at].second < wsNum(ws))
            ++at;
        sc.order.insert(sc.order.begin() + ::sc<long>(at), {ws, wsNum(ws)});
        const int AT = ::sc<int>(at);
        for (auto const& p : sc.pages) {
            if (p->slot >= AT)
                ++p->slot;
        }
        if (sc.base.x0 >= AT)
            sc.base.x0 += 1.0;
        for (auto& k : sc.base.keys) {
            if (k.g >= AT)
                k.g += 1.0;
        }
        return AT;
    }

    void prunePages(SWsScene& sc, const SWsPage* a, const SWsPage* b, double goal) {
        std::erase_if(sc.pages, [&](const SP<SWsPage>& p) {
            if (p.get() == a || p.get() == b)
                return false;
            if (sc.style == WS_CAROUSEL) {
                const double CAM = sc.base.at(sc.t).x;
                return p->slot < std::min(CAM, goal) - 2.0 || p->slot > std::max(CAM, goal) + 2.0;
            }
            return std::ranges::all_of(p->tiles, [&](const SP<SWsTile>& t) {
                const double C = t->pos.at(sc.t).x;
                return std::abs(p->slot - C) > 1.05 && (p->slot - C) * (p->slot - goal) > 0.0;
            });
        });
    }

    void slidePages(SWsScene& sc, const SP<SWsPage>& from, const SP<SWsPage>& to, int dir, const PHLMONITOR& m) {
        const double DUR = std::max(1.F, sc.durMs);
        if (sc.style == WS_CAROUSEL) {
            const double Q = sc.t + (0.4 + 0.06 * std::min(3, std::abs(to->slot - from->slot))) * DUR;
            sc.zoom.to(sc.t, 1.0, 0.9995, 13.0 / DUR);
            sc.zoom.to(Q, 0.0, 0.9995, 13.0 / DUR);
            sc.base.to(sc.t + 0.05 * DUR, to->slot, 0.93, 8.2 / DUR);
            return;
        }

        const bool   GLIDE = sc.style == WS_GLIDE;
        const double OM = GLIDE ? glideOmega(sc) : curtainOmega(sc), Z = GLIDE ? 0.8 : 0.9;
        const int    NF = ::sc<int>(from->tiles.size()), NT = ::sc<int>(to->tiles.size());
        const double D = std::min(0.06, 0.2 / std::max(1, NF + NT - 1));
        for (auto const& p : sc.pages) {
            const auto ORDER = travelOrder(*p, dir);
            for (size_t i = 0; i < p->tiles.size(); ++i) {
                auto&  tile  = *p->tiles[i];
                double delay = 0.0;
                if (GLIDE)
                    delay = p == from ? ORDER[i] * D : (p == to ? (std::max(0, NF - 1) + ORDER[i]) * D : 0.0);
                else {
                    const double FAR = std::abs(tile.geo.middle().x - m->m_transformedSize.x / 2.0) / std::max(1.0, m->m_transformedSize.x / 2.0);
                    const double LAG = curtainSide(tile.geo, m) != 0 ? (1.0 - clamp01(FAR)) * 0.08 : 0.0;
                    delay            = dir > 0 ? LAG : 0.08 - LAG;
                }
                tile.pos.to(sc.t + delay * DUR, to->slot, Z, OM);
            }
        }
        sc.base.to(sc.t, to->slot, Z, OM);
    }

    void reshapePages(SWsScene& sc, const SP<SWsPage>& from, const SP<SWsPage>& to, const std::vector<double>& alphas) {
        const double Z = 0.86, OM = 9.5 / std::max(1.F, sc.durMs), T = sc.t;
        const auto   AIM = [&](SWsTile& t, const CBox& goal) {
            const std::array<double, 4> G{goal.x, goal.y, goal.w, goal.h};
            for (size_t i = 0; i < 4; ++i)
                t.box[i].to(T, G[i], Z, OM);
        };
        const auto START = [&](SWsTile& t, const CBox& at, const SWsTile* like) {
            const std::array<double, 4> G{at.x, at.y, at.w, at.h};
            for (size_t i = 0; i < 4; ++i)
                t.box[i].restart({G[i], like ? like->box[i].at(T).v : 0.0});
        };

        double            base = 0.0;
        std::vector<CBox> was;
        for (size_t i = 0; i < from->tiles.size(); ++i) {
            auto& t = *from->tiles[i];
            base    = std::max(base, tileBase(sc, t));
            if (t.born < 0.0)
                START(t, t.geo, nullptr);
            was.push_back(tileBox(t, T));
            t.gone   = T;
            t.alpha0 = i < alphas.size() ? alphas[i] : 1.0;
        }

        const size_t NO = from->tiles.size(), NN = to->tiles.size();
        for (auto const& t : to->tiles) {
            t->born  = T;
            t->base0 = base;
            t->fresh = NO == 0;
        }
        if (NO == 0) {
            for (auto const& t : to->tiles) {
                START(*t, scaledAbout(t->geo, 0.86), nullptr);
                AIM(*t, t->geo);
            }
        } else if (NN == 0) {
            for (size_t i = 0; i < NO; ++i)
                AIM(*from->tiles[i], scaledAbout(was[i], 0.86));
        } else {
            const bool        SPLIT = NN >= NO;
            std::vector<CBox> many, few;
            for (auto const& t : to->tiles)
                (SPLIT ? many : few).push_back(t->geo);
            (SPLIT ? few : many) = was;

            const auto DIST = [](const CBox& a, const CBox& b) { return std::hypot(a.middle().x - b.middle().x, a.middle().y - b.middle().y); };
            std::vector<std::vector<size_t>> groups(few.size());
            std::vector<bool>                taken(many.size(), false);
            std::vector<size_t>              bySize(few.size());
            for (size_t i = 0; i < bySize.size(); ++i)
                bySize[i] = i;
            std::ranges::sort(bySize, [&](size_t a, size_t b) { return few[a].w * few[a].h > few[b].w * few[b].h; });
            for (const size_t f : bySize) {
                size_t best = many.size();
                for (size_t i = 0; i < many.size(); ++i) {
                    if (!taken[i] && (best == many.size() || DIST(many[i], few[f]) < DIST(many[best], few[f])))
                        best = i;
                }
                if (best < many.size()) {
                    taken[best] = true;
                    groups[f].push_back(best);
                }
            }
            for (size_t i = 0; i < many.size(); ++i) {
                if (taken[i])
                    continue;
                size_t best = 0;
                for (size_t f = 1; f < few.size(); ++f) {
                    if (DIST(many[i], few[f]) < DIST(many[i], few[best]))
                        best = f;
                }
                groups[best].push_back(i);
            }

            for (size_t f = 0; f < few.size(); ++f) {
                if (groups[f].empty())
                    continue;
                std::vector<CBox> parts;
                for (const size_t i : groups[f])
                    parts.push_back(many[i]);
                const CBox U = unionBox(parts);
                if (SPLIT) {
                    auto& old = *from->tiles[f];
                    for (const size_t i : groups[f]) {
                        auto& t = *to->tiles[i];
                        START(t, remapBox(t.geo, U, few[f]), groups[f].size() == 1 ? &old : nullptr);
                        AIM(t, t.geo);
                    }
                    AIM(old, U);
                } else {
                    auto& t = *to->tiles[f];
                    START(t, U, groups[f].size() == 1 ? from->tiles[groups[f][0]].get() : nullptr);
                    AIM(t, t.geo);
                    for (const size_t i : groups[f])
                        AIM(*from->tiles[i], remapBox(was[i], U, few[f]));
                }
            }
        }
        for (auto const& t : from->tiles)
            sc.ghosts.push_back(t);
        std::erase_if(sc.ghosts, [&](const SP<SWsTile>& g) { return sc.t - g->gone > 0.3 * sc.durMs; });
        std::erase_if(sc.pages, [&](const SP<SWsPage>& p) { return p != to; });
    }

    void switchScene(const PHLMONITOR& MON, const PHLWORKSPACE& OLD, const PHLWORKSPACE& ws) {
        auto sc = sceneOn(MON);
        if (sc && (sc->style != g_wsCfg.style || !sc->active || sc->active->ws.lock() != OLD)) {
            cancelScene(MON);
            sc = nullptr;
        }
        const bool FRESH = !sc;
        const int  DIR   = wsNum(ws) >= wsNum(OLD) ? 1 : -1;
        SP<SWsPage> from, to;

        if (FRESH) {
            sc          = makeShared<SWsScene>();
            sc->monitor = MON;
            sc->style   = g_wsCfg.style;
            sc->start   = Clock::now();
            sc->durMs   = g_cfg.wsMs;
            from        = freezePage(OLD, MON);
            if (sc->style == WS_CAROUSEL) {
                for (auto const& w : Desktop::windowState()->windows()) {
                    const auto X = w->m_workspace;
                    if (w->mapped() && X && !isSpecial(X) && X->m_monitor.lock() == MON)
                        orderSlot(*sc, X);
                }
                orderSlot(*sc, ws);
                from->slot   = orderSlot(*sc, OLD);
                sc->base.x0  = from->slot;
            }
            sc->pages.push_back(from);
            g_scenes.push_back(sc);
        } else {
            sc->t = msSince(sc->start);
            from  = sc->active;
        }

        std::vector<double> alphas;
        if (!FRESH) {
            std::vector<SP<SWsTile>> kept;
            for (auto const& t : from->tiles) {
                const double A = sc->style == WS_RESHAPE ? tileAlpha(*sc, *t) : 1.0;
                if (!freezeTile(*t, MON))
                    continue;
                kept.push_back(t);
                alphas.push_back(A);
            }
            from->tiles = kept;
            from->live  = false;
            measurePage(*from, MON);
        }

        for (auto const& p : sc->pages) {
            if (p->ws.lock() == ws && p != from)
                to = p;
        }

        OLD->m_renderOffset->warp();
        OLD->m_alpha->warp();
        ws->m_renderOffset->warp();
        ws->m_alpha->warp();

        if (!to) {
            to       = makeShared<SWsPage>();
            to->ws   = ws;
            to->num  = wsNum(ws);
            to->slot = from->slot + DIR;
            if (sc->style == WS_CAROUSEL)
                to->slot = orderSlot(*sc, ws);
            else {
                while (std::ranges::any_of(sc->pages, [&](const SP<SWsPage>& p) { return p->slot == to->slot; }))
                    to->slot += DIR;
            }
            sc->pages.push_back(to);
        }

        STrack lane = sc->base;
        if (sc->style == WS_GLIDE) {
            for (auto const& t : from->tiles) {
                if (DIR * (t->pos.at(sc->t).x - lane.at(sc->t).x) < 0.0)
                    lane = t->pos;
            }
        }
        wakePage(sc, to, ws, MON, lane);
        sc->last = sc->t;

        if (sc->style == WS_RESHAPE)
            reshapePages(*sc, from, to, alphas);
        else {
            if (sc->style == WS_CAROUSEL) {
                const int LO = std::min(from->slot, to->slot) - 1, HI = std::max(from->slot, to->slot) + 1;
                int       budget = 20;
                for (int i = std::max(0, LO); i <= HI && i < ::sc<int>(sc->order.size()); ++i) {
                    if (std::ranges::any_of(sc->pages, [&](const SP<SWsPage>& p) { return p->slot == i; }))
                        continue;
                    const auto X = sc->order[i].first.lock();
                    if (!X || X == ws || X->m_monitor.lock() != MON)
                        continue;
                    const auto PAGE = freezeHidden(X, MON, budget);
                    budget -= ::sc<int>(PAGE->tiles.size());
                    PAGE->slot      = i;
                    sc->pages.push_back(PAGE);
                }
            }
            slidePages(*sc, from, to, DIR, MON);
            prunePages(*sc, from.get(), to.get(), to->slot);
        }
        g_pHyprRenderer->damageMonitor(MON);
    }

    bool sceneSettled(const SWsScene& sc, const PHLMONITOR& m) {
        if (sc.t < sc.last + sc.durMs)
            return false;
        if (sc.t > sc.last + sc.durMs * 1.7 || !sc.active)
            return true;
        const double SLIM = 0.1 / std::max(1.0, m->m_transformedSize.x);
        if (sc.style == WS_CAROUSEL)
            return std::abs(sc.base.at(sc.t).x - sc.base.goal()) < SLIM && sc.zoom.at(sc.t).x < 0.0003;
        if (sc.style == WS_RESHAPE)
            return std::ranges::all_of(sc.active->tiles, [&](const SP<SWsTile>& t) { return std::ranges::all_of(t->box, [&](const STrack& b) { return std::abs(b.at(sc.t).x - b.goal()) < 0.1; }); });
        return std::ranges::all_of(sc.active->tiles, [&](const SP<SWsTile>& t) { return std::abs(t->pos.at(sc.t).x - t->pos.goal()) < SLIM; });
    }

    void tickScenes(const PHLMONITOR& m, Clock::time_point now) {
        for (auto const& sc : g_scenes) {
            if (sc->done || sc->monitor.lock() != m)
                continue;
            sc->t = std::chrono::duration<double, std::milli>(now - sc->start).count();
            if (sc->active) {
                for (auto const& t : sc->active->tiles) {
                    const auto W = t->window.lock();
                    if (t->tr && (!W || !W->mapped()))
                        removeTransformer(t->window, t->tr);
                }
            }
            g_pHyprRenderer->damageMonitor(m);
            if (sceneSettled(*sc, m))
                endScene(*sc);
        }
        std::erase_if(g_scenes, [](const SP<SWsScene>& s) { return s->done; });
    }

    void onWorkspaceActive(PHLWORKSPACE ws) {
        if (!ws || isSpecial(ws))
            return;
        const auto MON = ws->m_monitor.lock();
        if (!MON)
            return;
        auto&      last = g_lastWs[MON.get()];
        const auto OLD  = last.lock();
        last            = ws;
        if (OLD == ws)
            return;
        if (!g_cfg.ws || !OLD || isSpecial(OLD) || OLD->m_monitor.lock() != MON) {
            cancelScene(MON);
            return;
        }

        if (g_wsCfg.style == WS_DOT)
            cancelScene(MON);
        for (auto const& a : g_anims) {
            if (a->ws && !a->done && a->monitor.lock() == MON) {
                detachTransformer(*a);
                a->snapshot.reset();
                a->done = true;
            }
        }

        if (g_wsCfg.style != WS_DOT) {
            switchScene(MON, OLD, ws);
            return;
        }

        const auto OLDDOT = dotFor(MON, wsNum(OLD)), NEWDOT = dotFor(MON, wsNum(ws));
        if (!OLDDOT || !NEWDOT)
            return;

        const auto NOW     = Clock::now();
        const auto STAGGER = std::chrono::duration<double, std::milli>(g_cfg.wsMs * 0.08);
        const auto DIST    = [](const CBox& b, const CBox& d) { return std::hypot(b.middle().x - d.middle().x, b.middle().y - d.middle().y); };

        std::vector<PHLWINDOW> olds, news;
        for (auto const& w : Desktop::windowState()->windows()) {
            if (wsWindow(w, OLD))
                olds.push_back(w);
            else if (wsWindow(w, ws))
                news.push_back(w);
        }
        std::ranges::sort(olds, [&](const PHLWINDOW& a, const PHLWINDOW& b) { return DIST(windowFullLogical(a), *OLDDOT) < DIST(windowFullLogical(b), *OLDDOT); });
        std::ranges::sort(news, [&](const PHLWINDOW& a, const PHLWINDOW& b) { return DIST(windowFullLogical(a), *NEWDOT) < DIST(windowFullLogical(b), *NEWDOT); });

        int i = 0;
        for (auto const& w : olds) {
            const auto SNAPSHOT = g_pHyprRenderer->makeSnapshotFB(w);
            if (!SNAPSHOT || !SNAPSHOT->getTexture())
                continue;
            auto anim        = makeShared<SAnim>();
            anim->opening    = false;
            anim->ws         = true;
            anim->monitor    = MON;
            anim->icon       = *OLDDOT;
            anim->source     = windowPixelBox(w, MON);
            anim->geoPx      = windowGeoPx(w, MON);
            anim->corner     = cornerOf(w, MON);
            anim->snapshot   = SNAPSHOT;
            anim->start      = NOW + std::chrono::duration_cast<Clock::duration>(STAGGER * i++);
            anim->durationMs = g_cfg.wsMs;
            anim->c          = 0.0;
            anim->style      = g_cfg.style;
            g_anims.push_back(anim);
        }

        OLD->m_renderOffset->warp();
        OLD->m_alpha->warp();
        ws->m_renderOffset->warp();
        ws->m_alpha->warp();

        const auto ENTER = std::chrono::duration<double, std::milli>(olds.empty() ? 0.0 : g_cfg.wsMs * 0.35);
        i                = 0;
        for (auto const& w : news) {
            if (animFor(w, true))
                continue;
            const auto A = startOpen(w, *NEWDOT, MON, 0);
            A->ws         = true;
            A->start      = NOW + std::chrono::duration_cast<Clock::duration>(ENTER + STAGGER * i++);
            A->durationMs = g_cfg.wsMs;
        }
        g_pHyprRenderer->damageMonitor(MON);
    }

    void reapOrphans() {
        for (auto const& a : g_anims) {
            if (!a->done && !a->monitor.lock()) {
                detachTransformer(*a);
                a->snapshot.reset();
                a->done = true;
            }
        }
        for (auto const& mv : g_moves) {
            if (!mv->done && !mv->monitor.lock())
                endMove(*mv);
        }
        for (auto const& f : g_flights) {
            if (!f->done && !f->monitor.lock())
                endFlight(*f);
        }
        for (auto const& r : g_recedes) {
            if (!r->done && !r->monitor.lock())
                dropRecede(*r);
        }
        for (auto const& sc : g_scenes) {
            if (!sc->done && !sc->monitor.lock())
                endScene(*sc);
        }
        for (auto const& d : g_drags) {
            if (!d->done && !d->monitor.lock())
                endDrag(*d);
        }
    }

    void onFrame(PHLMONITOR m) {
        scanMoves(m);
        tickDrags(m, Clock::now());
        if (g_anims.empty() && g_flights.empty() && g_recedes.empty() && g_moves.empty() && g_scenes.empty())
            return;

        reapOrphans();

        const auto NOW = Clock::now();
        tickScenes(m, NOW);
        tickMoves(m, NOW);
        tickFlights(m, NOW);
        tickRecedes(m, NOW);
        for (auto const& a : g_anims) {
            if (a->done || a->monitor.lock() != m)
                continue;

            const auto WINDOW = a->window.lock();
            if (a->opening && !WINDOW) {
                a->done = true;
                continue;
            }

            if (a->opening && NOW < a->warpUntil)
                warpWindow(WINDOW);

            const double T = clamp01(std::chrono::duration<double, std::milli>(NOW - a->start).count() / std::max(1.F, a->durationMs));
            a->c           = a->opening ? 1.0 - T : T;
            a->t           = T;

            damageAnim(*a, m);

            if (T >= 1.0) {
                if (!a->opening && a->hider && WINDOW)
                    warpWindow(WINDOW);
                detachTransformer(*a);
                a->snapshot.reset();
                a->done = true;
                if (!a->lastDamage.empty())
                    g_pHyprRenderer->damageBox(a->lastDamage);
            }
        }

        std::erase_if(g_anims, [](const SP<SAnim>& a) { return a->done; });
    }

    void onRenderStage(const Event::SRenderStageEvent& ev) {
        const auto  MONITOR = ev.monitor;
        const auto  stage   = ev.stage;
        if (!MONITOR)
            return;
        if (stage == RENDER_LAST_MOMENT && !g_fbs.empty() && g_anims.empty() && g_flights.empty() && g_recedes.empty() && g_moves.empty() && g_scenes.empty() && g_drags.empty())
            g_fbs.clear();
        if (!ev.context)
            return;
        auto& ctx = ev.context->get();

        if (stage == RENDER_LAST_MOMENT) {
            for (auto const& f : g_flights) {
                if (f->flying && !f->done && f->monitor.lock() == MONITOR)
                    Render::IHyprRenderer::addPassElement(ctx, makeUnique<CFlightElement>(f));
            }
            return;
        }

        if (stage == RENDER_PRE_WINDOWS) {
            for (auto const& sc : g_scenes) {
                if (!sc->done && sc->style != WS_GLIDE && sc->monitor.lock() == MONITOR)
                    Render::IHyprRenderer::addPassElement(ctx, makeUnique<CWsSceneElement>(sc, false));
            }
            return;
        }

        if (stage != RENDER_POST_WINDOWS)
            return;

        for (auto const& sc : g_scenes) {
            if (!sc->done && sc->style != WS_RESHAPE && sc->monitor.lock() == MONITOR)
                Render::IHyprRenderer::addPassElement(ctx, makeUnique<CWsSceneElement>(sc, true));
        }

        for (auto const& a : g_anims) {
            if (!a->opening && !a->done && a->monitor.lock() == MONITOR)
                Render::IHyprRenderer::addPassElement(ctx, makeUnique<CGenieCloseElement>(a));
        }
    }

    std::vector<std::string> splitWords(const std::string& s) {
        std::istringstream       in(s);
        std::vector<std::string> out;
        std::string              w;
        while (in >> w)
            out.push_back(w);
        return out;
    }

    std::optional<std::pair<CBox, std::vector<std::string>>> parseRectKeys(const std::vector<std::string>& a, size_t from) {
        if (a.size() < from + 5)
            return std::nullopt;
        try {
            CBox                     r{std::stod(a[from]), std::stod(a[from + 1]), std::stod(a[from + 2]), std::stod(a[from + 3])};
            std::vector<std::string> keys;
            for (size_t i = from + 4; i < a.size(); ++i)
                keys.push_back(lower(a[i]));
            if (r.w <= 0 || r.h <= 0)
                return std::nullopt;
            return std::make_pair(r, keys);
        } catch (...) { return std::nullopt; }
    }

    constexpr std::array<const char*, 5> WS_NAMES{"dot", "glide", "carousel", "reshape", "curtain"};
    constexpr std::array<const char*, 4> MOVE_NAMES{"slinky", "shape", "elastic", "around"};
    constexpr std::array<const char*, 3> DRAG_NAMES{"none", "sway", "jelly"};

    template <size_t N>
    int indexOf(const std::array<const char*, N>& names, const std::string& s) {
        for (size_t i = 0; i < N; ++i) {
            if (s == names[i])
                return sc<int>(i);
        }
        return 0;
    }

    std::string status() {
        std::ostringstream o;
        o << "open " << g_cfg.open << " (" << g_cfg.openMs << " ms), close " << g_cfg.close << " (" << g_cfg.closeMs << " ms), minimize " << g_cfg.minimize << ", strips "
          << (g_cfg.strips > 0 ? std::to_string(g_cfg.strips) : std::string("auto")) << ", tiled " << g_cfg.tiled << ", workspace " << g_cfg.ws << " (" << g_cfg.wsMs
          << " ms), move " << g_cfg.move << " (" << g_cfg.moveMs << " ms), wsbars " << g_wsBars.size() << ", ws_style "
          << WS_NAMES[std::clamp(g_wsCfg.style, 0, 4)] << ", move_style " << MOVE_NAMES[std::clamp(g_cfg.moveStyle, 0, 3)] << ", drag_style "
          << DRAG_NAMES[std::clamp(g_cfg.dragStyle, 0, 2)] << "\n";
        if (!g_glError.empty())
            o << "shader error: " << g_glError << "\n";
        o << "armed " << g_arms.size() << ", running " << g_anims.size() << ", icons " << g_icons.size() << "\n";
        for (auto const& b : g_wsBars)
            o << "  wsbar " << b.rect.x << "," << b.rect.y << " " << b.rect.w << "x" << b.rect.h << " n=" << b.count << "\n";
        for (auto const& ic : g_icons) {
            o << "  " << ic.rect.x << "," << ic.rect.y << " " << ic.rect.w << "x" << ic.rect.h << " ";
            for (auto const& k : ic.keys)
                o << k << " ";
            o << "\n";
        }
        return o.str();
    }

    std::string onCommand(const std::string& request) {
        const auto A = splitWords(request);
        if (A.size() < 2 || A[0] != "genie")
            return "usage: genie launch|icon|icons|set|status ...";

        const auto& SUB = A[1];
        if (SUB == "status")
            return status();

        if (SUB == "launch" || SUB == "from") {
            const auto P = parseRectKeys(A, 2);
            if (!P)
                return "usage: genie " + SUB + " X Y W H KEY...";
            g_arms.push_back({P->second, P->first, Clock::now(), SUB == "launch"});
            return "ok";
        }

        if (SUB == "minimize") {
            const auto W = A.size() >= 3 ? windowByAddress(A[2]) : Desktop::focusState()->window();
            return minimizeWindow(W);
        }

        if (SUB == "flyto" || SUB == "flyfrom") {
            if (A.size() < 7)
                return "usage: genie " + SUB + " ADDRESS X Y W H [DELAY_MS]";
            try {
                const CBox  R{std::stod(A[3]), std::stod(A[4]), std::stod(A[5]), std::stod(A[6])};
                const float D = A.size() >= 8 ? std::stof(A[7]) : 0.F;
                return startFlight(windowByAddress(A[2]), R, D, SUB == "flyto");
            } catch (...) { return "bad number"; }
        }

        if (SUB == "release") {
            releaseFlights();
            return "ok";
        }

        if (SUB == "recede")
            return recedeAll(true);

        if (SUB == "unrecede")
            return recedeAll(false);

        if (SUB == "restoreall")
            return restoreAll();

        if (SUB == "restore") {
            if (A.size() < 3)
                return "usage: genie restore ADDRESS";
            return restoreWindow(windowByAddress(A[2]));
        }

        if (SUB == "icon") {
            const auto P = parseRectKeys(A, 2);
            if (!P)
                return "usage: genie icon X Y W H KEY...";
            const auto MON = monitorAt(P->first);
            std::erase_if(g_icons, [&](const SIcon& i) { return !i.keys.empty() && i.keys.front() == P->second.front() && monitorAt(i.rect) == MON; });
            g_icons.push_back({P->second, P->first});
            return "ok";
        }

        if (SUB == "wsbars" && A.size() >= 3 && A[2] == "clear") {
            g_wsBars.clear();
            return "ok";
        }

        if (SUB == "wsbar" && A.size() >= 7) {
            try {
                g_wsBars.push_back({CBox{std::stod(A[2]), std::stod(A[3]), std::stod(A[4]), std::stod(A[5])}, std::max(1, std::stoi(A[6]))});
                return "ok";
            } catch (...) { return "bad wsbar"; }
        }

        if (SUB == "icons" && A.size() >= 3 && A[2] == "clear") {
            g_icons.clear();
            return "ok";
        }

        if (SUB == "set" && A.size() >= 4 && A[2] == "style") {
            g_cfg.style = A[3] == "shape" ? 1 : (A[3] == "handoff" ? 2 : (A[3] == "beam" ? 3 : 0));
            return "ok";
        }

        if (SUB == "set" && A.size() >= 4 && A[2] == "ws_style") {
            g_wsCfg.style = indexOf(WS_NAMES, A[3]);
            return "ok";
        }

        if (SUB == "set" && A.size() >= 4 && A[2] == "move_style") {
            g_cfg.moveStyle = indexOf(MOVE_NAMES, A[3]);
            return "ok";
        }

        if (SUB == "set" && A.size() >= 4 && A[2] == "drag_style") {
            g_cfg.dragStyle = indexOf(DRAG_NAMES, A[3]);
            return "ok";
        }

        if (SUB == "set" && A.size() >= 4 && (A[2] == "card" || A[2] == "label")) {
            try {
                const auto V   = std::stoul(A[3], nullptr, 16);
                const auto COL = CHyprColor(((V >> 16) & 0xFF) / 255.0, ((V >> 8) & 0xFF) / 255.0, (V & 0xFF) / 255.0, 1.0);
                if (A[2] == "card")
                    g_wsCfg.card = COL;
                else {
                    g_wsCfg.label = COL;
                    g_wsLabels.clear();
                }
                return "ok";
            } catch (...) { return "bad colour"; }
        }

        if (SUB == "set" && A.size() >= 4 && A[2] == "beam") {
            try {
                const auto V = std::stoul(A[3], nullptr, 16);
                g_cfg.beam   = CHyprColor(((V >> 16) & 0xFF) / 255.0, ((V >> 8) & 0xFF) / 255.0, (V & 0xFF) / 255.0, 1.0);
                return "ok";
            } catch (...) { return "bad colour"; }
        }

        if (SUB == "set" && A.size() >= 4 && A[2] == "accent") {
            try {
                const auto V = std::stoul(A[3], nullptr, 16);
                g_cfg.accent = CHyprColor(((V >> 16) & 0xFF) / 255.0, ((V >> 8) & 0xFF) / 255.0, (V & 0xFF) / 255.0, 1.0);
                return "ok";
            } catch (...) { return "bad colour"; }
        }

        if (SUB == "set" && A.size() >= 4 && A[2] == "container") {
            try {
                const auto V = std::stoul(A[3], nullptr, 16);
                g_cfg.container = CHyprColor(((V >> 16) & 0xFF) / 255.0, ((V >> 8) & 0xFF) / 255.0, (V & 0xFF) / 255.0, 1.0);
                return "ok";
            } catch (...) { return "bad colour"; }
        }

        if (SUB == "set" && A.size() >= 4) {
            try {
                const auto& K = A[2];
                const auto  V = std::stod(A[3]);
                if (K == "open")
                    g_cfg.open = V != 0;
                else if (K == "close")
                    g_cfg.close = V != 0;
                else if (K == "minimize")
                    g_cfg.minimize = V != 0;
                else if (K == "tiled")
                    g_cfg.tiled = V != 0;
                else if (K == "workspace")
                    g_cfg.ws = V != 0;
                else if (K == "move")
                    g_cfg.move = V != 0;
                else if (K == "ws_ms")
                    g_cfg.wsMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "move_ms")
                    g_cfg.moveMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "open_ms")
                    g_cfg.openMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "close_ms")
                    g_cfg.closeMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "fly_ms")
                    g_fly.flyMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "back_ms")
                    g_fly.backMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "recede_ms")
                    g_fly.recedeMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "return_ms")
                    g_fly.returnMs = std::clamp(sc<float>(V), 50.F, 5000.F);
                else if (K == "recede_scale")
                    g_fly.scale = std::clamp(sc<float>(V), 0.3F, 1.F);
                else if (K == "recede_alpha")
                    g_fly.alpha = std::clamp(sc<float>(V), 0.F, 1.F);
                else if (K == "glide_lean")
                    g_wsCfg.lean = V != 0;
                else if (K == "carousel_zoom")
                    g_wsCfg.zoom = std::clamp(sc<float>(V), 0.F, 0.6F);
                else if (K == "carousel_cards")
                    g_wsCfg.cards = V != 0;
                else if (K == "strips")
                    g_cfg.strips = std::clamp(sc<int>(V), 0, 600);
                else
                    return "unknown setting " + K;
                return "ok";
            } catch (...) { return "bad value"; }
        }

        return "usage: genie launch|from|minimize|restore|flyto|flyfrom|release|recede|unrecede|icon|icons clear|set KEY VALUE|status";
    }
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    const std::string HASH        = __hyprland_api_get_hash();
    const std::string CLIENT_HASH = __hyprland_api_get_client_hash();
    if (HASH != CLIENT_HASH) {
        HyprlandAPI::addNotification(PHANDLE, "Window motion was made for another Hyprland version. Build it again in Settings, Features, Window motion", CHyprColor{1.0, 0.3, 0.3, 1.0}, 6000);
        throw std::runtime_error("[window motion] made for another Hyprland version");
    }

    auto& ev = Event::bus()->m_events;
    g_listeners.push_back(ev.window.openLate.listen([](PHLWINDOW w) { onWindowOpen(w); }));
    g_listeners.push_back(ev.window.close.listen([](PHLWINDOW w) { onWindowClose(w); }));
    g_listeners.push_back(ev.render.preChecks.listen([](PHLMONITOR m) { onFrame(m); }));
    g_listeners.push_back(ev.render.stage.listen([](const Event::SRenderStageEvent& s) { onRenderStage(s); }));
    g_listeners.push_back(ev.workspace.active.listen([](PHLWORKSPACE ws) { onWorkspaceActive(ws); }));
    for (auto const& m : State::monitorState()->monitors()) {
        if (m && m->m_activeWorkspace)
            g_lastWs[m.get()] = m->m_activeWorkspace;
    }

    g_command = HyprlandAPI::registerHyprCtlCommand(PHANDLE,
                                                    IPC::Socket1::SCommand{
                                                        .name    = "genie",
                                                        .match   = IPC::Socket1::COMMAND_MATCH_PREFIX,
                                                        .handler = [](const IPC::Socket1::SRequest& r) { return IPC::Socket1::SResponse{onCommand(r.command)}; },
                                                    });

    return {"Window motion", "Windows open from and close into their dock icon", "Nebula", "0.1"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    for (auto const& mv : g_moves)
        endMove(*mv);
    g_moves.clear();
    g_goals.clear();
    for (auto const& sc : g_scenes)
        endScene(*sc);
    g_scenes.clear();
    for (auto const& d : g_drags)
        endDrag(*d);
    g_drags.clear();
    g_wsLabels.clear();
    for (auto const& a : g_anims)
        detachTransformer(*a);
    g_anims.clear();
    releaseFlights();
    for (auto const& r : g_recedes)
        removeTransformer(r->window, r->transformer);
    g_recedes.clear();
    g_fbs.clear();
    if (Render::GL::g_pHyprOpenGL) {
        Render::GL::g_pHyprOpenGL->makeEGLCurrent();
        destroyProg(g_genieProg);
        destroyProg(g_genie2Prog);
        destroyProg(g_shapeProg);
        destroyProg(g_beamProg);
        destroyProg(g_meshProg);
        if (g_meshVbo)
            glDeleteBuffers(1, &g_meshVbo);
        if (g_meshVao)
            glDeleteVertexArrays(1, &g_meshVao);
        g_meshVbo = g_meshVao = 0;
    }
    g_listeners.clear();
    if (g_command)
        HyprlandAPI::unregisterHyprCtlCommand(PHANDLE, g_command);
    g_command.reset();
    g_icons.clear();
    g_arms.clear();
    g_origins.clear();
}
