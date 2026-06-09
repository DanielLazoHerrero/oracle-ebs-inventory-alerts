CREATE OR REPLACE PACKAGE APPS.XXINV_LOT_EXPIRY_PKG IS
/**
 * Package: XXINV_LOT_EXPIRY_PKG
 * Description: Enterprise Inventory Lot Expiry Notification Proactive Engine.
 * Scans the data layers and routes customized HTML analytics to matching regional plants.
 */

    -- Entry point for Oracle EBS Concurrent Program
    PROCEDURE run_alert_scheduler(
        errbuf  OUT VARCHAR2,
        retcode OUT VARCHAR2
    );

END XXINV_LOT_EXPIRY_PKG;
/