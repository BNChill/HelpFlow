import os
import smtplib
import ssl
from email.message import EmailMessage
from pathlib import Path

from .security import email


class Mailer:
    def send(self, recipient, subject, body, attachment=None):
        recipient = email(recipient)
        host = os.environ.get("HELPFLOW_SMTP_HOST", "")
        sender = os.environ.get("HELPFLOW_SMTP_FROM", "")
        if not host or not sender:
            raise ValueError(
                "Почта не настроена. Укажите HELPFLOW_SMTP_HOST и HELPFLOW_SMTP_FROM по инструкции."
            )
        sender = email(sender)
        mode = os.environ.get("HELPFLOW_SMTP_MODE", "starttls")
        if mode not in ("starttls", "ssl"):
            raise ValueError("Почтовый режим должен быть starttls или ssl")
        port = int(os.environ.get("HELPFLOW_SMTP_PORT", "465" if mode == "ssl" else "587"))
        if not 1 <= port <= 65535:
            raise ValueError("Проверьте порт SMTP")
        msg = EmailMessage()
        msg["From"], msg["To"], msg["Subject"] = sender, recipient, subject
        msg.set_content(body)
        if attachment:
            path = Path(attachment)
            msg.add_attachment(
                path.read_bytes(), maintype="application", subtype="pdf", filename=path.name
            )
        factory = smtplib.SMTP_SSL if mode == "ssl" else smtplib.SMTP
        kwargs = {"context": ssl.create_default_context()} if mode == "ssl" else {}
        with factory(host, port, timeout=15, **kwargs) as server:
            if mode == "starttls":
                server.starttls(context=ssl.create_default_context())
            username = os.environ.get("HELPFLOW_SMTP_USER", "")
            if username:
                server.login(username, os.environ.get("HELPFLOW_SMTP_PASSWORD", ""))
            server.send_message(msg)
