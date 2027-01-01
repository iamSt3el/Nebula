#include "recorder.h"

#include <QDebug>
#include <QFile>
#include <QFileInfo>
#include <QPointer>
#include <csignal>
#include <unistd.h>
#include <sys/types.h>

ScreenRecorder::ScreenRecorder(QObject *parent) : QObject(parent)
{
    m_process = new QProcess(this);
    m_process->setProgram("sh");
    m_process->setProcessChannelMode(QProcess::MergedChannels);
    m_process->setChildProcessModifier([]() {
        ::setpgid(0, 0);
    });

    connect(m_process, &QProcess::started,
            this,      &ScreenRecorder::onStarted);

    connect(m_process,
            QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, &ScreenRecorder::onFinished);

    connect(m_process, &QProcess::errorOccurred,
            this,      &ScreenRecorder::onError);

    connect(m_process, &QProcess::readyRead,
            this,      &ScreenRecorder::onOutput);

    m_timer = new QTimer(this);
    m_timer->setInterval(1000);
    m_timer->setSingleShot(false);
    connect(m_timer, &QTimer::timeout, this, &ScreenRecorder::onTick);
}

void ScreenRecorder::start(const QString &shellCmd,
                       const QString &mode,
                       const QString &filename)
{
    if (m_recording) return;

    m_mode      = mode;
    m_filename  = filename;
    m_elapsed   = 0;
    m_stopping  = false;
    m_tail.clear();

    emit modeChanged();
    emit filenameChanged();
    emit elapsedChanged();

    m_process->setArguments({"-c", shellCmd});
    m_process->start();
}

void ScreenRecorder::stop()
{
    if (!m_recording) return;

    m_stopping = true;
    if (m_process->state() != QProcess::NotRunning) {
        ::kill(-(pid_t)m_process->processId(), SIGINT);
        QPointer<ScreenRecorder> guard(this);
        QTimer::singleShot(5000, this, [guard]() {
            if (!guard) return;
            if (guard->m_process->state() != QProcess::NotRunning) {
                qWarning() << "[ScreenRecorder] force-killing after timeout";
                guard->m_process->kill();
            }
        });
    }
}

QString ScreenRecorder::formattedTime() const
{
    return QString("%1:%2")
        .arg(m_elapsed / 60, 2, 10, QChar('0'))
        .arg(m_elapsed % 60, 2, 10, QChar('0'));
}

void ScreenRecorder::onStarted()
{
    m_recording = true;
    m_timer->start();
    emit recordingChanged();
    qDebug() << "[ScreenRecorder] started, PID" << m_process->processId();
}

void ScreenRecorder::onFinished(int exitCode, QProcess::ExitStatus status)
{
    onOutput();
    m_timer->stop();
    const int duration = m_elapsed;
    const bool asked = m_stopping;
    const QFileInfo file(m_filename);
    const bool empty = !file.exists() || file.size() < 1024;
    const bool failed = empty || (!asked && (exitCode != 0 || status == QProcess::CrashExit));
    m_elapsed   = 0;
    m_recording = false;
    m_stopping  = false;

    if (empty && file.isFile())
        QFile::remove(m_filename);

    emit elapsedChanged();
    emit recordingChanged();
    if (failed)
        emit recordingFailed(lastLine(), !empty);
    else
        emit recordingStopped(duration);
}

QString ScreenRecorder::lastLine() const
{
    const QList<QByteArray> lines = m_tail.split('\n');
    for (auto it = lines.crbegin(); it != lines.crend(); ++it) {
        const QByteArray line = it->trimmed();
        if (!line.isEmpty() && !line.startsWith("Aborted"))
            return QString::fromUtf8(line.right(240));
    }
    return QString();
}

void ScreenRecorder::onOutput()
{
    m_tail += m_process->readAll();
    if (m_tail.size() > 4096)
        m_tail = m_tail.right(4096);
}

void ScreenRecorder::onError(QProcess::ProcessError error)
{
    if (error != QProcess::FailedToStart)
        return;

    m_timer->stop();
    m_recording = false;
    m_stopping  = false;
    emit recordingChanged();
    emit recordingFailed(m_process->errorString(), false);
}

void ScreenRecorder::onTick()
{
    ++m_elapsed;
    emit elapsedChanged();
}
