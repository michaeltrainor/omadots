#pragma once

#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>
#include <QString>

// Couples directly to Omarchy's live theme (`colors.toml` + active font).
// Honors OMARCHY_THEME_DIR (for `omarchy agent look app --theme ...`) and
// watches ~/.config/omarchy/current/theme/colors.toml for instant live updates.
class ThemeController : public QObject {
    Q_OBJECT

    // Core Omarchy colors.toml surfaces
    Q_PROPERTY(QColor bg READ bg NOTIFY themeChanged)
    Q_PROPERTY(QColor darkBg READ darkBg NOTIFY themeChanged)
    Q_PROPERTY(QColor darkerBg READ darkerBg NOTIFY themeChanged)
    Q_PROPERTY(QColor lighterBg READ lighterBg NOTIFY themeChanged)
    Q_PROPERTY(QColor selection READ selection NOTIFY themeChanged)
    Q_PROPERTY(QColor muted READ muted NOTIFY themeChanged)

    // Semantic aliases derived strictly from colors.toml
    Q_PROPERTY(QColor surface READ darkBg NOTIFY themeChanged)
    Q_PROPERTY(QColor surfaceElevated READ lighterBg NOTIFY themeChanged)
    Q_PROPERTY(QColor surfaceHover READ surfaceHover NOTIFY themeChanged)
    Q_PROPERTY(QColor border READ border NOTIFY themeChanged)
    Q_PROPERTY(QColor borderStrong READ borderStrong NOTIFY themeChanged)

    // Text hierarchy
    Q_PROPERTY(QColor fg READ fg NOTIFY themeChanged)
    Q_PROPERTY(QColor fgBright READ fgBright NOTIFY themeChanged)
    Q_PROPERTY(QColor fgSecondary READ fgSecondary NOTIFY themeChanged)
    Q_PROPERTY(QColor fgMuted READ fgMuted NOTIFY themeChanged)

    // Accent & semantic palette
    Q_PROPERTY(QColor accent READ accent NOTIFY themeChanged)
    Q_PROPERTY(QColor onAccent READ onAccent NOTIFY themeChanged)
    Q_PROPERTY(QColor accentSecondary READ info NOTIFY themeChanged)
    Q_PROPERTY(QColor info READ info NOTIFY themeChanged)
    Q_PROPERTY(QColor success READ success NOTIFY themeChanged)
    Q_PROPERTY(QColor warning READ warning NOTIFY themeChanged)
    Q_PROPERTY(QColor danger READ danger NOTIFY themeChanged)
    Q_PROPERTY(QColor iconMark READ iconMark NOTIFY themeChanged)

    // Theme metadata & geometry
    Q_PROPERTY(bool isDark READ isDark NOTIFY themeChanged)
    Q_PROPERTY(QString themeName READ themeName NOTIFY themeChanged)
    Q_PROPERTY(QString fontFamily READ fontFamily NOTIFY themeChanged)
    Q_PROPERTY(QString monoFamily READ monoFamily NOTIFY themeChanged)
    Q_PROPERTY(int radius READ radius CONSTANT)
    Q_PROPERTY(int radiusSm READ radiusSm CONSTANT)

public:
    explicit ThemeController(QObject *parent = nullptr);

    QColor bg() const { return m_bg; }
    QColor darkBg() const { return m_darkBg; }
    QColor darkerBg() const { return m_darkerBg; }
    QColor lighterBg() const { return m_lighterBg; }
    QColor selection() const { return m_selection; }
    QColor muted() const { return m_muted; }
    QColor surfaceHover() const { return m_surfaceHover; }
    QColor border() const { return m_border; }
    QColor borderStrong() const { return m_borderStrong; }

    QColor fg() const { return m_fg; }
    QColor fgBright() const { return m_fgBright; }
    QColor fgSecondary() const { return m_fgSecondary; }
    QColor fgMuted() const { return m_fgMuted; }

    QColor accent() const { return m_accent; }
    QColor onAccent() const { return m_onAccent; }
    QColor info() const { return m_info; }
    QColor success() const { return m_success; }
    QColor warning() const { return m_warning; }
    QColor danger() const { return m_danger; }
    QColor iconMark() const { return m_iconMark; }

    bool isDark() const { return m_isDark; }
    QString themeName() const { return m_themeName; }
    QString fontFamily() const { return m_fontFamily; }
    QString monoFamily() const { return m_monoFamily; }
    int radius() const { return 4; }
    int radiusSm() const { return 3; }

    Q_INVOKABLE void reload();
    Q_INVOKABLE QColor withAlpha(const QColor &c, qreal alpha) const;
    Q_INVOKABLE QColor parseColorOr(const QString &hex, const QColor &fallback) const;

signals:
    void themeChanged();

private:
    QString resolveColorsPath() const;
    void applyFallbackPalette();
    void loadFromColorsToml(const QString &filePath);
    void detectActiveFont();
    void setupWatcher();

    QFileSystemWatcher m_watcher;
    QString m_colorsPath;

    QColor m_bg;
    QColor m_darkBg;
    QColor m_darkerBg;
    QColor m_lighterBg;
    QColor m_selection;
    QColor m_muted;
    QColor m_surfaceHover;
    QColor m_border;
    QColor m_borderStrong;

    QColor m_fg;
    QColor m_fgBright;
    QColor m_fgSecondary;
    QColor m_fgMuted;

    QColor m_accent;
    QColor m_onAccent;
    QColor m_info;
    QColor m_success;
    QColor m_warning;
    QColor m_danger;
    QColor m_iconMark;

    bool m_isDark = true;
    QString m_themeName = QStringLiteral("Omarchy");
    QString m_fontFamily = QStringLiteral("JetBrainsMono Nerd Font");
    QString m_monoFamily = QStringLiteral("JetBrainsMono Nerd Font");
};
