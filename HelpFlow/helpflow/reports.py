from html import escape
from pathlib import Path

from PySide6.QtGui import QPageSize, QTextDocument
from PySide6.QtPrintSupport import QPrinter


def report_html(data):
    a = data["analytics"]
    w = data.get("weights", (0.45, 0.35, 0.20))
    avg = "нет решённых заявок" if a["average_hours"] is None else f"{a['average_hours']:.1f} ч"
    rows = "".join(
        "<tr>"
        + "".join(
            f"<td>{escape(str(v))}</td>"
            for v in (t["id"], t["title"], t["category"], t["status"], t["owner"], t["assignee"] or "—")
        )
        + "</tr>"
        for t in data["tickets"]
    )
    ranking = "".join(
        f"<li>#{t['id']} {escape(t['title'])}: {t['score']:.3f}</li>" for t in data["ranking"]
    )
    category_text = "; ".join(f"{category}: {count}" for category, count in a["categories"].items())
    return f"""<html><head><meta charset="utf-8"><style>body{{font-family:'Inter';font-size:10pt;color:#14233b}}h1{{color:#3155e7}}td,th{{padding:6px}}table{{border-collapse:collapse}}th{{background:#edf2ff}}</style></head><body>
    <h1>HelpFlow — отчёт по заявкам</h1><p>Область доступа: {escape(data["user"]["name"])}. Сотрудник видит только свои данные.</p>
    <p>Всего: {a["total"]} / Открыто: {a["open"]} / Решено: {a["resolved"]}<br>Среднее время решения: {avg}</p>
    <h2>Категории</h2><p>{escape(category_text)}</p>
    <h2>Реестр</h2><table border="1" width="100%"><thead><tr><th width="5%">ID</th><th width="26%">Тема</th><th width="19%">Категория</th><th width="13%">Статус</th><th width="17%">Автор</th><th width="20%">Исполнитель</th></tr></thead>{rows}</table>
    <h2>Рекомендуемая очередь</h2><p>Взвешенная сумма: {w[0]:.2f} × срочность/5 + {w[1]:.2f} × масштаб/5 + {w[2]:.2f} × min(ожидание в часах/72, 1). Решённые и закрытые исключены. Равные оценки: сначала более ранняя заявка, затем меньший ID.</p><ol>{ranking}</ol>
    <p>Модель ИИ предлагает категорию по учебным текстам. Вероятности не калиброваны. Решение подтверждает человек.</p></body></html>"""


def export_pdf(data, path):
    printer = QPrinter(QPrinter.PrinterMode.HighResolution)
    printer.setOutputFormat(QPrinter.OutputFormat.PdfFormat)
    printer.setPageSize(QPageSize(QPageSize.PageSizeId.A4))
    printer.setOutputFileName(str(path))
    doc = QTextDocument()
    doc.setHtml(report_html(data))
    doc.print_(printer)
    if not Path(path).exists() or Path(path).stat().st_size < 100:
        raise OSError("Не удалось сохранить PDF")


def export_csv(data, path):
    import csv

    def safe(v):
        text = str(v) if v is not None else ""
        return "'" + text if text.lstrip().startswith(("=", "+", "-", "@")) else text

    scores = {t["id"]: round(t["score"], 4) for t in data["ranking"]}
    with open(path, "w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f, delimiter=";")
        writer.writerow(
            [
                "ID",
                "Тема",
                "Описание",
                "Категория",
                "Статус",
                "Срочность",
                "Масштаб",
                "Автор",
                "Исполнитель",
                "Решение",
                "Создана",
                "Обновлена",
                "Решена",
                "Оценка",
            ]
        )
        for t in data["tickets"]:
            writer.writerow(
                [
                    safe(t[k])
                    for k in (
                        "id",
                        "title",
                        "description",
                        "category",
                        "status",
                        "urgency",
                        "impact",
                        "owner",
                        "assignee",
                        "resolution",
                        "created",
                        "updated",
                        "closed",
                    )
                ]
                + [scores.get(t["id"], "")]
            )


def preview_page(path, page):
    import pypdfium2 as pdf
    from PySide6.QtCore import QUrl
    from PySide6.QtGui import QImage

    path = Path(path)
    out = path.with_suffix(".png")
    with pdf.PdfDocument(str(path)) as document:
        index = max(0, min(len(document) - 1, int(page)))
        sheet = document[index]
        bitmap = sheet.render(scale=2.0, rev_byteorder=True)
        image = QImage(
            bitmap.buffer, bitmap.width, bitmap.height, bitmap.stride, QImage.Format.Format_RGB888
        )
        if not image.save(str(out)):
            raise OSError("Не удалось подготовить страницу")
        return {"url": QUrl.fromLocalFile(str(out)).toString(), "index": index, "pages": len(document)}
