from __future__ import annotations

from datetime import date


def _pdf_escape(value: str) -> str:
    return value.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


def generate_warranty_pdf(
    *,
    warranty_number: str,
    customer_name: str,
    email: str,
    product_name: str,
    serial_number: str,
    marketplace: str,
    purchase_date: date,
    approved_date: date,
    expires_at: date,
) -> bytes:
    lines = [
        "Tommy Ariko Warranty Certificate",
        f"Warranty number: {warranty_number}",
        f"Customer: {customer_name}",
        f"Email: {email}",
        f"Category: {product_name}",
        f"Article: {serial_number}",
        f"Marketplace: {marketplace}",
        f"Purchase date: {purchase_date.isoformat()}",
        f"Approved date: {approved_date.isoformat()}",
        f"Valid until: {expires_at.isoformat()}",
        "",
        "This digital certificate confirms that the warranty request was approved by Tommy Ariko.",
    ]
    content = ["BT", "/F1 18 Tf", "72 770 Td", f"({_pdf_escape(lines[0])}) Tj", "/F1 11 Tf"]
    for line in lines[1:]:
        content.append("0 -24 Td")
        content.append(f"({_pdf_escape(line)}) Tj")
    content.append("ET")
    stream = "\n".join(content).encode("utf-8")

    objects = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
        b"<< /Length " + str(len(stream)).encode("ascii") + b" >>\nstream\n" + stream + b"\nendstream",
    ]

    pdf = bytearray(b"%PDF-1.4\n")
    offsets = [0]
    for index, obj in enumerate(objects, start=1):
        offsets.append(len(pdf))
        pdf.extend(f"{index} 0 obj\n".encode("ascii"))
        pdf.extend(obj)
        pdf.extend(b"\nendobj\n")

    xref_offset = len(pdf)
    pdf.extend(f"xref\n0 {len(objects) + 1}\n".encode("ascii"))
    pdf.extend(b"0000000000 65535 f \n")
    for offset in offsets[1:]:
        pdf.extend(f"{offset:010d} 00000 n \n".encode("ascii"))
    pdf.extend(
        f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R >>\nstartxref\n{xref_offset}\n%%EOF\n".encode("ascii")
    )
    return bytes(pdf)
