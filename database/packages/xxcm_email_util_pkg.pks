CREATE OR REPLACE PACKAGE APPS.XXCM_EMAIL_UTIL_PKG IS
/**
 * Package: XXCM_EMAIL_UTIL_PKG
 * Description: Generic utility engine to dispatch high-volume corporate HTML alerts
 * supporting multi-recipient routing, CC, and attachments via UTL_SMTP.
 */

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
    );

END XXCM_EMAIL_UTIL_PKG;
/