#include "windowshadow.h"

#include <KWindowEffects>
#include <QEvent>
#include <QPainter>
#include <QRegion>
#include <QVariantMap>
#include <algorithm>
#include <cmath>
#include <vector>

namespace
{

// KWin maps one pixel of a shadow tile to one logical pixel, at every scale
// (KWin 6.8: Shadow::elementSize() is the image size), and smooths it when it
// scales it up. Two consequences:
//
// - KWin cannot cut the shadow out along the card's round corners any finer
//   than that. A shadow pixel that is partly under the card would show
//   through it in Glass and Frosted, so KWin gets only those completely
//   outside. That leaves a thin light arc, which the window fills in itself
//   (missingCorner()).
// - Along the straight edges the outermost shadow pixels are blended with the
//   empty ones under the window, which leaves a light line. kRim makes up for
//   half of that: what is missing on the first screen pixel (25 % at 200 %)
//   is split evenly between the first and the second.
constexpr float kRim = 8.0f / 7;

struct Layer {
    qreal y;
    qreal blur;
    QColor color;
};

// Signed distance to a rounded rectangle centred on the origin.
qreal roundedRectDistance(qreal px, qreal py, qreal halfW, qreal halfH, qreal r)
{
    const qreal qx = std::abs(px) - halfW + r;
    const qreal qy = std::abs(py) - halfH + r;
    return std::hypot(std::max(qx, 0.0), std::max(qy, 0.0)) + std::min(std::max(qx, qy), 0.0) - r;
}

// Gaussian blur of a w x h field, in place.
void gaussian(std::vector<float> &field, int w, int h, qreal sigma)
{
    const int reach = int(std::ceil(sigma * 3.5));
    std::vector<float> kernel(reach + 1);
    float sum = 0;
    for (int i = 0; i <= reach; ++i) {
        kernel[i] = std::exp(-0.5 * i * i / (sigma * sigma));
        sum += i ? 2 * kernel[i] : kernel[i];
    }
    for (float &k : kernel) k /= sum;

    std::vector<float> tmp(field.size());
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            float v = field[y * w + x] * kernel[0];
            for (int i = 1; i <= reach; ++i) {
                v += kernel[i] * (field[y * w + std::max(x - i, 0)] + field[y * w + std::min(x + i, w - 1)]);
            }
            tmp[y * w + x] = v;
        }
    }
    for (int y = 0; y < h; ++y) {
        for (int x = 0; x < w; ++x) {
            float v = tmp[y * w + x] * kernel[0];
            for (int i = 1; i <= reach; ++i) {
                v += kernel[i] * (tmp[std::max(y - i, 0) * w + x] + tmp[std::min(y + i, h - 1) * w + x]);
            }
            field[y * w + x] = v;
        }
    }
}

// The shadow of a card, not yet cut out, and the means to cut it.
struct Shadow {
    QSize card;
    qreal radius;
    QMargins padding;
    int w, h;
    std::vector<float> rgba; // premultiplied, 1 px per logical pixel

    Shadow(const QSize &cardSize, qreal r, const QMargins &pad, const QList<Layer> &layers)
        : card(cardSize), radius(r), padding(pad), w(cardSize.grownBy(pad).width()), h(cardSize.grownBy(pad).height()), rgba(size_t(w) * h * 4, 0.0f)
    {
        std::vector<float> field(size_t(w) * h);
        for (const Layer &layer : layers) {
            for (int y = 0; y < h; ++y) {
                for (int x = 0; x < w; ++x) field[y * w + x] = coverage(x + 0.5 - pad.left(), y + 0.5 - pad.top() - layer.y, 1);
            }
            gaussian(field, w, h, layer.blur / 2); // CSS: sigma = blur / 2
            for (size_t i = 0; i < field.size(); ++i) {
                const float a = field[i] * layer.color.alphaF();
                const float src[4] = {layer.color.redF() * a, layer.color.greenF() * a, layer.color.blueF() * a, a};
                for (int c = 0; c < 4; ++c) rgba[i * 4 + c] = src[c] + rgba[i * 4 + c] * (1 - a);
            }
        }
    }

    // How much of a pixel of 1 / scale around x, y the card covers. Window
    // coordinates.
    float coverage(qreal x, qreal y, qreal scale) const
    {
        return float(std::clamp(0.5 - distance(x, y) * scale, 0.0, 1.0));
    }
    qreal distance(qreal x, qreal y) const
    {
        return roundedRectDistance(x - card.width() / 2.0, y - card.height() / 2.0, card.width() / 2.0, card.height() / 2.0, radius);
    }

    // What KWin gets: every pixel that the card does not touch.
    QImage forKWin(float rim) const
    {
        const auto inWindow = [&](int x, int y) {
            return x >= padding.left() && y >= padding.top() && x < w - padding.right() && y < h - padding.bottom();
        };
        std::vector<char> empty(size_t(w) * h);
        for (int y = 0; y < h; ++y) {
            for (int x = 0; x < w; ++x) {
                // 0.71: a pixel's corner is that far from its centre.
                empty[y * w + x] = inWindow(x, y) && distance(x + 0.5 - padding.left(), y + 0.5 - padding.top()) < 0.71;
            }
        }
        const auto isEmpty = [&](int x, int y) { return x >= 0 && y >= 0 && x < w && y < h && empty[y * w + x]; };

        QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::transparent);
        for (int y = 0; y < h; ++y) {
            auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
            for (int x = 0; x < w; ++x) {
                if (empty[y * w + x]) continue;
                const bool onRim = !inWindow(x, y) && (isEmpty(x - 1, y) || isEmpty(x + 1, y) || isEmpty(x, y - 1) || isEmpty(x, y + 1));
                line[x] = pixel(&rgba[(size_t(y) * w + x) * 4], onRim ? rim : 1);
            }
        }
        return image;
    }

    // What the window paints in one of its corners: the shadow at the
    // screen's resolution, less what KWin draws there out of "tiles".
    QImage missingCorner(const QImage &tiles, bool right, bool bottom, int corner, qreal scale) const
    {
        // Whole screen pixels, so slightly more than the corner at 120 %.
        const int n = int(std::ceil(corner * scale));
        const qreal size = n / scale;
        QImage image(n, n, QImage::Format_ARGB32_Premultiplied);
        for (int iy = 0; iy < n; ++iy) {
            auto *line = reinterpret_cast<QRgb *>(image.scanLine(iy));
            for (int ix = 0; ix < n; ++ix) {
                const qreal x = (right ? card.width() - size : 0) + (ix + 0.5) / scale;
                const qreal y = (bottom ? card.height() - size : 0) + (iy + 0.5) / scale;
                // Between four pixels, as the GPU reads a texture.
                const qreal fx = x + padding.left() - 0.5, fy = y + padding.top() - 0.5;
                const int x0 = int(std::floor(fx)), y0 = int(std::floor(fy));
                const float tx = fx - x0, ty = fy - y0;
                float wanted[4] = {}, drawn[4] = {};
                for (int k = 0; k < 4; ++k) {
                    const int px = x0 + k % 2, py = y0 + k / 2;
                    const float weight = (k % 2 ? tx : 1 - tx) * (k / 2 ? ty : 1 - ty);
                    const QRgb t = reinterpret_cast<const QRgb *>(tiles.constScanLine(py))[px];
                    const float texel[4] = {qRed(t) / 255.0f, qGreen(t) / 255.0f, qBlue(t) / 255.0f, qAlpha(t) / 255.0f};
                    for (int c = 0; c < 4; ++c) {
                        wanted[c] += weight * rgba[(size_t(py) * w + px) * 4 + c];
                        drawn[c] += weight * texel[c];
                    }
                }
                // Painted over KWin's part, both together give "wanted".
                const float open = 1 - coverage(x, y, scale);
                const float alpha = std::max(0.0f, 1 - (1 - wanted[3] * open) / (1 - drawn[3]));
                float own[4] = {0, 0, 0, alpha};
                for (int c = 0; c < 3; ++c) own[c] = std::clamp(wanted[c] * open - drawn[c] * (1 - alpha), 0.0f, alpha);
                line[ix] = pixel(own, 1);
            }
        }
        image.setDevicePixelRatio(scale);
        return image;
    }

    static QRgb pixel(const float *p, float factor)
    {
        const auto byte = [&](float v) { return std::min(255, int(std::lround(v * factor * 255))); };
        return qRgba(byte(p[0]), byte(p[1]), byte(p[2]), byte(p[3]));
    }
};

// A region consists of whole logical pixels, so along the round corners it can
// only come close to the card. It gets the pixels whose centre is inside: half a
// pixel off at most, to either side. With only those completely inside, the edge
// without blur was up to a whole pixel wide and showed as dark steps.
QRegion cardRegion(const QSize &card, qreal radius)
{
    const int w = card.width(), h = card.height();
    QRegion inside;
    for (int y = 0; y < h; ++y) {
        // Of the pixel row's middle, from the centre of the corner's arc.
        const qreal dy = std::max({radius - (y + 0.5), y + 0.5 - (h - radius), 0.0});
        const int x = int(std::ceil(radius - std::sqrt(std::max(radius * radius - dy * dy, 0.0)) - 0.5));
        inside += QRect(x, y, w - 2 * x, 1);
    }
    return inside;
}

KWindowShadowTile::Ptr tile(const QImage &image, const QRect &rect)
{
    auto t = KWindowShadowTile::Ptr::create();
    t->setImage(image.copy(rect));
    return t;
}

}

WindowShadow::WindowShadow(QQuickItem *parent)
    : QQuickPaintedItem(parent)
{
    connect(this, &WindowShadow::changed, this, [this] {
        m_dirty = true;
        scheduleApply();
    });
}

WindowShadow::~WindowShadow()
{
    m_shadow.destroy();
}

void WindowShadow::itemChange(ItemChange change, const ItemChangeData &data)
{
    if (change == ItemSceneChange && data.window != m_window) {
        m_shadow.destroy();
        if (m_window) {
            m_window->removeEventFilter(this);
            disconnect(m_window, nullptr, this, nullptr);
        }
        m_window = data.window;
        m_blurRequested = false;
        if (m_window) {
            m_window->installEventFilter(this);
            // The last moment before each frame, in the GUI thread.
            connect(m_window, &QQuickWindow::afterAnimating, this, &WindowShadow::applyBlur);
        }
        m_dirty = true;
        scheduleApply();
    }
    QQuickPaintedItem::itemChange(change, data);
}

bool WindowShadow::eventFilter(QObject *watched, QEvent *event)
{
    if (event->type() == QEvent::Expose || event->type() == QEvent::Resize) scheduleApply();
    return QQuickPaintedItem::eventFilter(watched, event);
}

void WindowShadow::scheduleApply()
{
    if (m_applyQueued) return;
    m_applyQueued = true;
    QMetaObject::invokeMethod(this, [this] {
        m_applyQueued = false;
        if (m_window && m_window->isExposed()) apply();
    }, Qt::QueuedConnection);
}

void WindowShadow::paint(QPainter *painter)
{
    if (m_corners[0].isNull()) return;
    const QSizeF size = m_corners[0].deviceIndependentSize();
    const qreal right = width() - size.width(), bottom = height() - size.height();
    painter->drawImage(QPointF(0, 0), m_corners[0]);
    painter->drawImage(QPointF(right, 0), m_corners[1]);
    painter->drawImage(QPointF(0, bottom), m_corners[2]);
    painter->drawImage(QPointF(right, bottom), m_corners[3]);
}

// Before every frame, because PlasmaCore.Dialog takes the request back whenever
// it is shown, moved or resized and when the desktop's theme changes. A request
// and its withdrawal count from the next frame on, so this way no frame goes out
// without it. Asking again for the same region costs next to nothing:
// KWindowSystem returns at once.
void WindowShadow::applyBlur()
{
    if (!m_ownBlur) {
        if (m_blurRequested) KWindowEffects::enableBlurBehind(m_window, false);
        m_blurRequested = false;
        return;
    }
    if (m_window->size() != m_blurSize || m_radius != m_blurRadius) {
        m_blurSize = m_window->size();
        m_blurRadius = m_radius;
        m_blurRegion = cardRegion(m_blurSize, m_radius);
    }
    // An empty region would mean the whole window.
    if (m_blurRegion.isEmpty()) return;
    KWindowEffects::enableBlurBehind(m_window, true, m_blurRegion);
    m_blurRequested = true;
}

void WindowShadow::apply()
{
    // A frame for applyBlur(): with unchanged content there would be none.
    if (m_ownBlur || m_blurRequested) m_window->update();

    // Once created, KWindowShadow puts itself back after a hide and show. A
    // new size or scale needs new tiles.
    if (!m_dirty && m_window->size() == m_madeFor && m_window->devicePixelRatio() == m_madeAt) return;
    m_dirty = false;
    m_madeFor = m_window->size();
    m_madeAt = m_window->devicePixelRatio();
    m_shadow.destroy();
    for (QImage &image : m_corners) image = QImage();
    update();

    QList<Layer> layers;
    int side = 0, top = 0, bottom = 0;
    for (const QVariant &v : std::as_const(m_layers)) {
        const QVariantMap map = v.toMap();
        const Layer layer{map.value("y").toReal(), map.value("blur").toReal(), map.value("color").value<QColor>()};
        const qreal reach = layer.blur * 1.5; // 3 sigma
        side = std::max(side, int(std::ceil(reach)));
        top = std::max(top, int(std::ceil(reach - layer.y)));
        bottom = std::max(bottom, int(std::ceil(reach + layer.y)));
        layers << layer;
    }
    const QMargins padding(side, top, side, bottom);
    // The corner tiles cover no more of the card than its rounded corners,
    // and the ones between them have the exact length: KWin then draws
    // nothing at all over the straight parts of the card.
    // A card with round ends has no straight part between two corners. Its
    // corner tiles are a pixel shorter, which misses nothing: that close to the
    // straight edge the curve is off it by less than 1/50 pixel.
    const QSize card = m_window->size();
    const int corner = std::min(int(std::ceil(m_radius)), (std::min(card.width(), card.height()) - 1) / 2);
    if (corner < 1 || m_radius - corner > 1) return;
    // At 100 % KWin does not smooth, so there is no light line to make up for.
    const Shadow shadow(card, m_radius, padding, layers);
    const QImage image = shadow.forKWin(m_madeAt > 1 ? kRim : 1);

    const int w = image.width(), h = image.height();
    const int l = side + corner, t = top + corner, b = bottom + corner;
    m_shadow.setTopLeftTile(tile(image, QRect(0, 0, l, t)));
    m_shadow.setTopTile(tile(image, QRect(l, 0, w - 2 * l, top)));
    m_shadow.setTopRightTile(tile(image, QRect(w - l, 0, l, t)));
    m_shadow.setRightTile(tile(image, QRect(w - side, t, side, h - t - b)));
    m_shadow.setBottomRightTile(tile(image, QRect(w - l, h - b, l, b)));
    m_shadow.setBottomTile(tile(image, QRect(l, h - bottom, w - 2 * l, bottom)));
    m_shadow.setBottomLeftTile(tile(image, QRect(0, h - b, l, b)));
    m_shadow.setLeftTile(tile(image, QRect(0, t, side, h - t - b)));
    m_shadow.setPadding(padding);
    m_shadow.setWindow(m_window);
    // Fails where the compositor draws no shadows: then no corners either.
    if (!m_shadow.create()) return;
    for (int i = 0; i < 4; ++i) m_corners[i] = shadow.missingCorner(image, i % 2, i / 2, corner, m_madeAt);
}
