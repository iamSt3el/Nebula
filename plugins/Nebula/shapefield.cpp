#include "shapefield.h"

#include "shapes.h"

#include <QHash>
#include <QPainterPath>
#include <QQuickWindow>
#include <QRunnable>
#include <QSGTexture>
#include <QSGTextureProvider>
#include <QTransform>

#include <algorithm>
#include <cmath>
#include <memory>
#include <vector>

namespace {

constexpr int kCells = 128;
constexpr float kSpan = 3.2f;
constexpr float kRange = 4.f;

struct Baked {
    QImage image;
    qreal crest = -1;
    qreal foot = 1;
    qreal core = 1;
};

struct Edge {
    float x, y, ex, ey, inv, nextY;
};

QPainterPath outline(const QString &name, qreal angle)
{
    QPainterPath path;
    const auto morph = mshape::morph(name, name);
    if (!morph)
        return path;
    const std::vector<mshape::Cubic> cubics = morph->asCubics(1);
    if (cubics.empty())
        return path;
    path.moveTo(cubics.front().a0x(), cubics.front().a0y());
    for (const mshape::Cubic &c : cubics)
        path.cubicTo(c.c0x(), c.c0y(), c.c1x(), c.c1y(), c.a1x(), c.a1y());
    path.closeSubpath();
    QTransform t;
    t.scale(2, 2);
    t.translate(-0.5, -0.5);
    path = t.map(path);
    if (std::fmod(angle, 360.0) == 0)
        return path;
    QTransform r;
    r.rotate(angle);
    const QRectF before = path.boundingRect();
    const QRectF turned = r.map(path).boundingRect();
    const qreal fit = std::min({ 1.0, std::max(before.width(), 2.0) / turned.width(), std::max(before.height(), 2.0) / turned.height() });
    QTransform s;
    s.scale(fit, fit);
    s.rotate(angle);
    return s.map(path);
}

Baked bakeField(const QString &name, qreal angle)
{
    Baked out;
    const QPainterPath path = outline(name, angle);
    if (path.isEmpty())
        return out;
    out.crest = path.boundingRect().top();
    out.foot = path.boundingRect().bottom();

    QTransform fine;
    fine.scale(64, 64);
    std::vector<Edge> edges;
    for (const QPolygonF &poly : path.toSubpathPolygons(fine)) {
        for (qsizetype i = 1; i < poly.size(); ++i) {
            const float ax = float(poly[i - 1].x() / 64), ay = float(poly[i - 1].y() / 64);
            const float ex = float(poly[i].x() / 64) - ax, ey = float(poly[i].y() / 64) - ay;
            const float len = ex * ex + ey * ey;
            if (len > 0)
                edges.push_back({ ax, ay, ex, ey, 1.f / len, ay + ey });
        }
    }

    out.core = 0;
    out.image = QImage(kCells, kCells, QImage::Format_RGBA8888_Premultiplied);
    for (int y = 0; y < kCells; ++y) {
        uchar *line = out.image.scanLine(y);
        const float py = ((float(y) + 0.5f) / kCells - 0.5f) * kSpan;
        for (int x = 0; x < kCells; ++x) {
            const float px = ((float(x) + 0.5f) / kCells - 0.5f) * kSpan;
            float best = 1e9f;
            int wind = 0;
            for (const Edge &e : edges) {
                const float wx = px - e.x, wy = py - e.y;
                const float t = std::min(1.f, std::max(0.f, (wx * e.ex + wy * e.ey) * e.inv));
                const float dx = wx - e.ex * t, dy = wy - e.ey * t;
                best = std::min(best, dx * dx + dy * dy);
                const float side = e.ex * wy - e.ey * wx;
                wind += int(e.y <= py && e.nextY > py && side > 0) - int(e.y > py && e.nextY <= py && side < 0);
            }
            const float d = std::sqrt(best) * (wind != 0 ? -1.f : 1.f);
            if (std::abs(px) < kSpan / kCells && std::abs(py) < kSpan / kCells)
                out.core = std::max(out.core, qreal(-d));
            const int v = int(std::lround(std::clamp((d + kRange / 2) / kRange, 0.f, 1.f) * 65535.f));
            line[4 * x] = uchar(v >> 8);
            line[4 * x + 1] = uchar(v & 255);
            line[4 * x + 2] = 0;
            line[4 * x + 3] = 255;
        }
    }
    return out;
}

const Baked &bakedField(const QString &name, qreal angle)
{
    static QHash<QString, Baked> cache;
    const QString key = name + QLatin1Char('@') + QString::number(std::fmod(angle, 360.0));
    const auto it = cache.constFind(key);
    if (it != cache.constEnd())
        return *it;
    if (cache.size() > 24)
        cache.clear();
    return *cache.insert(key, bakeField(name, angle));
}

}

class ShapeFieldProvider : public QSGTextureProvider
{
public:
    QSGTexture *texture() const override { return m_texture.get(); }
    void take(QSGTexture *texture)
    {
        m_texture.reset(texture);
        emit textureChanged();
    }

private:
    std::unique_ptr<QSGTexture> m_texture;
};

namespace {

class DropProvider : public QRunnable
{
public:
    explicit DropProvider(ShapeFieldProvider *provider) : m_provider(provider) { }
    void run() override { delete m_provider; }

private:
    ShapeFieldProvider *m_provider;
};

}

ShapeField::ShapeField(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
}

ShapeField::~ShapeField()
{
    if (m_provider)
        m_provider->deleteLater();
}

void ShapeField::setShape(const QString &v)
{
    if (m_shape == v)
        return;
    m_shape = v;
    bake();
}

void ShapeField::setAngle(qreal v)
{
    if (m_angle == v)
        return;
    m_angle = v;
    bake();
}

void ShapeField::prime(const QString &shape, qreal angle) const
{
    if (!shape.isEmpty())
        bakedField(shape, angle);
}

void ShapeField::bake()
{
    if (m_shape.isEmpty())
        return;
    const Baked &baked = bakedField(m_shape, m_angle);
    m_image = baked.image;
    m_crest = baked.crest;
    m_foot = baked.foot;
    m_core = baked.core;
    m_dirty = true;
    emit fieldChanged();
    update();
}

void ShapeField::upload() const
{
    if (!m_provider || !m_dirty || m_image.isNull() || !window())
        return;
    QSGTexture *texture = window()->createTextureFromImage(m_image);
    if (!texture)
        return;
    texture->setFiltering(QSGTexture::Nearest);
    texture->setMipmapFiltering(QSGTexture::None);
    texture->setHorizontalWrapMode(QSGTexture::ClampToEdge);
    texture->setVerticalWrapMode(QSGTexture::ClampToEdge);
    m_dirty = false;
    m_provider->take(texture);
}

QSGTextureProvider *ShapeField::textureProvider() const
{
    if (!m_provider) {
        m_provider = new ShapeFieldProvider;
        m_dirty = true;
    }
    upload();
    return m_provider;
}

QSGNode *ShapeField::updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *)
{
    upload();
    return oldNode;
}

void ShapeField::releaseResources()
{
    if (!m_provider)
        return;
    window()->scheduleRenderJob(new DropProvider(m_provider), QQuickWindow::AfterSynchronizingStage);
    m_provider = nullptr;
    m_dirty = true;
}

void ShapeField::invalidateSceneGraph()
{
    delete m_provider;
    m_provider = nullptr;
    m_dirty = true;
}
