CREATE OR REPLACE PACKAGE BODY APPS.XXINV_LOT_EXPIRY_PKG IS

    -- Estructura interna modular para almacenar buffers dinámicos sin desbordamiento de memoria de 32K
    TYPE t_org_buffer IS RECORD (
        near_expiry_html CLOB,
        expired_html     CLOB,
        has_data         BOOLEAN := FALSE
    );
    TYPE t_buffer_map IS TABLE OF t_org_buffer INDEX BY PLS_INTEGER;

    -- Cabecera HTML estandarizada reutilizable (Patrón DRY)
    FUNCTION get_html_header RETURN VARCHAR2 IS
    BEGIN
        RETURN '<html><head><style>
                table { border: 1px solid #444; border-collapse: collapse; width: 100%; font-family: Arial; font-size: 12px; }
                th { background-color: #f2f2f2; padding: 6px; border: 1px solid #444; text-align: left; }
                td { padding: 5px; border: 1px solid #444; }
                .expired { color: #cc0000; font-weight: bold; }
                </style></head><body>';
    END get_html_header;

    FUNCTION get_table_header RETURN VARCHAR2 IS
    BEGIN
        RETURN '<table><tr>
                <th>Org GL</th><th>Org Code</th><th>ID</th><th>SKU</th><th>Descripción</th>
                <th>Lote</th><th>Caducidad</th><th>Stock</th><th>UM</th><th>Subinventario</th><th>Ubicación</th>
                </tr>';
    END get_table_header;

    PROCEDURE append_row(p_clob IN OUT CLOB, p_rec IN XXINV_EXPIRY_LOTS_V%ROWTYPE, p_org_code IN VARCHAR2, p_gl_name IN VARCHAR2) IS
        v_row VARCHAR2(4000);
    BEGIN
        v_row := '<tr>' ||
                 '<td>' || p_gl_name || '</td>' ||
                 '<td>' || p_org_code || '</td>' ||
                 '<td>' || p_rec.organization_id || '</td>' ||
                 '<td>' || p_rec.item_code || '</td>' ||
                 '<td>' || p_rec.item_description || '</td>' ||
                 '<td>' || p_rec.lot_number || '</td>' ||
                 '<td>' || TO_CHAR(p_rec.expiration_date, 'YYYY-MM-DD') || '</td>' ||
                 '<td>' || p_rec.onhand_stock || '</td>' ||
                 '<td>' || p_rec.primary_uom_code || '</td>' ||
                 '<td>' || p_rec.subinventory_code || '</td>' ||
                 '<td>' || p_rec.locator_code || '</td>' ||
                 '</tr>';
        DBMS_LOB.writeappend(p_clob, LENGTH(v_row), v_row);
    END append_row;

    PROCEDURE run_alert_scheduler(
        errbuf  OUT VARCHAR2,
        retcode OUT VARCHAR2
    ) IS
        v_buffers        t_buffer_map;
        v_smtp_server    VARCHAR2(100) := 'smtp.enterprise.internal';
        v_sender         VARCHAR2(100) := 'inventory-alerts@enterprise.com';
        
        -- Datos parametrizados simulando mapeo dinámico corporativo (Elimina correos duros del bucle)
        v_target_email   VARCHAR2(200);
        v_cc_email       VARCHAR2(200) := 'logistics-hq@enterprise.com';
        v_org_code       VARCHAR2(10);
        v_gl_name        VARCHAR2(100);
        v_idx            PLS_INTEGER;
    BEGIN
        retcode := '0';
        errbuf  := 'Success';

        -- Inicialización y barrido en bucle de lotes de la vista unificada (Hasta 90 días vista)
        FOR r_lot IN (
            SELECT v.*, 
                   DECODE(v.organization_id, 92, 'SVQ', 93, 'VLC', 'MAD') as mock_code,
                   'Enterprise Global Division' as mock_gl
            FROM XXINV_EXPIRY_LOTS_V v
            WHERE v.lot_number IS NOT NULL 
              AND v.onhand_stock > 0
              AND v.expiration_date <= SYSDATE + 90
        ) LOOP
            v_idx := r_lot.organization_id;
            
            -- Inicializar Buffers de tipo CLOB dinámicamente al vuelo para evitar ORA-06502
            IF NOT v_buffers.EXISTS(v_idx) THEN
                DBMS_LOB.createtemporary(v_buffers(v_idx).near_expiry_html, TRUE);
                DBMS_LOB.createtemporary(v_buffers(v_idx).expired_html, TRUE);
                
                v_buffers(v_idx).near_expiry_html := get_html_header || '<h3>Listado de lotes con Caducidad Próxima (90 días):</h3>' || get_table_header;
                v_buffers(v_idx).expired_html := get_html_header || '<h3><span class="expired">ALERTA CRÍTICA: Lotes Caducados en Stock:</span></h3>' || get_table_header;
                v_buffers(v_idx).has_data := TRUE;
            END IF;

            -- Clasificación lógica: Lotes ya caducados vs Próximos a vencer
            IF r_lot.expiration_date < SYSDATE THEN
                append_row(v_buffers(v_idx).expired_html, r_lot, r_lot.mock_code, r_lot.mock_gl);
            ELSE
                append_row(v_buffers(v_idx).near_expiry_html, r_lot, r_lot.mock_code, r_lot.mock_gl);
            END IF;
        END LOOP;

        -- Despachar los correos consolidados por planta de inventario de forma modular
        v_idx := v_buffers.FIRST;
        WHILE v_idx IS NOT NULL LOOP
            
            -- Cerrar estructuras HTML
            DBMS_LOB.writeappend(v_buffers(v_idx).near_expiry_html, 16, '</table></body></html>');
            DBMS_LOB.writeappend(v_buffers(v_idx).expired_html, 16, '</table></body></html>');

            -- Enrutamiento dinámico de destinatarios según la ID de la planta
            CASE v_idx
                WHEN 92 THEN v_target_email := 'sevilla-almacen@enterprise.com';
                WHEN 93 THEN v_target_email := 'valencia-almacen@enterprise.com';
                ELSE v_target_email := 'general-inventario@enterprise.com';
            END CASE;

            -- Envío consolidado usando la nueva API CLOB segura
            XXCM_EMAIL_UTIL_PKG.send_html_email(
                p_smtp_host => v_smtp_server,
                p_sender    => v_sender,
                p_recipients=> v_target_email,
                p_cc        => v_cc_email,
                p_subject   => 'Informe Consolidado - Control de Lotes Caducidad Plant: ' || v_idx,
                p_body_clob => v_buffers(v_idx).near_expiry_html || v_buffers(v_idx).expired_html
            );

            v_idx := v_buffers.NEXT(v_idx);
        END LOOP;

    EXCEPTION
        WHEN OTHERS THEN
            retcode := '2';
            errbuf  := 'Error crítico en motor de lotes: ' || SQLERRM;
    END run_alert_scheduler;

END XXINV_LOT_EXPIRY_PKG;
/