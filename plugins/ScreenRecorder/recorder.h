#pragma once

#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QtQml/qqml.h>
#include <QQmlEngine>
#include <QJSEngine>

class ScreenRecorder : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool    recording READ isRecording NOTIFY recordingChanged)
    Q_PROPERTY(int     elapsed   READ elapsed     NOTIFY elapsedChanged)
    Q_PROPERTY(QString mode      READ mode        NOTIFY modeChanged)
    Q_PROPERTY(QString filename  READ filename    NOTIFY filenameChanged)

public:
    explicit ScreenRecorder(QObject *parent = nullptr);

    static ScreenRecorder *create(QQmlEngine *, QJSEngine *) {
        static ScreenRecorder *instance = nullptr;
        if (!instance) {
            instance = new ScreenRecorder();
            QJSEngine::setObjectOwnership(instance, QJSEngine::CppOwnership);
        }
        return instance;
    }

    bool    isRecording() const { return m_recording; }
    int     elapsed()     const { return m_elapsed; }
    QString mode()        const { return m_mode; }
    QString filename()    const { return m_filename; }

    Q_INVOKABLE void start(const QString &shellCmd,
                           const QString &mode,
                           const QString &filename);
    Q_INVOKABLE void stop();
    Q_INVOKABLE QString formattedTime() const;

signals:
    void recordingChanged();
    void elapsedChanged();
    void modeChanged();
    void filenameChanged();
    void recordingStopped(int duration);
    void recordingFailed(const QString &reason, bool kept);

private slots:
    void onStarted();
    void onFinished(int exitCode, QProcess::ExitStatus status);
    void onError(QProcess::ProcessError error);
    void onTick();
    void onOutput();

private:
    QString   lastLine() const;
    QProcess *m_process  = nullptr;
    QTimer   *m_timer    = nullptr;
    int       m_elapsed  = 0;
    QString   m_mode;
    QString   m_filename;
    QByteArray m_tail;
    bool      m_recording = false;
    bool      m_stopping  = false;
};
