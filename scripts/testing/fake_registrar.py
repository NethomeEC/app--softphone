"""Registrar SIP mínimo sobre TLS para pruebas locales (sin una PBX real).

Responde a REGISTER con 401 (Digest) y luego 200 OK, como Asterisk, y a continuación envía
un OPTIONS al contacto registrado. Imprime "OPTIONS-REPLY <código>" con la respuesta del
cliente. Con --invite, 3 s después del registro llama al cliente (INVITE con audio PCMU sin
cifrar) e imprime "INVITE-REPLY <código>" por cada respuesta; si se contesta, cuelga (BYE)
a los --bye-after segundos (5 por defecto).
REFER (transferencia ciega): responde 202 y notifica el resultado como Asterisk: 404 si el
destino es "404", 200 en otro caso. Imprime "REFER-TO <uri>" y "NOTIFY-REPLY <código>".
--invite-after N: segundos entre el registro y la llamada (3 por defecto); --invite-user N: llama
a esa extensión (si hay varias cuentas registradas).
Uso: python3 fake_registrar.py <cert.pem> <key.pem> <puerto> [--invite] [--invite-after N] [--bye-after N]
"""
import re
import socket
import ssl
import sys
import threading


def parse(head):
    lines = head.decode().split("\r\n")
    hdrs = {}
    for line in lines[1:]:
        k, _, v = line.partition(":")
        hdrs.setdefault(k.strip().lower(), []).append(v.strip())
    return lines[0], hdrs


def reply(h, code, reason, extra=""):
    to = h["to"][0] + ("" if "tag=" in h["to"][0] else ";tag=srv1")
    return (
        f"SIP/2.0 {code} {reason}\r\n"
        + "".join(f"Via: {v}\r\n" for v in h["via"])
        + f"From: {h['from'][0]}\r\nTo: {to}\r\nCall-ID: {h['call-id'][0]}\r\n"
        + f"CSeq: {h['cseq'][0]}\r\n{extra}Content-Length: 0\r\n\r\n"
    ).encode()


def _opt(name, default):
    return float(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default


INVITE_DELAY = _opt("--invite-after", 3.0)
BYE_AFTER = _opt("--bye-after", 5.0)


def notify_refer(conn, h, port, n, frag, final, fallback):
    """NOTIFY en el diálogo de la llamada con el sipfrag del resultado del REFER."""
    m = re.search(r"<(sip:[^>]+)>", h.get("contact", [""])[0])
    target = m.group(1) if m else fallback
    body = f"{frag}\r\n"
    state = "terminated;reason=noresource" if final else "active;expires=60"
    conn.send((f"NOTIFY {target} SIP/2.0\r\nVia: SIP/2.0/TLS 127.0.0.1:{port};rport;branch=z9hG4bKntf{n}\r\n"
               f"From: {h['to'][0]}\r\nTo: {h['from'][0]}\r\nCall-ID: {h['call-id'][0]}\r\n"
               f"CSeq: {10 + n} NOTIFY\r\nEvent: refer\r\nSubscription-State: {state}\r\n"
               f"Contact: <sip:1002@127.0.0.1:{port};transport=tls>\r\nMax-Forwards: 70\r\n"
               f"Content-Type: message/sipfrag;version=2.0\r\nContent-Length: {len(body)}\r\n\r\n{body}").encode())


def invite(conn, uri, port):
    import time
    time.sleep(INVITE_DELAY)
    sdp = ("v=0\r\no=- 1 1 IN IP4 203.0.113.10\r\ns=-\r\nc=IN IP4 203.0.113.10\r\nt=0 0\r\n"
           "m=audio 40000 RTP/AVP 0 101\r\na=rtpmap:0 PCMU/8000\r\na=rtpmap:101 telephone-event/8000\r\n"
           "a=sendrecv\r\n")
    msg = (f"INVITE {uri} SIP/2.0\r\nVia: SIP/2.0/TLS 127.0.0.1:{port};rport;branch=z9hG4bKinv1\r\n"
           f'From: "Ana Prueba" <sip:1002@127.0.0.1>;tag=i1\r\nTo: <{uri}>\r\nCall-ID: inv-1\r\n'
           f"CSeq: 1 INVITE\r\nContact: <sip:1002@127.0.0.1:{port};transport=tls>\r\nMax-Forwards: 70\r\n"
           f"Content-Type: application/sdp\r\nContent-Length: {len(sdp)}\r\n\r\n{sdp}").encode()
    conn.send(msg)


def handle(conn, port):
    buf = b""
    invited = False
    uri = ""
    while True:
        data = conn.recv(65535)
        if not data:
            return
        buf += data
        while b"\r\n\r\n" in buf:
            head, _, buf = buf.partition(b"\r\n\r\n")
            m = re.search(rb"(?im)^content-length:\s*(\d+)", head)
            body_len = int(m.group(1)) if m else 0
            buf = buf[body_len:]  # el cuerpo (SDP) no se usa
            start, h = parse(head)
            print("RX", start, flush=True)
            if start.startswith("REGISTER"):
                if "authorization" not in h:
                    conn.send(reply(h, 401, "Unauthorized",
                                    'WWW-Authenticate: Digest realm="asterisk",nonce="abc",'
                                    'algorithm=MD5,qop="auth"\r\n'))
                    continue
                # Asterisk devuelve el Contact con transport en mayúsculas.
                contact = h["contact"][0].split(";expires")[0].replace("transport=tls", "transport=TLS")
                uri = re.search(r"<(sip:[^>]+)>", contact).group(1)
                options = (
                    f"OPTIONS {uri} SIP/2.0\r\nVia: SIP/2.0/TLS 127.0.0.1:{port};rport;branch=z9hG4bKopt1\r\n"
                    f"From: <sip:qualify@127.0.0.1>;tag=o1\r\nTo: <{uri}>\r\nCall-ID: opt-1\r\n"
                    "CSeq: 1 OPTIONS\r\nMax-Forwards: 70\r\nContent-Length: 0\r\n\r\n"
                ).encode()
                # 200 OK y OPTIONS en el mismo envío, como hace Asterisk al cualificar.
                conn.send(reply(h, 200, "OK", f"Contact: {contact};expires=299\r\n") + options)
                # --invite-user N: llamar sólo a esa extensión (con varias cuentas registradas).
                want = sys.argv[sys.argv.index("--invite-user") + 1] if "--invite-user" in sys.argv else None
                if "--invite" in sys.argv and not invited and (want is None or uri.startswith(f"sip:{want}@")):
                    invited = True
                    threading.Thread(target=invite, args=(conn, uri, port), daemon=True).start()
            elif start.startswith("SIP/2.0") and "OPTIONS" in h.get("cseq", [""])[0]:
                print("OPTIONS-REPLY", start.split()[1], flush=True)
            elif start.startswith("SIP/2.0") and "BYE" in h.get("cseq", [""])[0]:
                print("BYE-REPLY", start.split()[1], flush=True)
            elif start.startswith("SIP/2.0") and "INVITE" in h.get("cseq", [""])[0]:
                code = int(start.split()[1])
                print("INVITE-REPLY", code, flush=True)
                if code == 200:  # contestada: ACK y, 5 s después, BYE desde este lado
                    to = h['to'][0]
                    target = re.search(r"<(sip:[^>]+)>", h["contact"][0]).group(1) if "contact" in h else uri
                    common = (f"From: {h['from'][0]}\r\nTo: {to}\r\nCall-ID: {h['call-id'][0]}\r\n"
                              "Max-Forwards: 70\r\nContent-Length: 0\r\n\r\n")
                    conn.send((f"ACK {target} SIP/2.0\r\nVia: SIP/2.0/TLS 127.0.0.1:{port};rport;branch=z9hG4bKack1\r\n"
                               f"CSeq: 1 ACK\r\n{common}").encode())

                    def bye(target=target, common=common):
                        import time
                        time.sleep(BYE_AFTER)
                        conn.send((f"BYE {target} SIP/2.0\r\nVia: SIP/2.0/TLS 127.0.0.1:{port};rport;branch=z9hG4bKbye1\r\n"
                                   f"CSeq: 2 BYE\r\n{common}").encode())
                        print("SENT-BYE", flush=True)
                    threading.Thread(target=bye, daemon=True).start()
                if code >= 300:  # ACK de la respuesta final de error (misma transacción)
                    conn.send((f"ACK {h['to'][0].split('<')[1].split('>')[0]} SIP/2.0\r\n"
                               f"Via: SIP/2.0/TLS 127.0.0.1:{port};rport;branch=z9hG4bKinv1\r\n"
                               f"From: {h['from'][0]}\r\nTo: {h['to'][0]}\r\nCall-ID: {h['call-id'][0]}\r\n"
                               "CSeq: 1 ACK\r\nMax-Forwards: 70\r\nContent-Length: 0\r\n\r\n").encode())
            elif start.startswith("REFER"):
                refer_to = h.get("refer-to", [""])[0]
                print("REFER-TO", refer_to, flush=True)
                conn.send(reply(h, 202, "Accepted"))
                notifies = getattr(handle, "notifies", 0)
                handle.notifies = notifies + 2
                notify_refer(conn, h, port, notifies + 1, "SIP/2.0 100 Trying", False, uri)
                if re.search(r"sip:404@", refer_to):
                    notify_refer(conn, h, port, notifies + 2, "SIP/2.0 404 Not Found", True, uri)
                else:
                    notify_refer(conn, h, port, notifies + 2, "SIP/2.0 200 OK", True, uri)
            elif start.startswith("SIP/2.0") and "NOTIFY" in h.get("cseq", [""])[0]:
                print("NOTIFY-REPLY", start.split()[1], flush=True)
            elif start.startswith(("ACK", "BYE", "CANCEL")):
                print("RX-REQUEST", start.split()[0], flush=True)


def main():
    cert, key, port = sys.argv[1], sys.argv[2], int(sys.argv[3])
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain(cert, key)
    srv = socket.socket()
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("0.0.0.0" if "--any" in sys.argv else "127.0.0.1", port))
    srv.listen()
    print("LISTENING", port, flush=True)
    while True:
        c, _ = srv.accept()
        threading.Thread(target=handle, args=(ctx.wrap_socket(c, server_side=True), port),
                         daemon=True).start()


if __name__ == "__main__":
    main()
