#include "ThemeController.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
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

qreal relLuma(const QColor &c) {
    return 0.2126 * c.redF() + 0.7152 * c.greenF() + 0.0722 * c.blueF();
}

QString resolveConfigRoot() {
    const QString xdg = qEnvironmentVariable("XDG_CONFIG_HOME");
    if (!xdg.isEmpty()) return xdg;
    return QDir::homePath() + QStringLiteral("/.config");
}
}

ThemeController::ThemeController(QObject *parent)
    : QObject(parent) {
    applyFallbackPalette();
    detectActiveFont();
    reload();
    setupWatcher();
}

QString ThemeController::resolveColorsPath() const {
    const QString envThemeDir = qEnvironmentVariable("OMARCHY_THEME_DIR");
    if (!envThemeDir.isEmpty()) {
        const QString p = QDir(envThemeDir).filePath(QStringLiteral("colors.toml"));
        if (QFileInfo::exists(p)) return p;
    }
    const QString live = resolveConfigRoot() + QStringLiteral("/omarchy/current/theme/colors.toml");
    if (QFileInfo::exists(live)) return live;

    // Fallback to a shipped Omarchy theme when running outside a user session
    const QString shipped = QStringLiteral("/usr/share/omarchy/themes/tokyo-night/colors.toml");
    if (QFileInfo::exists(shipped)) return shipped;
    const QString shippedCat = QStringLiteral("/usr/share/omarchy/themes/catppuccin/colors.toml");
    if (QFileInfo::exists(shippedCat)) return shippedCat;
    return live;
}

void ThemeController::detectActiveFont() {
    // Prefer Omarchy's active font
    if (!QStandardPaths::findExecutable(QStringLiteral("omarchy")).isEmpty()) {
        QProcess p;
        p.start(QStringLiteral("omarchy"), {QStringLiteral("font"), QStringLiteral("current")});
        if (p.waitForFinished(1200) && p.exitCode() == 0) {
            const QString f = QString::fromUtf8(p.readAllStandardOutput()).trimmed().section('\n', 0, 0).trimmed();
            if (!f.isEmpty() && f.compare(QStringLiteral("Unknown"), Qt::CaseInsensitive) != 0) {
                m_monoFamily = f;
                m_fontFamily = f;
                return;
            }
        }
    }
    m_monoFamily = QStringLiteral("JetBrainsMono Nerd Font");
    m_fontFamily = QStringLiteral("JetBrainsMono Nerd Font");
}

void ThemeController::applyFallbackPalette() {
    // Neutral Omarchy-style obsidian fallback (matches Matte Black / Catppuccin tone)
    m_bg = QColor(QStringLiteral("#1e1e2e"));
    m_darkBg = QColor(QStringLiteral("#161622"));
    m_darkerBg = QColor(QStringLiteral("#101019"));
    m_lighterBg = QColor(QStringLiteral("#313244"));
    m_selection = QColor(QStringLiteral("#45475a"));
    m_muted = QColor(QStringLiteral("#585b70"));
    m_surfaceHover = blend(m_bg, m_lighterBg, 0.72);
    m_border = blend(m_bg, m_muted, 0.55);
    m_borderStrong = m_muted;

    m_fg = QColor(QStringLiteral("#cdd6f4"));
    m_fgBright = QColor(QStringLiteral("#cdd6f4"));
    m_fgSecondary = QColor(QStringLiteral("#bac2de"));
    m_fgMuted = QColor(QStringLiteral("#6c7086"));

    m_accent = QColor(QStringLiteral("#89b4fa"));
    m_onAccent = QColor(QStringLiteral("#101019"));
    m_info = QColor(QStringLiteral("#94e2d5"));
    m_success = QColor(QStringLiteral("#a6e3a1"));
    m_warning = QColor(QStringLiteral("#f9e2af"));
    m_danger = QColor(QStringLiteral("#f38ba8"));
    m_iconMark = m_accent;
    m_isDark = true;
    m_themeName = QStringLiteral("Omarchy");
}

void ThemeController::setupWatcher() {
    disconnect(&m_watcher, nullptr, this, nullptr);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this]() {
        QTimer::singleShot(120, this, [this]() {
            detectActiveFont();
            reload();
            setupWatcher();
        });
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
        QTimer::singleShot(150, this, [this]() {
            detectActiveFont();
            reload();
            setupWatcher();
        });
    });

    const QString cfg = resolveConfigRoot();
    const QStringList candidates = {
        m_colorsPath,
        QFileInfo(m_colorsPath).absolutePath(),
        cfg + QStringLiteral("/omarchy/current/theme"),
        cfg + QStringLiteral("/omarchy/current")
    };
    for (const QString &p : candidates) {
        if (!p.isEmpty() && QFileInfo::exists(p) && !m_watcher.files().contains(p) && !m_watcher.directories().contains(p)) {
            m_watcher.addPath(p);
        }
    }
}

void ThemeController::reload() {
    m_colorsPath = resolveColorsPath();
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

    QMap<QString, QColor> colors;
    QString modeStr;
    QRegularExpression colorRe(QStringLiteral("^\\s*([a-zA-Z0-9_]+)\\s*=\\s*[\"'](#[0-9a-fA-F]{6})[\"']"));
    QRegularExpression modeRe(QStringLiteral("^\\s*mode\\s*=\\s*[\"'](dark|light)[\"']"));
    QTextStream in(&f);
    while (!in.atEnd()) {
        const QString line = in.readLine();
        const auto cm = colorRe.match(line);
        if (cm.hasMatch()) {
            const QColor c(cm.captured(2));
            if (c.isValid()) colors.insert(cm.captured(1).toLower(), c);
            continue;
        }
        const auto mm = modeRe.match(line);
        if (mm.hasMatch()) {
            modeStr = mm.captured(1).toLower();
        }
    }

    if (!colors.contains(QStringLiteral("background")) || !colors.contains(QStringLiteral("foreground"))) {
        applyFallbackPalette();
        return;
    }

    m_bg = colors.value(QStringLiteral("background"));
    m_fg = colors.value(QStringLiteral("foreground"));
    m_isDark = !modeStr.isEmpty() ? (modeStr == QStringLiteral("dark")) : (relLuma(m_bg) < 0.5);

    const QColor liftTarget = m_isDark ? QColor(Qt::white) : QColor(Qt::black);
    const QColor sinkTarget = m_isDark ? QColor(Qt::black) : QColor(Qt::black);

    // Direct 1:1 mapping to Omarchy's official colors.toml keys
    m_darkBg = colors.value(QStringLiteral("dark_background"), blend(m_bg, sinkTarget, m_isDark ? 0.16 : 0.04));
    m_darkerBg = colors.value(QStringLiteral("darker_background"), blend(m_bg, sinkTarget, m_isDark ? 0.28 : 0.08));
    m_lighterBg = colors.value(QStringLiteral("lighter_background"), blend(m_bg, liftTarget, m_isDark ? 0.07 : 0.06));
    m_selection = colors.value(QStringLiteral("selection"), blend(m_bg, m_fg, 0.14));
    m_muted = colors.value(QStringLiteral("muted"), blend(m_bg, m_fg, 0.22));

    m_surfaceHover = blend(m_bg, m_lighterBg, 0.72);
    m_border = blend(m_bg, m_muted, m_isDark ? 0.52 : 0.65);
    m_borderStrong = m_muted;

    m_fgBright = colors.value(QStringLiteral("bright_foreground"), m_fg);
    m_fgSecondary = colors.value(QStringLiteral("light_foreground"), blend(m_fg, m_bg, 0.18));
    m_fgMuted = colors.value(QStringLiteral("dark_foreground"), blend(m_fg, m_bg, 0.42));

    m_accent = colors.value(QStringLiteral("accent"),
        colors.value(QStringLiteral("blue"), colors.value(QStringLiteral("color4"), QColor(QStringLiteral("#89b4fa")))));
    m_onAccent = relLuma(m_accent) > 0.48 ? QColor(QStringLiteral("#111111")) : QColor(QStringLiteral("#f8f9fa"));

    m_info = colors.value(QStringLiteral("cyan"),
        colors.value(QStringLiteral("blue"), m_accent));
    m_success = colors.value(QStringLiteral("green"),
        colors.value(QStringLiteral("color2"), QColor(QStringLiteral("#a6e3a1"))));
    m_warning = colors.value(QStringLiteral("yellow"),
        colors.value(QStringLiteral("orange"), colors.value(QStringLiteral("color3"), QColor(QStringLiteral("#f9e2af")))));
    m_danger = colors.value(QStringLiteral("red"),
        colors.value(QStringLiteral("color1"), QColor(QStringLiteral("#f38ba8"))));
    m_iconMark = colors.value(QStringLiteral("icon_mark"), m_accent);

    // Derive theme display name cleanly
    const QString envThemeDir = qEnvironmentVariable("OMARCHY_THEME_DIR");
    if (!envThemeDir.isEmpty()) {
        m_themeName = QFileInfo(envThemeDir).fileName();
    } else {
        const QString nameFile = resolveConfigRoot() + QStringLiteral("/omarchy/current/theme.name");
        QFile nf(nameFile);
        if (nf.open(QIODevice::ReadOnly | QIODevice::Text)) {
            const QString tn = QString::fromUtf8(nf.readAll()).trimmed();
            m_themeName = tn.isEmpty() ? QFileInfo(QFileInfo(filePath).absolutePath()).fileName() : tn;
        } else {
            m_themeName = QFileInfo(QFileInfo(filePath).absolutePath()).fileName();
        }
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
