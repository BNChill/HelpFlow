import argparse
import sys
import os
from pathlib import Path

from helpflow.database import Database
from helpflow.service import CATEGORIES, ROLES, STATUSES, Service
from helpflow.ui import Bridge
from PySide6.QtCore import QUrl
from PySide6.QtGui import QFont, QFontDatabase, QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtWidgets import QApplication, QMessageBox

ROOT = Path(__file__).resolve().parent


def launch(service, demo=False):
    if demo:
        from helpflow.seed import DEMO_SECRET, refresh_demo_access
        refresh_demo_access(service.db)
    engine = QQmlApplicationEngine()
    bridge = Bridge(service)
    context = engine.rootContext()
    context.setContextProperty("backend", bridge)
    context.setContextProperty("isDemo", demo)
    context.setContextProperty("demoSecret", DEMO_SECRET if demo else "")
    context.setContextProperty("geminiConfigured", bool(os.getenv("GEMINI_API_KEY", "").strip()))
    context.setContextProperty("categories", list(CATEGORIES))
    context.setContextProperty("statuses", list(STATUSES))
    context.setContextProperty("roles", ROLES)
    engine.load(QUrl.fromLocalFile(str(ROOT / "ui" / "Main.qml")))
    if not engine.rootObjects():
        bridge.close()
        raise RuntimeError("Не удалось загрузить интерфейс HelpFlow.")
    return engine, bridge


def configure(app):
    app.setApplicationName("HelpFlow")
    app.setOrganizationName("HelpFlow")
    app.setWindowIcon(QIcon(str(ROOT / "ui/assets/mark.svg")))
    for font in (ROOT / "ui/assets").glob("*.ttf"):
        QFontDatabase.addApplicationFont(str(font))
    app.setFont(QFont("Inter", 10))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--demo", action="store_true")
    parser.add_argument("--db", type=Path)
    args = parser.parse_args()
    app = QApplication(sys.argv[:1])
    configure(app)
    try:
        path = args.db or ROOT / "data" / ("demo.sqlite3" if args.demo else "helpflow.sqlite3")
        db = Database(path)
        if args.demo:
            from helpflow.seed import align_demo_dates, seed

            seed(db)
            if args.db is None:
                align_demo_dates(db)
        engine, bridge = launch(Service(db), args.demo)
    except Exception as e:
        QMessageBox.critical(None, "HelpFlow", str(e))
        return 1
    try:
        return app.exec()
    finally:
        bridge.close()


if __name__ == "__main__":
    sys.exit(main())
