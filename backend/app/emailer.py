from __future__ import annotations

import logging
import smtplib
from email.message import EmailMessage

from app.core.config import Settings

logger = logging.getLogger(__name__)


def send_email(settings: Settings, *, to_email: str, subject: str, body: str) -> None:
    if not settings.smtp_host or not settings.smtp_from_email:
        logger.info("SMTP disabled; skip email to %s: %s", to_email, subject)
        return

    message = EmailMessage()
    message["From"] = settings.smtp_from_email
    message["To"] = to_email
    message["Subject"] = subject
    message.set_content(body)

    try:
        with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=15) as client:
            if settings.smtp_use_tls:
                client.starttls()
            if settings.smtp_username:
                client.login(settings.smtp_username, settings.smtp_password or "")
            client.send_message(message)
    except Exception:
        logger.exception("Failed to send email to %s", to_email)


def warranty_verification_email(to_email: str, code: str) -> tuple[str, str]:
    subject = "Tommy Ariko: код подтверждения email"
    body = (
        "Здравствуйте.\n\n"
        "Ваш код подтверждения email для заявки Tommy Ariko: "
        f"{code}\n\n"
        "Код действует 15 минут.\n"
    )
    return subject, body


def warranty_decision_email(*, to_email: str, approved: bool, warranty_number: str | None, note: str | None) -> tuple[str, str]:
    if approved:
        subject = "Tommy Ariko: гарантия одобрена"
        body = (
            "Здравствуйте.\n\n"
            "Ваша гарантия одобрена.\n"
            f"Номер гарантии: {warranty_number or 'будет назначен'}\n"
            f"Комментарий: {note or 'без комментария'}\n\n"
            "Откройте приложение, чтобы скачать PDF-талон.\n"
        )
    else:
        subject = "Tommy Ariko: нужна корректировка заявки"
        body = (
            "Здравствуйте.\n\n"
            "Ваша гарантийная заявка отклонена или требует исправлений.\n"
            f"Причина: {note or 'без комментария'}\n\n"
            "Откройте приложение и отправьте исправленную заявку.\n"
        )
    return subject, body
