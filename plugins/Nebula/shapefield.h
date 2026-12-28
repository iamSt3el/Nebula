#pragma once

#include <QImage>
#include <QQuickItem>
#include <QString>
#include <QtQml/qqmlregistration.h>

class ShapeFieldProvider;

class ShapeField : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QString shape READ shape WRITE setShape NOTIFY fieldChanged)
    Q_PROPERTY(qreal angle READ angle WRITE setAngle NOTIFY fieldChanged)
    Q_PROPERTY(qreal crest READ crest NOTIFY fieldChanged)
    Q_PROPERTY(qreal core READ core NOTIFY fieldChanged)
    Q_PROPERTY(qreal foot READ foot NOTIFY fieldChanged)

public:
    explicit ShapeField(QQuickItem *parent = nullptr);
    ~ShapeField() override;

    QString shape() const { return m_shape; }
    void setShape(const QString &v);
    qreal angle() const { return m_angle; }
    void setAngle(qreal v);
    qreal crest() const { return m_crest; }
    qreal foot() const { return m_foot; }
    qreal core() const { return m_core; }

    Q_INVOKABLE void prime(const QString &shape, qreal angle) const;

    bool isTextureProvider() const override { return true; }
    QSGTextureProvider *textureProvider() const override;

signals:
    void fieldChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *oldNode, UpdatePaintNodeData *) override;
    void releaseResources() override;

private slots:
    void invalidateSceneGraph();

private:
    void bake();
    void upload() const;

    QString m_shape;
    qreal m_angle = 0;
    qreal m_crest = -1;
    qreal m_foot = 1;
    qreal m_core = 1;
    QImage m_image;
    mutable bool m_dirty = false;
    mutable ShapeFieldProvider *m_provider = nullptr;
};
