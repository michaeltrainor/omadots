#pragma once

#include <QColor>
#include <QFileSystemWatcher>
#include <QObject>
#include <QString>

class ThemeController : public QObject {
    Q_OBJECT

    Q_PROPERTY(QColor bg READ bg NOTIFY themeChanged)
    Q_PROPERTY(QColor surface READ surface NOTIFY themeChanged)
    Q_PROPERTY(QColor surfaceElevated READ surfaceElevated NOTIFY themeChanged)
    Q_PROPERTY(QColor surfaceHover READ surfaceHover NOTIFY themeChanged)
    Q_PROPERTY(QColor border READ border NOTIFY themeChanged)
    Q_PROPERTY(QColor borderStrong READ borderStrong NOTIFY themeChanged)
    Q_PROPERTY(QColor fg READ fg NOTIFY themeChanged)
    Q_PROPERTY(QColor fgMuted READ fgMuted NOTIFY themeChanged)
    Q_PROPERTY(QColor accent READ accent NOTIFY themeChanged)
    Q_PROPERTY(QColor accentSecondary READ accentSecondary NOTIFY themeChanged)
    Q_PROPERTY(QColor success READ success NOTIFY themeChanged)
    Q_PROPERTY(QColor warning READ warning NOTIFY themeChanged)
    Q_PROPERTY(QColor danger READ danger NOTIFY themeChanged)
    Q_PROPERTY(bool isDark READ isDark NOTIFY themeChanged)
    Q_PROPERTY(QString themeName READ themeName NOTIFY themeChanged)
    Q_PROPERTY(QString fontFamily READ fontFamily NOTIFY themeChanged)
    Q_PROPERTY(QString monoFamily READ monoFamily NOTIFY themeChanged)

public:
    explicit ThemeController(QObject *parent = nullptr);

    QColor bg() const { return m_bg; }
    QColor surface() const { return m_surface; }
    QColor surfaceElevated() const { return m_surfaceElevated; }
    QColor surfaceHover() const { return m_surfaceHover; }
    QColor border() const { return m_border; }
    QColor borderStrong() const { return m_borderStrong; }
    QColor fg() const { return m_fg; }
    QColor fgMuted() const { return m_fgMuted; }
    QColor accent() const { return m_accent; }
    QColor accentSecondary() const { return m_accentSecondary; }
    QColor success() const { return m_success; }
    QColor warning() const { return m_warning; }
    QColor danger() const { return m_danger; }
    bool isDark() const { return m_isDark; }
    QString themeName() const { return m_themeName; }
    QString fontFamily() const { return m_fontFamily; }
    QString monoFamily() const { return m_monoFamily; }

    Q_INVOKABLE void reload();
    Q_INVOKABLE QColor withAlpha(const QColor &c, qreal alpha) const;
    Q_INVOKABLE QColor parseColorOr(const QString &hex, const QColor &fallback) const;

signals:
    void themeChanged();

private:
    void applyFallbackPalette();
    void loadFromColorsToml(const QString &filePath);
    void setupWatcher();

    QFileSystemWatcher m_watcher;
    QString m_colorsPath;

    QColor m_bg;
    QColor m_surface;
    QColor m_surfaceElevated;
    QColor m_surfaceHover;
    QColor m_border;
    QColor m_borderStrong;
    QColor m_fg;
    QColor m_fgMuted;
    QColor m_accent;
    QColor m_accentSecondary;
    QColor m_success;
    QColor m_warning;
    QColor m_danger;
    bool m_isDark = true;
    QString m_themeName = QStringLiteral("Precision Dark");
    QString m_fontFamily = QStringLiteral("Inter, Noto Sans, Sans Serif");
    QString m_monoFamily = QStringLiteral("JetBrainsMono Nerd Font, JetBrains Mono, monospace");
};
