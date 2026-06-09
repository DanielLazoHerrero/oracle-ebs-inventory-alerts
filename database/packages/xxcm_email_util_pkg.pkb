CREATE OR REPLACE PACKAGE BODY APPS.XXCM_EMAIL_UTIL_PKG IS

    FUNCTION build_mime_header(
        p_sender     IN VARCHAR2,
        p_subject    IN VARCHAR2,
        p_recipients IN VARCHAR2,
        p_cc         IN VARCHAR2
    ) RETURN RAW IS
        v_header VARCHAR2(32767);
    BEGIN
        v_header := 'Return-Path: ' || p_sender || UTL_TCP.crlf ||
                    'Date: '        || TO_CHAR(SYSDATE, 'DD Mon YY HH24:MI:SS') || UTL_TCP.crlf ||
                    'From: '        || p_sender || UTL_TCP.crlf ||
                    'Subject: '     || p_subject || UTL_TCP.crlf ||
                    'To: '          || p_recipients || UTL_TCP.crlf ||
                    'Cc: '          || p_cc || UTL_TCP.crlf ||
                    'MIME-Version: 1.0' || UTL_TCP.crlf ||
                    'Content-Type: multipart/mixed; boundary="MIME.Bound"' || UTL_TCP.crlf ||
                    UTL_TCP.crlf;
        RETURN UTL_RAW.CAST_TO_RAW(v_header);
    END build_mime_header;

    PROCEDURE parse_and_add_recipients(p_conn IN OUT UTL_SMTP.connection, p_list IN VARCHAR2) IS
        v_list          VARCHAR2(32000) := p_list;
        v_len           NUMBER := LENGTH(p_list);
        v_commas        NUMBER;
        v_pos           NUMBER := 0;
        v_recipient     VARCHAR2(1000);
    BEGIN
        IF v_list IS NULL THEN RETURN; END IF;
        v_commas := v_len - LENGTH(REPLACE(v_list, ';'));
        
        IF v_commas > 0 THEN
            FOR i IN 1 .. v_commas LOOP
                v_recipient := SUBSTR(v_list, v_pos + 1, INSTR(v_list, ';', 1, i) - (v_pos + 1));
                v_pos := INSTR(v_list, ';', 1, i);
                UTL_SMTP.rcpt(p_conn, TRIM(v_recipient));
            END LOOP;
        END IF;
        v_recipient := SUBSTR(v_list, v_pos + 1, v_len);
        UTL_SMTP.rcpt(p_conn, TRIM(v_recipient));
    END parse_and_add_recipients;

    PROCEDURE write_clob_body(p_conn IN OUT UTL_SMTP.connection, p_clob IN CLOB) IS
        v_offset      INT := 1;
        v_amount      INT := 1900;
        v_buffer      RAW(32767);
        v_text_chunk  VARCHAR2(32767);
        v_clob_len    NUMBER;
    BEGIN
        IF p_clob IS NULL THEN RETURN; END IF;
        v_clob_len := DBMS_LOB.GETLENGTH(p_clob);
        
        WHILE v_offset <= v_clob_len LOOP
            v_text_chunk := DBMS_LOB.SUBSTR(p_clob, v_amount, v_offset);
            UTL_SMTP.write_raw_data(p_conn, UTL_RAW.CAST_TO_RAW(v_text_chunk));
            v_offset := v_offset + v_amount;
        END LOOP;
    END write_clob_body;

    PROCEDURE send_html_email (
        p_smtp_host        IN VARCHAR2,
        p_sender           IN VARCHAR2,
        p_recipients       IN VARCHAR2,
        p_cc               IN VARCHAR2 DEFAULT NULL,
        p_subject          IN VARCHAR2,
        p_body_text        IN VARCHAR2 DEFAULT NULL,
        p_body_clob        IN CLOB     DEFAULT NULL,
        p_directory        IN VARCHAR2 DEFAULT NULL,
        p_attachments      IN VARCHAR2 DEFAULT NULL,
        p_email_type       IN VARCHAR2 DEFAULT 'H'
    ) IS
        v_conn UTL_SMTP.connection;
    BEGIN
        v_conn := UTL_SMTP.open_connection(p_smtp_host, 25);
        UTL_SMTP.helo(v_conn, p_smtp_host);
        UTL_SMTP.mail(v_conn, p_sender);
        
        parse_and_add_recipients(v_conn, p_recipients);
        IF p_cc IS NOT NULL THEN
            parse_and_add_recipients(v_conn, p_cc);
        END IF;
        
        UTL_SMTP.open_data(v_conn);
        UTL_SMTP.write_raw_data(v_conn, build_mime_header(p_sender, p_subject, p_recipients, p_cc));
        
        -- Escribir marcador de cuerpo
        UTL_SMTP.write_data(v_conn, '--MIME.Bound' || UTL_TCP.crlf);
        IF p_email_type = 'H' THEN
            UTL_SMTP.write_data(v_conn, 'Content-Type: text/html; charset="UTF-8"' || UTL_TCP.crlf || UTL_TCP.crlf);
        ELSE
            UTL_SMTP.write_data(v_conn, 'Content-Type: text/plain; charset="UTF-8"' || UTL_TCP.crlf || UTL_TCP.crlf);
        END IF;

        -- Cuerpo del mensaje (Prioriza CLOB seguro sobre VARCHAR2 antiguo)
        IF p_body_clob IS NOT NULL THEN
            write_clob_body(v_conn, p_body_clob);
        ELSIF p_body_text IS NOT NULL THEN
            UTL_SMTP.write_raw_data(v_conn, UTL_RAW.CAST_TO_RAW(p_body_text));
        END IF;
        
        UTL_SMTP.write_data(v_conn, UTL_TCP.crlf);
        UTL_SMTP.write_data(v_conn, '--MIME.Bound--' || UTL_TCP.crlf);
        UTL_SMTP.close_data(v_conn);
        UTL_SMTP.quit(v_conn);
    EXCEPTION
        WHEN OTHERS THEN
            UTL_SMTP.quit(v_conn);
            RAISE_APPLICATION_ERROR(-20001, 'Email dispatch failed: ' || SQLERRM);
    END send_html_email;

END XXCM_EMAIL_UTIL_PKG;
/