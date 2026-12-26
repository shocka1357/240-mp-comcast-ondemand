#include <QtTest/QtTest>
#include <QCoreApplication>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlError>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSignalSpy>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

class MockHubAppCore : public QObject {
    Q_OBJECT
public:
    explicit MockHubAppCore(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE bool isAutostartSession() const { return false; }

    Q_INVOKABLE QVariantMap get_module_info(const QString &moduleId) const {
        QVariantMap info;
        info[QStringLiteral("id")] = moduleId;
        info[QStringLiteral("name")] = QStringLiteral("Plex");
        info[QStringLiteral("icon")] = QString();
        return info;
    }

    Q_INVOKABLE QVariant get_setting(const QString &moduleId, const QString &key) const {
        Q_UNUSED(moduleId)
        if (key == QLatin1String("header_branding"))
            return QStringLiteral("Plex Classic");
        if (key == QLatin1String("display_framing"))
            return QStringLiteral("4:3 Classic");
        return {};
    }

signals:
    void moduleSettingChanged(const QString &moduleId, const QString &key, const QVariant &value);
};

class MockPlexBackend : public QObject {
    Q_OBJECT
public:
    explicit MockPlexBackend(QObject *parent = nullptr) : QObject(parent) {}

    Q_INVOKABLE QString get_active_server_name() const { return QStringLiteral("TestServer"); }
    Q_INVOKABLE QString get_active_user_name() const { return QStringLiteral("TestUser"); }
    Q_INVOKABLE QVariantList get_switchable_servers() const { return {}; }
    Q_INVOKABLE void load_libraries() { loadLibrariesCalls++; }
    Q_INVOKABLE void load_users_from_cache() {}

    int loadLibrariesCalls = 0;

    void emitSampleLibraries() {
        QVariantList libs;
        libs.append(QVariantMap{
            {QStringLiteral("key"), QStringLiteral("continue_watching")},
            {QStringLiteral("title"), QStringLiteral("Continue Watching")}
        });
        libs.append(QVariantMap{
            {QStringLiteral("key"), QStringLiteral("live_tv")},
            {QStringLiteral("title"), QStringLiteral("Live TV")}
        });
        libs.append(QVariantMap{
            {QStringLiteral("key"), QStringLiteral("1")},
            {QStringLiteral("title"), QStringLiteral("Movies")},
            {QStringLiteral("sectionId"), QStringLiteral("1")},
            {QStringLiteral("sectionType"), QStringLiteral("movie")}
        });
        libs.append(QVariantMap{
            {QStringLiteral("key"), QStringLiteral("2")},
            {QStringLiteral("title"), QStringLiteral("TV Shows")},
            {QStringLiteral("sectionId"), QStringLiteral("2")},
            {QStringLiteral("sectionType"), QStringLiteral("show")}
        });
        libs.append(QVariantMap{
            {QStringLiteral("key"), QStringLiteral("3")},
            {QStringLiteral("title"), QStringLiteral("4K Movies")},
            {QStringLiteral("sectionId"), QStringLiteral("3")},
            {QStringLiteral("sectionType"), QStringLiteral("movie")}
        });
        emit librariesLoaded(libs);
    }

signals:
    void librariesLoaded(const QVariantList &items);
    void errorOccurred(const QString &msg);
    void userPinRequired(const QString &userId, bool wrongPin);
};

class MockRootHints : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap hints READ hints CONSTANT)
    Q_PROPERTY(QString comcastFontBold READ comcastFontBold CONSTANT)
    Q_PROPERTY(QString comcastFontRegular READ comcastFontRegular CONSTANT)
    Q_PROPERTY(QString comcastFontNarrowBold READ comcastFontNarrowBold CONSTANT)
public:
    explicit MockRootHints(QObject *parent = nullptr) : QObject(parent) {}

    QVariantMap hints() const {
        return {
            {QStringLiteral("select"), QStringLiteral("[ENTER]")},
            {QStringLiteral("navigate"), QStringLiteral("[ARROWS]")},
            {QStringLiteral("back"), QStringLiteral("[ESC]")}
        };
    }
    QString comcastFontBold() const { return QStringLiteral("Liberation Sans"); }
    QString comcastFontRegular() const { return QStringLiteral("Liberation Sans"); }
    QString comcastFontNarrowBold() const { return QStringLiteral("Liberation Sans Narrow"); }
};

class TestPlexHub : public QObject {
    Q_OBJECT
private slots:
    void testLiveTvPromotedToTopAndNavigationIntact();
};

void TestPlexHub::testLiveTvPromotedToTopAndNavigationIntact() {
    QQmlApplicationEngine engine;
    MockHubAppCore appCore;
    MockPlexBackend plexBackend;
    MockRootHints rootHints;

    QStringList warnings;
    connect(&engine, &QQmlEngine::warnings, &engine, [&](const QList<QQmlError> &errs) {
        for (const QQmlError &err : errs)
            warnings.append(err.toString());
    });

    engine.rootContext()->setContextProperty(QStringLiteral("appCore"), &appCore);
    engine.rootContext()->setContextProperty(QStringLiteral("plexBackend"), &plexBackend);
    engine.rootContext()->setContextProperty(QStringLiteral("root"), &rootHints);

    const QUrl qmlUrl = QUrl::fromLocalFile(
        QStringLiteral(MP240_SOURCE_DIR) + QStringLiteral("/modules/plex/views/Libraries.qml"));
    QQmlComponent comp(&engine, qmlUrl);
    QVERIFY2(comp.status() == QQmlComponent::Ready, qPrintable(comp.errorString()));

    QQuickWindow window;
    window.resize(640, 480);
    QObject *obj = comp.create(engine.rootContext());
    QVERIFY2(obj != nullptr, qPrintable(comp.errorString()));
    QQuickItem *hubView = qobject_cast<QQuickItem *>(obj);
    QVERIFY(hubView != nullptr);
    hubView->setParentItem(window.contentItem());
    hubView->setWidth(640);
    hubView->setHeight(480);
    window.show();
    QVERIFY(QTest::qWaitForWindowExposed(&window));
    hubView->forceActiveFocus();

    // Before async librariesLoaded arrives, Live TV is already Slot 0 with default focus.
    QVariantList initialPills = hubView->property("menuPills").toList();
    QVERIFY(initialPills.size() >= 10);
    QCOMPARE(initialPills.at(0).toMap().value(QStringLiteral("id")).toString(), QStringLiteral("live_tv"));
    QCOMPARE(initialPills.at(0).toMap().value(QStringLiteral("label")).toString(), QStringLiteral("Live TV"));
    QCOMPARE(hubView->property("currentPillIndex").toInt(), 0);
    QCOMPARE(hubView->property("currentPillId").toString(), QStringLiteral("live_tv"));

    // Emit async librariesLoaded including live_tv, continue_watching, and extra libs.
    plexBackend.emitSampleLibraries();
    QCoreApplication::processEvents();

    QVariantList loadedPills = hubView->property("menuPills").toList();
    QVERIFY(loadedPills.size() >= 17);
    QCOMPARE(loadedPills.at(0).toMap().value(QStringLiteral("id")).toString(), QStringLiteral("live_tv"));
    QCOMPARE(loadedPills.at(0).toMap().value(QStringLiteral("label")).toString(), QStringLiteral("Live TV"));
    QCOMPARE(loadedPills.at(1).toMap().value(QStringLiteral("id")).toString(), QStringLiteral("search"));
    QCOMPARE(loadedPills.at(2).toMap().value(QStringLiteral("id")).toString(), QStringLiteral("continue_watching"));

    // Ensure no duplicate live_tv pill was added in extra_lib or trailing slots.
    int liveTvCount = 0;
    for (const QVariant &v : loadedPills) {
        const QString id = v.toMap().value(QStringLiteral("id")).toString();
        if (id == QLatin1String("live_tv") || id == QLatin1String("extra_lib:live_tv"))
            liveTvCount++;
    }
    QCOMPARE(liveTvCount, 1);

    // Focus must remain on Live TV (index 0) after async load.
    QCOMPARE(hubView->property("currentPillIndex").toInt(), 0);
    QCOMPARE(hubView->property("currentPillId").toString(), QStringLiteral("live_tv"));

    // Verify D-pad navigation: Right -> slot 1 (search), Left -> slot 0 (live_tv),
    // Down -> slot 2 (continue_watching), Up -> slot 0 (live_tv).
    QTest::keyClick(&window, Qt::Key_Right);
    QCOMPARE(hubView->property("currentPillIndex").toInt(), 1);
    QCOMPARE(hubView->property("currentPillId").toString(), QStringLiteral("search"));

    QTest::keyClick(&window, Qt::Key_Left);
    QCOMPARE(hubView->property("currentPillIndex").toInt(), 0);
    QCOMPARE(hubView->property("currentPillId").toString(), QStringLiteral("live_tv"));

    QTest::keyClick(&window, Qt::Key_Down);
    QCOMPARE(hubView->property("currentPillIndex").toInt(), 2);
    QCOMPARE(hubView->property("currentPillId").toString(), QStringLiteral("continue_watching"));

    QTest::keyClick(&window, Qt::Key_Up);
    QCOMPARE(hubView->property("currentPillIndex").toInt(), 0);
    QCOMPARE(hubView->property("currentPillId").toString(), QStringLiteral("live_tv"));

    // Verify Return activates Live TV -> LiveChannels.qml.
    QSignalSpy navSpy(hubView, SIGNAL(navigateTo(QString,QVariant,QVariant)));
    QTest::keyClick(&window, Qt::Key_Return);
    QCOMPARE(navSpy.count(), 1);
    QCOMPARE(navSpy.at(0).at(0).toString(), QStringLiteral("LiveChannels.qml"));
    QCOMPARE(navSpy.at(0).at(1).toMap().value(QStringLiteral("libraryName")).toString(), QStringLiteral("Live TV"));

    QVERIFY2(warnings.isEmpty(), qPrintable(warnings.join(QStringLiteral("\n"))));
    delete hubView;
}

QTEST_MAIN(TestPlexHub)
#include "test_plex_hub.moc"
