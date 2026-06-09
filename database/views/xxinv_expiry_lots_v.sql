CREATE OR REPLACE FORCE VIEW APPS.XXINV_EXPIRY_LOTS_V
(
    ORGANIZATION_ID,
    INVENTORY_ITEM_ID,
    ITEM_CODE,
    ITEM_DESCRIPTION,
    LEGACY_CODE, 
    LOT_NUMBER,
    SUBINVENTORY_CODE,
    SUBINVENTORY_DESC,
    IS_INVENTORYASSET,
    EXPIRATION_DATE, 
    PRIMARY_UOM_CODE,
    ONHAND_STOCK,
    RESERVED_STOCK,
    ITEM_NATURE,
    LOT_CONTROL_CODE, 
    IS_LOT_CONTROLLED,
    SHELF_LIFE_CODE,
    IS_SHELF_LIFE_ACTIVE,
    SHELF_LIFE_DAYS,
    PRODUCTION_LINE, 
    LOCATOR_ID,
    LOCATOR_CODE,
    LOCATOR_DESC,
    MINIMUM_STOCK
)
BEQUEATH DEFINER
AS 
SELECT m.organization_id, 
       m.inventory_item_id, 
       m.segment1                  AS item_code, 
       i.dsart                     AS item_description, 
       m.attribute12               AS legacy_code, 
       l.lot_number, 
       s.subinventory_code, 
       al.description              AS subinventory_desc, 
       DECODE(al.asset_inventory, '1', 'S', 'N') AS is_inventoryasset, 
       l.expiration_date           AS expiration_date, 
       m.primary_uom_code, 
       SUM(s.primary_transaction_quantity) AS onhand_stock, 
       NULL                        AS reserved_stock, 
       i.naturaleza                AS item_nature, 
       m.lot_control_code, 
       DECODE(m.lot_control_code, 2, 'S', 'N') AS is_lot_controlled, 
       m.shelf_life_code, 
       DECODE(m.shelf_life_code, 4, 'S', 'N')  AS is_shelf_life_active, 
       m.shelf_life_days, 
       i.linea || ' ' || i.ds_linea AS production_line, 
       s.locator_id, 
       DECODE(loc.segment10, NULL, s.subinventory_code, 
              loc.segment10 || '.' || loc.segment11 || '.' || loc.segment12 || '.' || loc.segment13) AS locator_code, 
       NVL(loc.description, al.description) AS locator_desc, 
       m.min_minmax_quantity       AS minimum_stock 
FROM apps.mtl_lot_numbers l, 
     apps.mtl_onhand_quantities_detail s, 
     apps.mtl_system_items m, 
     apps.mtl_reservations r, 
     apps.xxinv_items_ext i, -- Tabla de extensión externa/custom anonimizada
     apps.mtl_secondary_inventories al, 
     apps.mtl_item_locations loc 
WHERE m.inventory_item_id        = s.inventory_item_id 
  AND m.organization_id          = s.organization_id 
  AND l.inventory_item_id(+)     = s.inventory_item_id 
  AND l.organization_id(+)       = s.organization_id 
  AND l.lot_number(+)            = s.lot_number 
  AND r.organization_id(+)       = s.organization_id 
  AND r.inventory_item_id(+)     = s.inventory_item_id 
  AND r.subinventory_code(+)     = s.subinventory_code 
  AND r.lot_number(+)            = s.lot_number 
  AND i.organization_id          = m.organization_id 
  AND i.inventory_item_id        = m.inventory_item_id 
  AND al.organization_id         = s.organization_id 
  AND al.secondary_inventory_name = s.subinventory_code 
  AND loc.inventory_location_id(+) = s.locator_id 
GROUP BY m.organization_id, 
         m.inventory_item_id, 
         i.dsart, 
         m.segment1, 
         m.attribute12,
         l.lot_number,
         s.subinventory_code,
         al.description,
         al.asset_inventory, 
         l.expiration_date, 
         m.primary_uom_code, 
         i.naturaleza, 
         m.lot_control_code, 
         m.shelf_life_code, 
         m.shelf_life_days, 
         i.linea || ' ' || i.ds_linea, 
         s.locator_id, 
         DECODE(loc.segment10, NULL, s.subinventory_code, 
                loc.segment10 || '.' || loc.segment11 || '.' || loc.segment12 || '.' || loc.segment13), 
         NVL(loc.description, al.description), 
         m.min_minmax_quantity
ORDER BY 3;