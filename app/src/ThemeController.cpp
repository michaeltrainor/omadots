#include "ThemeController.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTextStream>
#include <QTimer>

namespace {
QColor blend(const QColor &a, const QColor &b, qreal ratio) {
    ratio = qBound(0.0, ratio, 1.0);
    return QColor::fromRgbF(
        a.redF() * (1.0 - ratio) + b.redF() * ratio,
        a.greenF() * (1.0 - ratio) + b.greenF() * ratio,
        a.blueF() * (1.0 - ratio) + b.blueF() * ratio,
        1.0
    );
}

QString resolveConfigRoot() {
    const QString xdg = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (!xdg.isEmpty()) return xdg;
    return QDir::homePath() + QStringLiteral("/.config");
}
}

ThemeController::ThemeController(QObject *parent)
    : QObject(parent) {
    m_colorsPath = resolveConfigRoot() + QStringLiteral("/omarchy/current/theme/colors.toml");
    applyFallbackPalette();
    reload();
    setupWatcher();
}

void ThemeController::applyFallbackPalette() {
    m_bg = QColor(QStringLiteral("#0B0F19"));
    m_surface = QColor(QStringLiteral("#111827"));
    m_surfaceElevated = QColor(QStringLiteral("#182135"));
    m_surfaceHover = QColor(QStringLiteral("#1F2A42"));
    m_border = QColor(QStringLiteral("#243047"));
    m_borderStrong = QColor(QStringLiteral("#334463"));
    m_fg = QColor(QStringLiteral("#E5EDF8"));
    m_fgMuted = QColor(QStringLiteral("#8B9BB4"));
    m_accent = QColor(QStringLiteral("#7AA2F7"));
    m_accentSecondary = QColor(QStringLiteral("#00D2FF"));
    m_success = QColor(QStringLiteral("#10B981"));
    m_warning = QColor(QStringLiteral("#F59E0B"));
    m_danger = QColor(QStringLiteral("#EF4444"));
    m_isDark = true;
    m_themeName = QStringLiteral("Precision Dark");
}

void ThemeController::setupWatcher() {
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this]() {
        QTimer::singleShot(120, this, [this]() {
            reload();
            setupWatcher();
        });
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
        QTimer::singleShot(150, this, [this]() {
            reload();
            setupWatcher();
        });
    });

    const QStringList candidates = {
        m_colorsPath,
        QFileInfo(m_colorsPath).absolutePath(),
        resolveConfigRoot() + QStringLiteral("/omarchy/current")
    };
    for (const QString &p : candidates) {
        if (QFileInfo::exists(p) && !m_watcher.files().contains(p) && !m_watcher.directories().contains(p)) {
            m_watcher.addPath(p);
        }
    }
}

void ThemeController::reload() {
    if (QFileInfo::exists(m_colorsPath)) {
        loadFromColorsToml(m_colorsPath);
    } else {
        applyFallbackPalette();
    }
    emit themeChanged();
}

void ThemeController::loadFromColorsToml(const QString &filePath) {
    QFile f(filePath);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        applyFallbackPalette();
        return;
    }

    QMap<QString, QColor> tokens;
    QRegularExpression kvRe(QStringLiteral("^\\s*([a-zA-Z0-9_]+)\\s*=\\s*[\"'](#[0-9a-fA-F]{6})[\"']"));
    QTextStream in(&f);
    while (!in.atEnd()) {
        const QString line = in.readLine();
        const auto m = kvRe.match(line);
        if (m.hasMatch()) {
            const QColor c(m.captured(2));
            if (c.isValid()) {
                tokens.insert(m.captured(1).toLower(), c);
            }
        }
    }

    if (!tokens.contains(QStringLiteral("background")) || !tokens.contains(QStringLiteral("foreground"))) {
        applyFallbackPalette();
        return;
    }

    m_bg = tokens.value(QStringLiteral("background"));
    m_fg = tokens.value(QStringLiteral("foreground"));
    const qreal luma = 0.2126 * m_bg.redF() + 0.7152 * m_bg.greenF() + 0.0722 * m_bg.blueF();
    m_isDark = luma < 0.5;

    const QColor liftTarget = m_isDark ? QColor(Qt::white) : QColor(Qt::black);
    m_surface = blend(m_bg, liftTarget, m_isDark ? 0.05 : 0.04);
    m_surfaceElevated = blend(m_bg, liftTarget, m_isDark ? 0.09 : 0.08);
    m_surfaceHover = blend(m_bg, liftTarget, m_isDark ? 0.13 : 0.11);
    m_border = blend(m_bg, m_fg, 0.14);
    m_borderStrong = blend(m_bg, m_fg, 0.26);
    m_fgMuted = blend(m_fg, m_bg, 0.36);

    m_accent = tokens.value(QStringLiteral("accent"),
        tokens.value(QStringLiteral("color4"), QColor(QStringLiteral("#7AA2F7"))));
    m_accentSecondary = tokens.value(QStringLiteral("color6"),
        tokens.value(QStringLiteral("color14"), QColor(QStringLiteral("#00D2FF"))));
    m_success = tokens.value(QStringLiteral("color2"), QColor(QStringLiteral("#10B981")));
    m_warning = tokens.value(QStringLiteral("color3"), QColor(QStringLiteral("#F59E0B")));
    m_danger = tokens.value(QStringLiteral("color1"), QColor(QStringLiteral("#EF4444")));

    const QString nameFile = resolveConfigRoot() + QStringLiteral("/omarchy/current/theme.name");
    QFile nf(nameFile);
    if (nf.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString tn = QString::fromUtf8(nf.readAll()).trimmed();
        m_themeName = tn.isEmpty() ? QStringLiteral("Omarchy Theme") : tn;
    } else {
        m_themeName = QStringLiteral("Omarchy Theme");
    }
}

QColor ThemeController::withAlpha(const QColor &c, qreal alpha) const {
    QColor out = c.isValid() ? c : m_accent;
    out.setAlphaF(qBound(0.0, alpha, 1.0));
    return out;
}

QColor ThemeController::parseColorOr(const QString &hex, const QColor &fallback) const {
    const QColor c(hex);
    return c.isValid() ? c : fallback;
}
