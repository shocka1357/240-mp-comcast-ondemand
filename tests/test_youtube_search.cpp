#include <QtTest/QtTest>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlError>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QUrl>

#include "modules/youtube/YouTubeBackend.h"

// Minimal mock AppCore matching the methods YouTube views call.
class MockAppCore : public QObject {
    Q_OBJECT
public:
    explicit MockAppCore(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QVariantMap get_module_info(const QString &moduleId) const {
        QVariantMap info;
        info[QStringLiteral("id")]   = moduleId;
        info[QStringLiteral("name")] = QStringLiteral("YouTube");
        info[QStringLiteral("icon")] = QString();
        return info;
    }

    Q_INVOKABLE QVariant get_setting(const QString &moduleId, const QString &key) const {
        Q_UNUSED(moduleId)
        if (key == QLatin1String("display_framing"))
            return QStringLiteral("4:3 Classic");
        if (key == QLatin1String("playback_resolution"))
            return QStringLiteral("480p");
        if (key == QLatin1String("resume_playback"))
            return QStringLiteral("Ask");
        if (key == QLatin1String("autoplay_playlist_items"))
            return QStringLiteral("OFF");
        if (key == QLatin1String("display_shorts"))
            return QStringLiteral("ON");
        return {};
    }

signals:
    void moduleSettingChanged(const QString &moduleId, const QString &key, const QVariant &value);
};

// Minimal mock MpvController recording loadAndPlay calls without spawning mpv.
class MockMpvController : public QObject {
    Q_OBJECT
public:
    explicit MockMpvController(QObject *parent = nullptr) : QObject(parent) {}

    QString     lastUrl;
    QVariantMap lastMediaMeta;
    int         loadCalls = 0;

    Q_INVOKABLE void loadAndPlay(const QString &url, double startSec = 0.0,
                                 int audioTrack = 0, int subTrack = -2,
                                 const QVariantList &a = {}, const QVariantList &b = {},
                                 bool c = false, int d = -1, double e = 0.0,
                                 const QString &f = {}, bool g = false,
                                 const QString &h = {}, bool i = false,
                                 const QVariantList &j = {}, double k = 0.0,
                                 bool l = false, const QVariantList &ytdlArgs = {},
                                 const QString &m = {}, const QVariantList &rest = {},
                                 const QVariantMap &mediaMeta = {}) {
        Q_UNUSED(startSec) Q_UNUSED(audioTrack) Q_UNUSED(subTrack)
        Q_UNUSED(a) Q_UNUSED(b) Q_UNUSED(c) Q_UNUSED(d) Q_UNUSED(e)
        Q_UNUSED(f) Q_UNUSED(g) Q_UNUSED(h) Q_UNUSED(i) Q_UNUSED(j)
        Q_UNUSED(k) Q_UNUSED(l) Q_UNUSED(ytdlArgs) Q_UNUSED(m) Q_UNUSED(rest)
        lastUrl = url;
        lastMediaMeta = mediaMeta;
        ++loadCalls;
    }

    Q_INVOKABLE void sendKey(const QString &key) {
        if (key == QLatin1String("ESC")) {
            emit playbackEnded(0, 0, QStringLiteral("stopped"));
        }
    }

    Q_INVOKABLE void updateMediaMetadata(const QVariantMap &meta) {
        lastMediaMeta = meta;
    }

signals:
    void positionChanged(int ms);
    void durationChanged(int ms);
    void playlistPosChanged(int pos);
    void playbackEnded(int finalPositionMs, int finalDurationMs, const QString &reason);
};

// Creates an executable mock yt-dlp shell script inside <dataRoot>/bin/yt-dlp.
static bool writeMockYtDlp(const QString &dataRoot, const QString &scriptBody) {
    QDir dir(dataRoot);
    if (!dir.mkpath(QStringLiteral("bin")))
        return false;
    const QString path = dataRoot + QStringLiteral("/bin/yt-dlp");
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate))
        return false;
    f.write("#!/bin/sh\n");
    f.write(scriptBody.toUtf8());
    f.close();
    return f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner
                            | QFileDevice::ReadGroup | QFileDevice::ExeGroup
                            | QFileDevice::ReadOther | QFileDevice::ExeOther);
}

static QQuickItem *findChildByProperty(QQuickItem *root, const char *propName) {
    if (!root)
        return nullptr;
    if (root->property(propName).isValid())
        return root;
    const QList<QQuickItem *> kids = root->childItems();
    for (QQuickItem *kid : kids) {
        if (QQuickItem *found = findChildByProperty(kid, propName))
            return found;
    }
    return nullptr;
}

class TestYouTubeSearch : public QObject {
    Q_OBJECT

private slots:
    void testFormatDuration();
    void testParseSearchJsonNormal();
    void testParseSearchJsonEmpty();
    void testParseSearchJsonErrorsAndPreamble();
    void testSearchSubprocessNormalEmptyError();
    void testStaleSequenceGuardCancelAndTimeout();
    void testQmlSearchEndToEndNavigationZeroWarnings();
    void testQmlSearchEmptyErrorAndLongListRestore();
};

void TestYouTubeSearch::testFormatDuration() {
        QCOMPARE(YouTubeBackend::formatDuration(0, false), QString());
        QCOMPARE(YouTubeBackend::formatDuration(-10, false), QString());
        QCOMPARE(YouTubeBackend::formatDuration(45, false), QStringLiteral("0:45"));
        QCOMPARE(YouTubeBackend::formatDuration(788.0, false), QStringLiteral("13:08"));
        QCOMPARE(YouTubeBackend::formatDuration(3661.0, false), QStringLiteral("1:01:01"));
        QCOMPARE(YouTubeBackend::formatDuration(0, true), QStringLiteral("LIVE"));
        QCOMPARE(YouTubeBackend::formatDuration(999, true), QStringLiteral("LIVE"));
    }

void TestYouTubeSearch::testParseSearchJsonNormal() {
        const QByteArray payload = R"json({
            "_type": "playlist",
            "id": "retro crt",
            "entries": [
                {
                    "_type": "url",
                    "ie_key": "Youtube",
                    "id": "UoZtSEQ0Iy8",
                    "url": "https://www.youtube.com/watch?v=UoZtSEQ0Iy8",
                    "title": "The Retro Gaming CRT TV Rabbit Hole",
                    "description": "Exploring   classic CRTs.\n",
                    "duration": 788.0,
                    "channel_id": "UC9L4gU9wd7ImK8vP4WnJ_wQ",
                    "channel": "Retro Bird",
                    "uploader": "Retro Bird",
                    "thumbnails": [
                        {"url": "https://i.ytimg.com/vi/UoZtSEQ0Iy8/hq360.jpg", "width": 360, "height": 202},
                        {"url": "https://i.ytimg.com/vi/UoZtSEQ0Iy8/hq720.jpg", "width": 720, "height": 404}
                    ],
                    "live_status": null
                },
                {
                    "_type": "url",
                    "ie_key": "Youtube",
                    "id": "UoZtSEQ0Iy8",
                    "title": "Duplicate entry should be ignored"
                },
                {
                    "_type": "url",
                    "ie_key": "Youtube",
                    "id": "rFZHOHl-L8A",
                    "url": "https://www.youtube.com/watch?v=rFZHOHl-L8A",
                    "title": "lofi hip hop radio",
                    "duration": null,
                    "uploader": "Lofi Girl",
                    "live_status": "is_live"
                },
                {
                    "_type": "url",
                    "ie_key": "Youtube",
                    "id": "ShOrTvId001",
                    "url": "https://www.youtube.com/shorts/ShOrTvId001",
                    "title": "Quick CRT Demo",
                    "duration": 42,
                    "channel": "CRT Lab"
                },
                {
                    "_type": "url",
                    "ie_key": "Youtube",
                    "id": "priv001",
                    "title": "[Private video]"
                },
                {
                    "_type": "url",
                    "ie_key": "Youtube",
                    "id": "del001",
                    "title": "[Deleted video]"
                },
                {
                    "_type": "playlist",
                    "ie_key": "YoutubeTab",
                    "id": "UCchannel123",
                    "url": "https://www.youtube.com/channel/UCchannel123",
                    "title": "Some Channel"
                }
            ]
        })json";

        QString err;
        const QVariantList results = YouTubeBackend::parseSearchJson(payload, &err);
        QVERIFY2(err.isEmpty(), qPrintable(err));
        QCOMPARE(results.size(), 3);

        // Video 1: normal result with both prompt keys and existing YouTubeBackend keys
        const QVariantMap v0 = results.at(0).toMap();
        QCOMPARE(v0.value("id").toString(), QStringLiteral("UoZtSEQ0Iy8"));
        QCOMPARE(v0.value("videoId").toString(), QStringLiteral("UoZtSEQ0Iy8"));
        QCOMPARE(v0.value("title").toString(), QStringLiteral("The Retro Gaming CRT TV Rabbit Hole"));
        QCOMPARE(v0.value("channel").toString(), QStringLiteral("Retro Bird"));
        QCOMPARE(v0.value("channelName").toString(), QStringLiteral("Retro Bird"));
        QCOMPARE(v0.value("duration").toInt(), 788);
        QCOMPARE(v0.value("durationText").toString(), QStringLiteral("13:08"));
        QCOMPARE(v0.value("thumbnail").toString(), QStringLiteral("https://i.ytimg.com/vi/UoZtSEQ0Iy8/hq720.jpg"));
        QCOMPARE(v0.value("thumbUrl").toString(), QStringLiteral("https://i.ytimg.com/vi/UoZtSEQ0Iy8/hq720.jpg"));
        QCOMPARE(v0.value("url").toString(), QStringLiteral("https://www.youtube.com/watch?v=UoZtSEQ0Iy8"));
        QCOMPARE(v0.value("description").toString(), QStringLiteral("Exploring classic CRTs."));
        QCOMPARE(v0.value("isShort").toBool(), false);
        QCOMPARE(v0.value("isLive").toBool(), false);

        // Video 2: live stream + uploader fallback + hqdefault thumbnail fallback
        const QVariantMap v1 = results.at(1).toMap();
        QCOMPARE(v1.value("id").toString(), QStringLiteral("rFZHOHl-L8A"));
        QCOMPARE(v1.value("channel").toString(), QStringLiteral("Lofi Girl"));
        QCOMPARE(v1.value("duration").toInt(), 0);
        QCOMPARE(v1.value("durationText").toString(), QStringLiteral("LIVE"));
        QCOMPARE(v1.value("isLive").toBool(), true);
        QCOMPARE(v1.value("thumbnail").toString(), QStringLiteral("https://i.ytimg.com/vi/rFZHOHl-L8A/hqdefault.jpg"));

        // Video 3: Short
        const QVariantMap v2 = results.at(2).toMap();
        QCOMPARE(v2.value("id").toString(), QStringLiteral("ShOrTvId001"));
        QCOMPARE(v2.value("isShort").toBool(), true);
        QCOMPARE(v2.value("duration").toInt(), 42);
        QCOMPARE(v2.value("durationText").toString(), QStringLiteral("0:42"));
    }

void TestYouTubeSearch::testParseSearchJsonEmpty() {
        const QByteArray payload = R"json({"_type":"playlist","id":"nothing","entries":[]})json";
        QString err;
        const QVariantList results = YouTubeBackend::parseSearchJson(payload, &err);
        QVERIFY(err.isEmpty());
        QVERIFY(results.isEmpty());
    }

void TestYouTubeSearch::testParseSearchJsonErrorsAndPreamble() {
        QString err;
        QVERIFY(YouTubeBackend::parseSearchJson("", &err).isEmpty());
        QVERIFY(!err.isEmpty());

        err.clear();
        QVERIFY(YouTubeBackend::parseSearchJson("{not valid json", &err).isEmpty());
        QVERIFY(!err.isEmpty());

        err.clear();
        QVERIFY(YouTubeBackend::parseSearchJson("{\"unexpected\":true}", &err).isEmpty());
        QVERIFY(!err.isEmpty());

        // Stray warning line before valid JSON object should still parse cleanly
        err.clear();
        const QByteArray noisy = "NOTICE: some plugin line\n"
                                 "{\"entries\":[{\"id\":\"abc123\",\"title\":\"Clean Video\",\"channel\":\"Ch\",\"duration\":65}]}\n";
        const QVariantList parsed = YouTubeBackend::parseSearchJson(noisy, &err);
        QVERIFY(err.isEmpty());
        QCOMPARE(parsed.size(), 1);
        QCOMPARE(parsed.at(0).toMap().value("id").toString(), QStringLiteral("abc123"));
    }

void TestYouTubeSearch::testSearchSubprocessNormalEmptyError() {
        QTemporaryDir tempDir;
        QVERIFY(tempDir.isValid());

        const QString argsLog = tempDir.path() + QStringLiteral("/args.txt");
        const QString script = QStringLiteral(
            "printf '%s\\n' \"$@\" > \"%1\"\n"
            "for a in \"$@\"; do last=\"$a\"; done\n"
            "case \"$last\" in\n"
            "  *empty*)\n"
            "    echo '{\"_type\":\"playlist\",\"entries\":[]}'\n"
            "    exit 0\n"
            "    ;;\n"
            "  *fail*)\n"
            "    echo 'ERROR: network failed' >&2\n"
            "    exit 1\n"
            "    ;;\n"
            "  *badjson*)\n"
            "    echo 'not-json'\n"
            "    exit 0\n"
            "    ;;\n"
            "  *)\n"
            "    echo '{\"entries\":[{\"id\":\"vid1\",\"title\":\"Retro Match\",\"channel\":\"CRT Channel\",\"duration\":125,\"url\":\"https://www.youtube.com/watch?v=vid1\"}]}'\n"
            "    exit 0\n"
            "    ;;\n"
            "esac\n"
        ).arg(argsLog);
        QVERIFY(writeMockYtDlp(tempDir.path(), script));

        YouTubeBackend backend(QStringLiteral(MP240_SOURCE_DIR), tempDir.path());
        QSignalSpy loadedSpy(&backend, &YouTubeBackend::searchResultsLoaded);

        // 1. Normal search
        backend.search(QStringLiteral("retro crt"));
        QCOMPARE(backend.searching(), true);
        QCOMPARE(backend.searchQuery(), QStringLiteral("retro crt"));
        QTRY_COMPARE_WITH_TIMEOUT(backend.searching(), false, 5000);
        QCOMPARE(backend.searchError(), QString());
        QCOMPARE(backend.searchResults().size(), 1);
        QCOMPARE(loadedSpy.count(), 1);
        QCOMPARE(backend.searchResults().at(0).toMap().value("title").toString(), QStringLiteral("Retro Match"));

        // Verify exact yt-dlp flags
        QFile f(argsLog);
        QVERIFY(f.open(QIODevice::ReadOnly | QIODevice::Text));
        const QStringList loggedArgs = QString::fromUtf8(f.readAll()).split('\n', Qt::SkipEmptyParts);
        QCOMPARE(loggedArgs, QStringList({
            QStringLiteral("--flat-playlist"),
            QStringLiteral("--dump-single-json"),
            QStringLiteral("--no-warnings"),
            QStringLiteral("--"),
            QStringLiteral("ytsearch20:retro crt"),
        }));

        // 2. Empty results (no error)
        backend.search(QStringLiteral("empty query"), 10);
        QTRY_COMPARE_WITH_TIMEOUT(backend.searching(), false, 5000);
        QCOMPARE(backend.searchError(), QString());
        QVERIFY(backend.searchResults().isEmpty());

        // 3. Subprocess non-zero error
        backend.search(QStringLiteral("fail query"));
        QTRY_COMPARE_WITH_TIMEOUT(backend.searching(), false, 5000);
        QVERIFY(!backend.searchError().isEmpty());
        QVERIFY(backend.searchResults().isEmpty());

        // 4. Malformed JSON with exit 0
        backend.search(QStringLiteral("badjson query"));
        QTRY_COMPARE_WITH_TIMEOUT(backend.searching(), false, 5000);
        QVERIFY(!backend.searchError().isEmpty());
        QVERIFY(backend.searchResults().isEmpty());
    }

void TestYouTubeSearch::testStaleSequenceGuardCancelAndTimeout() {
        QTemporaryDir tempDir;
        QVERIFY(tempDir.isValid());

        const QString script = QStringLiteral(
            "for a in \"$@\"; do last=\"$a\"; done\n"
            "case \"$last\" in\n"
            "  *slow*)\n"
            "    sleep 1\n"
            "    echo '{\"entries\":[{\"id\":\"old1\",\"title\":\"Stale Result\",\"channel\":\"Old\",\"duration\":10}]}'\n"
            "    exit 0\n"
            "    ;;\n"
            "  *)\n"
            "    echo '{\"entries\":[{\"id\":\"new1\",\"title\":\"Fresh Result\",\"channel\":\"New\",\"duration\":90}]}'\n"
            "    exit 0\n"
            "    ;;\n"
            "esac\n"
        );
        QVERIFY(writeMockYtDlp(tempDir.path(), script));

        YouTubeBackend backend(QStringLiteral(MP240_SOURCE_DIR), tempDir.path());

        // Start slow search, immediately supersede with fast search
        backend.search(QStringLiteral("slow query"));
        QCOMPARE(backend.searching(), true);
        QTest::qWait(60);
        backend.search(QStringLiteral("fast query"));
        QTRY_COMPARE_WITH_TIMEOUT(backend.searching(), false, 5000);
        QCOMPARE(backend.searchQuery(), QStringLiteral("fast query"));
        QCOMPARE(backend.searchResults().size(), 1);
        QCOMPARE(backend.searchResults().at(0).toMap().value("id").toString(), QStringLiteral("new1"));

        // Wait past slow's sleep duration to ensure no stale overwrite occurs
        QTest::qWait(300);
        QCOMPARE(backend.searchQuery(), QStringLiteral("fast query"));
        QCOMPARE(backend.searchResults().at(0).toMap().value("id").toString(), QStringLiteral("new1"));

        // clearSearch cancels an in-flight search cleanly
        backend.search(QStringLiteral("slow cancel"));
        QCOMPARE(backend.searching(), true);
        QTest::qWait(40);
        backend.clearSearch();
        QCOMPARE(backend.searching(), false);
        QCOMPARE(backend.searchQuery(), QString());
        QVERIFY(backend.searchResults().isEmpty());
        QCOMPARE(backend.searchError(), QString());

        // Timeout handling
        backend.setSearchTimeoutMs(150);
        backend.search(QStringLiteral("slow timeout"));
        QCOMPARE(backend.searching(), true);
        QTRY_COMPARE_WITH_TIMEOUT(backend.searching(), false, 3000);
        QVERIFY(backend.searchError().contains(QStringLiteral("timed out"), Qt::CaseInsensitive));
        QVERIFY(backend.searchResults().isEmpty());
    }

void TestYouTubeSearch::testQmlSearchEndToEndNavigationZeroWarnings() {
        QTemporaryDir tempDir;
        QVERIFY(tempDir.isValid());

        // Write a tiny local thumbnail PNG so QML Image loads offline with zero network calls
        QImage thumbImg(16, 9, QImage::Format_RGB32);
        thumbImg.fill(QColor(0x2B, 0x53, 0x91));
        const QString thumbPath = tempDir.path() + QStringLiteral("/thumb.png");
        QVERIFY(thumbImg.save(thumbPath));
        const QString thumbUrl = QUrl::fromLocalFile(thumbPath).toString();

        // Mock yt-dlp returning 3 videos for any query
        const QString script = QStringLiteral(
            "echo '{\"entries\":["
            "{\"id\":\"vidA\",\"title\":\"First Retro Video\",\"channel\":\"Channel A\",\"duration\":125,\"thumbnail\":\"%1\"},"
            "{\"id\":\"vidB\",\"title\":\"Second Retro Video\",\"channel\":\"Channel B\",\"duration\":3665,\"thumbnail\":\"%1\"},"
            "{\"id\":\"vidC\",\"title\":\"Third Live Stream\",\"channel\":\"Channel C\",\"live_status\":\"is_live\",\"thumbnail\":\"%1\"}"
            "]}'\n"
            "exit 0\n"
        ).arg(thumbUrl);
        QVERIFY(writeMockYtDlp(tempDir.path(), script));

        const QString sourceDir = QStringLiteral(MP240_SOURCE_DIR);
        YouTubeBackend youtubeBackend(sourceDir, tempDir.path());
        MockAppCore appCore;
        MockMpvController mpvController;

        QQmlApplicationEngine engine;
        QList<QQmlError> qmlWarnings;
        QObject::connect(&engine, &QQmlEngine::warnings, &engine,
                         [&qmlWarnings](const QList<QQmlError> &warnings) {
                             qmlWarnings.append(warnings);
                         });

        engine.addImportPath(sourceDir + QStringLiteral("/views"));
        engine.rootContext()->setContextProperty(QStringLiteral("youtubeBackend"), &youtubeBackend);
        engine.rootContext()->setContextProperty(QStringLiteral("appCore"), &appCore);
        engine.rootContext()->setContextProperty(QStringLiteral("mpvController"), &mpvController);

        const QUrl rootQmlUrl = QUrl::fromLocalFile(sourceDir + QStringLiteral("/modules/youtube/views/Root.qml"));
        const QString harnessQml = QStringLiteral(R"qml(
            import QtQuick
            import QtQuick.Window

            Window {
                id: root
                width: 640
                height: 480
                visible: true

                readonly property real sw: width
                readonly property real sh: height
                property string comcastFontBold: "Liberation Sans"
                property string comcastFontRegular: "Liberation Sans"
                property string comcastFontNarrowBold: "Liberation Sans Narrow"
                readonly property var hints: ({
                    select: "[ENTER]",
                    navigate: "[ARROWS]",
                    browse: "[\u25C4\u25BA]",
                    back: "[ESC]"
                })

                Loader {
                    id: hostLoader
                    objectName: "hostLoader"
                    anchors.fill: parent
                    focus: true
                    source: "%1"
                    onLoaded: if (item) item.forceActiveFocus()
                }
            }
        )qml").arg(rootQmlUrl.toString());

        engine.loadData(harnessQml.toUtf8(), QUrl::fromLocalFile(sourceDir + QStringLiteral("/test_harness.qml")));
        QVERIFY2(!engine.rootObjects().isEmpty(), "Failed to load QML harness");

        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
        QVERIFY(window != nullptr);
        window->requestActivate();
        QTest::qWait(100);

        // Locate YouTube Root's internalLoader
        QObject *hostLoader = window->findChild<QObject *>(QStringLiteral("hostLoader"));
        QVERIFY(hostLoader != nullptr);
        auto *moduleRoot = hostLoader->property("item").value<QQuickItem *>();
        QVERIFY(moduleRoot != nullptr);

        // 1. Verify YouTube Hub (Items.qml) loaded with "Search YouTube" at slot 0
        QQuickItem *hubView = findChildByProperty(moduleRoot, "menuPills");
        QVERIFY2(hubView != nullptr, "Items.qml hub did not load");
        const QVariantList menuPills = hubView->property("menuPills").toList();
        QVERIFY(!menuPills.isEmpty());
        QCOMPARE(menuPills.at(0).toMap().value("id").toString(), QStringLiteral("search"));
        QCOMPARE(menuPills.at(0).toMap().value("label").toString(), QStringLiteral("Search YouTube"));

        // 2. Press Enter on "Search YouTube" -> navigates to Search.qml
        QTest::keyClick(window, Qt::Key_Return);
        QTRY_VERIFY_WITH_TIMEOUT(findChildByProperty(moduleRoot, "charKeys") != nullptr, 3000);
        QQuickItem *searchView = findChildByProperty(moduleRoot, "charKeys");
        QVERIFY(searchView != nullptr);
        QCOMPARE(searchView->property("focusPane").toString(), QStringLiteral("keypad"));
        QCOMPARE(searchView->property("keyRow").toInt(), 0);
        QCOMPARE(searchView->property("keyCol").toInt(), 0);

        // 3. D-pad ONLY typing: Enter ('A'), Right+Enter ('B'), Downx6 -> Row 6 (SPACE/BKSP/CLEAR/SEARCH)
        QTest::keyClick(window, Qt::Key_Return);
        QCOMPARE(searchView->property("query").toString(), QStringLiteral("A"));
        QTest::keyClick(window, Qt::Key_Right);
        QTest::keyClick(window, Qt::Key_Return);
        QCOMPARE(searchView->property("query").toString(), QStringLiteral("AB"));

        // Navigate up once from row 0 wraps straight to row 6 (col 1 = BKSP)
        QTest::keyClick(window, Qt::Key_Up);
        QCOMPARE(searchView->property("keyRow").toInt(), 6);
        QCOMPARE(searchView->property("keyCol").toInt(), 1); // BKSP
        QTest::keyClick(window, Qt::Key_Return);
        QCOMPARE(searchView->property("query").toString(), QStringLiteral("A"));

        // Left to col 0 (SPACE), Enter -> "A "
        QTest::keyClick(window, Qt::Key_Left);
        QCOMPARE(searchView->property("keyCol").toInt(), 0);
        QTest::keyClick(window, Qt::Key_Return);
        QCOMPARE(searchView->property("query").toString(), QStringLiteral("A "));

        // Right x2 to col 2 (CLEAR), Enter -> ""
        QTest::keyClick(window, Qt::Key_Right);
        QTest::keyClick(window, Qt::Key_Right);
        QCOMPARE(searchView->property("keyCol").toInt(), 2);
        QTest::keyClick(window, Qt::Key_Return);
        QCOMPARE(searchView->property("query").toString(), QString());

        // 4. Physical keyboard typing: "crt" parks cursor on SEARCH (row 6, col 3), Enter submits
        QTest::keyClick(window, 'c');
        QTest::keyClick(window, 'r');
        QTest::keyClick(window, 't');
        QCOMPARE(searchView->property("query").toString(), QStringLiteral("crt"));
        QCOMPARE(searchView->property("keyRow").toInt(), 6);
        QCOMPARE(searchView->property("keyCol").toInt(), 3);

        QTest::keyClick(window, Qt::Key_Return);
        QTRY_COMPARE_WITH_TIMEOUT(youtubeBackend.searching(), false, 5000);
        QTRY_COMPARE_WITH_TIMEOUT(searchView->property("focusPane").toString(), QStringLiteral("results"), 2000);
        QCOMPARE(youtubeBackend.searchResults().size(), 3);

        // 5. Scroll down to result index 2, test Watch Later modal (Right -> Save), then press Enter -> Player.qml
        QTest::keyClick(window, Qt::Key_Down);
        QTest::keyClick(window, Qt::Key_Down);
        QCOMPARE(searchView->property("focusedResult").toMap().value("id").toString(), QStringLiteral("vidC"));

        QCOMPARE(youtubeBackend.isInWatchLater(QStringLiteral("vidC")), false);
        QTest::keyClick(window, Qt::Key_Right); // open Watch Later modal
        QTest::qWait(30);
        QTest::keyClick(window, Qt::Key_Return); // confirm Save Video
        QTRY_COMPARE_WITH_TIMEOUT(youtubeBackend.isInWatchLater(QStringLiteral("vidC")), true, 2000);

        QTest::keyClick(window, Qt::Key_Return);
        QTRY_VERIFY_WITH_TIMEOUT(mpvController.loadCalls >= 1, 3000);
        QCOMPARE(mpvController.lastUrl, QStringLiteral("https://www.youtube.com/watch?v=vidC"));
        QCOMPARE(mpvController.lastMediaMeta.value("title").toString(), QStringLiteral("Third Live Stream"));
        QCOMPARE(mpvController.lastMediaMeta.value("subtitle").toString(), QStringLiteral("Channel C"));

        // 6. Press Esc in Player.qml -> returns cleanly to Search.qml with query + index 2 + results focus preserved!
        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY_WITH_TIMEOUT(findChildByProperty(moduleRoot, "charKeys") != nullptr, 3000);
        QQuickItem *restoredSearch = findChildByProperty(moduleRoot, "charKeys");
        QVERIFY(restoredSearch != nullptr);
        QCOMPARE(restoredSearch->property("query").toString(), QStringLiteral("crt"));
        QCOMPARE(restoredSearch->property("focusPane").toString(), QStringLiteral("results"));
        QCOMPARE(restoredSearch->property("focusedResult").toMap().value("id").toString(), QStringLiteral("vidC"));

        // 7. Esc once -> returns to keypad; Esc again -> clears search & returns to YouTube Hub
        QTest::keyClick(window, Qt::Key_Escape);
        QCOMPARE(restoredSearch->property("focusPane").toString(), QStringLiteral("keypad"));

        QTest::keyClick(window, Qt::Key_Escape);
        QTRY_VERIFY_WITH_TIMEOUT(findChildByProperty(moduleRoot, "menuPills") != nullptr, 3000);
        QCOMPARE(youtubeBackend.searchQuery(), QString());
        QVERIFY(youtubeBackend.searchResults().isEmpty());

        // 8. Verify ZERO QML warnings across the entire load/navigate/teardown flow!
        if (!qmlWarnings.isEmpty()) {
            QStringList msgs;
            for (const QQmlError &e : qmlWarnings)
                msgs << e.toString();
            QFAIL(qPrintable(QStringLiteral("Unexpected QML warnings:\n") + msgs.join('\n')));
        }
}

void TestYouTubeSearch::testQmlSearchEmptyErrorAndLongListRestore() {
    QTemporaryDir tempDir;
    QVERIFY(tempDir.isValid());

    QImage thumbImg(16, 9, QImage::Format_RGB32);
    thumbImg.fill(QColor(0x2B, 0x53, 0x91));
    const QString thumbPath = tempDir.path() + QStringLiteral("/thumb.png");
    QVERIFY(thumbImg.save(thumbPath));
    const QString thumbUrl = QUrl::fromLocalFile(thumbPath).toString();

    // Build a 15-item JSON payload for scroll-restore testing plus empty & error cases
    QString manyEntries;
    for (int i = 0; i < 15; ++i) {
        if (i > 0) manyEntries += QLatin1Char(',');
        manyEntries += QStringLiteral("{\"id\":\"vid%1\",\"title\":\"Retro Video %1\",\"channel\":\"Chan %1\",\"duration\":%2,\"thumbnail\":\"%3\"}")
                           .arg(i).arg(60 + i * 15).arg(thumbUrl);
    }

    const QString script = QStringLiteral(
        "for a in \"$@\"; do last=\"$a\"; done\n"
        "case \"$last\" in\n"
        "  *A*)\n"
        "    echo '{\"entries\":[%1]}'\n"
        "    exit 0\n"
        "    ;;\n"
        "  *B*)\n"
        "    echo '{\"entries\":[]}'\n"
        "    exit 0\n"
        "    ;;\n"
        "  *)\n"
        "    echo 'ERROR: failed' >&2\n"
        "    exit 1\n"
        "    ;;\n"
        "esac\n"
    ).arg(manyEntries);
    QVERIFY(writeMockYtDlp(tempDir.path(), script));

    const QString sourceDir = QStringLiteral(MP240_SOURCE_DIR);
    YouTubeBackend youtubeBackend(sourceDir, tempDir.path());
    MockAppCore appCore;
    MockMpvController mpvController;

    QQmlApplicationEngine engine;
    QList<QQmlError> qmlWarnings;
    QObject::connect(&engine, &QQmlEngine::warnings, &engine,
                     [&qmlWarnings](const QList<QQmlError> &warnings) {
                         qmlWarnings.append(warnings);
                     });

    engine.addImportPath(sourceDir + QStringLiteral("/views"));
    engine.rootContext()->setContextProperty(QStringLiteral("youtubeBackend"), &youtubeBackend);
    engine.rootContext()->setContextProperty(QStringLiteral("appCore"), &appCore);
    engine.rootContext()->setContextProperty(QStringLiteral("mpvController"), &mpvController);

    const QUrl rootQmlUrl = QUrl::fromLocalFile(sourceDir + QStringLiteral("/modules/youtube/views/Root.qml"));
    const QString harnessQml = QStringLiteral(R"qml(
        import QtQuick
        import QtQuick.Window

        Window {
            id: root
            width: 640
            height: 480
            visible: true

            readonly property real sw: width
            readonly property real sh: height
            property string comcastFontBold: "Liberation Sans"
            property string comcastFontRegular: "Liberation Sans"
            property string comcastFontNarrowBold: "Liberation Sans Narrow"
            readonly property var hints: ({
                select: "[ENTER]",
                navigate: "[ARROWS]",
                browse: "[\u25C4\u25BA]",
                back: "[ESC]"
            })

            Loader {
                id: hostLoader
                objectName: "hostLoader"
                anchors.fill: parent
                focus: true
                source: "%1"
                onLoaded: if (item) item.forceActiveFocus()
            }
        }
    )qml").arg(rootQmlUrl.toString());

    engine.loadData(harnessQml.toUtf8(), QUrl::fromLocalFile(sourceDir + QStringLiteral("/test_harness2.qml")));
    QVERIFY(!engine.rootObjects().isEmpty());

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    QVERIFY(window != nullptr);
    window->requestActivate();
    QTest::qWait(80);

    QObject *hostLoader = window->findChild<QObject *>(QStringLiteral("hostLoader"));
    auto *moduleRoot = hostLoader->property("item").value<QQuickItem *>();
    QVERIFY(moduleRoot != nullptr);

    // Enter Search YouTube via D-pad only
    QTest::keyClick(window, Qt::Key_Return);
    QTRY_VERIFY_WITH_TIMEOUT(findChildByProperty(moduleRoot, "charKeys") != nullptr, 3000);
    QQuickItem *searchView = findChildByProperty(moduleRoot, "charKeys");
    QVERIFY(searchView != nullptr);

    // Verify ComcastShell has no placeholder PiP graphic when no result is focused
    QQuickItem *shellItem = findChildByProperty(searchView, "pipImageUrl");
    QVERIFY(shellItem != nullptr);
    QCOMPARE(shellItem->property("pipImageUrl").toString(), QString());

    // Pure D-pad search: press Enter on 'A' (0,0), Up -> (6,0)=SPACE, Right x3 -> (6,3)=SEARCH, Enter
    QTest::keyClick(window, Qt::Key_Return); // 'A'
    QTest::keyClick(window, Qt::Key_Up);     // row 6, col 0 (SPACE)
    QTest::keyClick(window, Qt::Key_Right);  // col 1 (BKSP)
    QTest::keyClick(window, Qt::Key_Right);  // col 2 (CLEAR)
    QTest::keyClick(window, Qt::Key_Right);  // col 3 (SEARCH)
    QCOMPARE(searchView->property("keyRow").toInt(), 6);
    QCOMPARE(searchView->property("keyCol").toInt(), 3);
    QTest::keyClick(window, Qt::Key_Return); // submit search for "A"

    QTRY_COMPARE_WITH_TIMEOUT(youtubeBackend.searching(), false, 5000);
    QTRY_COMPARE_WITH_TIMEOUT(searchView->property("focusPane").toString(), QStringLiteral("results"), 2000);
    QCOMPARE(youtubeBackend.searchResults().size(), 15);

    // Scroll way down to index 12 (past visible viewport)
    for (int i = 0; i < 12; ++i)
        QTest::keyClick(window, Qt::Key_Down);
    QCOMPARE(searchView->property("focusedResult").toMap().value("id").toString(), QStringLiteral("vid12"));

    // Launch Player.qml and immediately back out via Esc
    QTest::keyClick(window, Qt::Key_Return);
    QTRY_VERIFY_WITH_TIMEOUT(mpvController.loadCalls >= 1, 3000);
    QCOMPARE(mpvController.lastUrl, QStringLiteral("https://www.youtube.com/watch?v=vid12"));

    QTest::keyClick(window, Qt::Key_Escape);
    QTRY_VERIFY_WITH_TIMEOUT(findChildByProperty(moduleRoot, "charKeys") != nullptr, 3000);
    searchView = findChildByProperty(moduleRoot, "charKeys");
    QCOMPARE(searchView->property("query").toString(), QStringLiteral("A"));
    QCOMPARE(searchView->property("focusPane").toString(), QStringLiteral("results"));
    QCOMPARE(searchView->property("focusedResult").toMap().value("id").toString(), QStringLiteral("vid12"));

    // Verify empty results keep focus on keypad cleanly
    QTest::keyClick(window, Qt::Key_Escape); // back to keypad
    QTest::keyClick(window, Qt::Key_Backspace); // clear 'A'
    QTest::keyClick(window, 'B');
    QTest::keyClick(window, Qt::Key_Return); // search 'B' -> empty
    QTRY_COMPARE_WITH_TIMEOUT(youtubeBackend.searching(), false, 5000);
    QVERIFY(youtubeBackend.searchResults().isEmpty());
    QCOMPARE(youtubeBackend.searchError(), QString());
    QCOMPARE(searchView->property("focusPane").toString(), QStringLiteral("keypad"));

    // Verify error results keep focus on keypad and expose searchError
    QTest::keyClick(window, Qt::Key_Backspace);
    QTest::keyClick(window, 'C');
    QTest::keyClick(window, Qt::Key_Return); // search 'C' -> error
    QTRY_COMPARE_WITH_TIMEOUT(youtubeBackend.searching(), false, 5000);
    QVERIFY(!youtubeBackend.searchError().isEmpty());
    QCOMPARE(searchView->property("focusPane").toString(), QStringLiteral("keypad"));

    if (!qmlWarnings.isEmpty()) {
        QStringList msgs;
        for (const QQmlError &e : qmlWarnings)
            msgs << e.toString();
        QFAIL(qPrintable(QStringLiteral("Unexpected QML warnings:\n") + msgs.join('\n')));
    }
}

QTEST_MAIN(TestYouTubeSearch)
#include "test_youtube_search.moc"
