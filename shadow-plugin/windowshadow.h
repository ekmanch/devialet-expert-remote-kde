// Gives the window it is in a shadow that KWin draws outside it, so the window
// needs no transparent margins (docs/DESIGN.md §9), and on request a blur of
// what is behind its card (§6). Put it under the card and let it fill the
// window: the item itself paints only what KWin leaves out along the card's
// rounded corners.

#pragma once

#include <KWindowShadow>
#include <QImage>
#include <QPointer>
#include <QQuickPaintedItem>
#include <QQuickWindow>
#include <QRegion>
#include <QVariantList>

class WindowShadow : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    // Corner radius of the card, which fills the whole window.
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)
    // CSS-like layers, bottom one first: [{ y: 12, blur: 25, color: "#4a070914" }, ...]
    Q_PROPERTY(QVariantList layers MEMBER m_layers NOTIFY changed)
    // Ask KWin to blur what is behind the card, as close to its round corners
    // as whole logical pixels allow. Can change at any time.
    Q_PROPERTY(bool ownBlur MEMBER m_ownBlur NOTIFY changed)

public:
    explicit WindowShadow(QQuickItem *parent = nullptr);
    ~WindowShadow() override;

    void paint(QPainter *painter) override;

Q_SIGNALS:
    void changed();

protected:
    void itemChange(ItemChange change, const ItemChangeData &data) override;
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void scheduleApply();
    void apply();
    void applyBlur();

    QPointer<QQuickWindow> m_window;
    qreal m_radius = 0;
    QVariantList m_layers;
    bool m_ownBlur = false;
    bool m_blurRequested = false;
    // What m_blurRegion was made for.
    QSize m_blurSize;
    qreal m_blurRadius = 0;
    QRegion m_blurRegion;

    bool m_applyQueued = false;
    bool m_dirty = true;
    QSize m_madeFor;
    qreal m_madeAt = 0;
    // Top left, top right, bottom left, bottom right, in screen pixels.
    QImage m_corners[4];
    KWindowShadow m_shadow;
};
