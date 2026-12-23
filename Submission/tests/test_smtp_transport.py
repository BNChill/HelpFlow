import os
import socketserver
import ssl
import sys
import threading
from email import policy
from email.parser import BytesParser
from pathlib import Path
from unittest.mock import patch

BASE = Path(__file__).resolve().parents[2]
ROOT = next(p for p in (BASE / "HelpFlow", BASE / "outputs" / "HelpFlow") if p.is_dir())
sys.path.insert(0, str(ROOT))
from helpflow.mailer import Mailer
from helpflow.database import Database
from helpflow.service import Service
from helpflow.seed import DEMO_SECRET
from helpflow.seed import seed


class SMTPHandler(socketserver.BaseRequestHandler):
    def handle(self):
        connection = self.request
        reader = connection.makefile("rb")
        connection.sendall(b"220 localhost ESMTP\r\n")
        while True:
            data = reader.readline()
            if not data:
                break
            cmd = data.upper()
            if cmd.startswith(b"EHLO"):
                connection.sendall(b"250-localhost\r\n250-STARTTLS\r\n250 SIZE 5000000\r\n")
            elif cmd.startswith(b"STARTTLS"):
                connection.sendall(b"220 Ready for TLS\r\n")
                reader.close()
                connection = self.server.context.wrap_socket(connection, server_side=True)
                reader = connection.makefile("rb")
            elif cmd.startswith((b"MAIL FROM:", b"RCPT TO:", b"RSET")):
                connection.sendall(b"250 OK\r\n")
            elif cmd.startswith(b"DATA"):
                connection.sendall(b"354 End with dot\r\n")
                lines = []
                while True:
                    row = reader.readline()
                    if not row or row == b".\r\n":
                        break
                    lines.append(row[1:] if row.startswith(b"..") else row)
                self.server.messages.append(
                    BytesParser(policy=policy.default).parsebytes(b"".join(lines))
                )
                connection.sendall(b"250 Message accepted\r\n")
            elif cmd.startswith(b"QUIT"):
                connection.sendall(b"221 Bye\r\n")
                break
            else:
                connection.sendall(b"500 Unsupported\r\n")
        reader.close()
        connection.close()


def test_real_loopback_tls_reset_and_pdf_attachment(tmp_path):
    from datetime import datetime, timezone, timedelta
    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import ec

    fixtures = tmp_path
    key = ec.generate_private_key(ec.SECP256R1())
    name = x509.Name([x509.NameAttribute(x509.NameOID.COMMON_NAME, "localhost")])
    now = datetime.now(timezone.utc)
    certificate = (
        x509.CertificateBuilder()
        .subject_name(name)
        .issuer_name(name)
        .public_key(key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(now - timedelta(minutes=1))
        .not_valid_after(now + timedelta(hours=1))
        .add_extension(x509.SubjectAlternativeName([x509.DNSName("localhost")]), critical=False)
        .sign(key, hashes.SHA256())
    )
    (fixtures / "localhost_cert.pem").write_bytes(certificate.public_bytes(serialization.Encoding.PEM))
    (fixtures / "localhost_key.pem").write_bytes(
        key.private_bytes(
            serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()
        )
    )
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(fixtures / "localhost_cert.pem", fixtures / "localhost_key.pem")
    client = ssl.create_default_context(cafile=str(fixtures / "localhost_cert.pem"))
    with socketserver.TCPServer(("127.0.0.1", 0), SMTPHandler) as server:
        server.context = context
        server.messages = []
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        env = {
            "HELPFLOW_SMTP_HOST": "localhost",
            "HELPFLOW_SMTP_PORT": str(server.server_address[1]),
            "HELPFLOW_SMTP_MODE": "starttls",
            "HELPFLOW_SMTP_FROM": "sender@example.com",
            "HELPFLOW_SMTP_USER": "",
        }
        with (
            patch.dict(os.environ, env),
            patch("helpflow.mailer.ssl.create_default_context", return_value=client),
        ):
            db = Database(tmp_path / "smtp.db")
            seed(db)
            s = Service(db)
            s.request_reset("employee@helpflow.test")
            assert "Код:" in server.messages[0].get_body().get_content()
            s.login("employee@helpflow.test", DEMO_SECRET)
            target = tmp_path / "test.pdf"
            target.write_bytes(b"%PDF-1.4 loopback test attachment")
            s.send_report("target@example.com", target)
            attachment = next(server.messages[1].iter_attachments())
            assert attachment.get_payload(decode=True) == target.read_bytes()
            assert server.messages[1]["To"] == "target@example.com"
            assert s.history()[0]["action"] == "Отправка отчёта"
        server.shutdown()
        worker.join(timeout=2)
